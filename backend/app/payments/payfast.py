"""PayFast Pakistan (gopayfast.com) hosted checkout integration.

Flow:
 1. App opens  /payments/checkout/{order_number}?sig=...  in a WebView.
 2. Backend gets an ACCESS_TOKEN from PayFast and auto-submits a form to PayFast.
 3. Customer pays (card / wallet / bank) on PayFast's secure page.
 4. PayFast redirects to /payments/payfast/return and calls /payments/payfast/ipn.
 5. Backend verifies validation_hash, marks the order paid, then redirects to
    /payments/result?status=success|failed which the app detects and closes the WebView.

Keys/mode Admin Panel > Settings > Online payments se badalte hain (database).
Wahan khaali hon to .env wali values chalti hain.
"""

import hashlib
import hmac
import html
import secrets
from dataclasses import dataclass
from datetime import datetime

import httpx

from ..config import settings

URLS = {
    "live": (
        "https://ipg1.apps.net.pk/Ecommerce/api/Transaction/GetAccessToken",
        "https://ipg1.apps.net.pk/Ecommerce/api/Transaction/PostTransaction",
    ),
    "test": (
        "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/GetAccessToken",
        "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/PostTransaction",
    ),
}


class PayFastError(Exception):
    pass


@dataclass
class PayFastConfig:
    merchant_id: str
    secured_key: str
    merchant_name: str
    mode: str  # live / test / custom (.env URLs)
    token_url: str
    post_url: str
    base_url: str
    demo_mode: bool

    @property
    def configured(self) -> bool:
        return bool(self.merchant_id and self.secured_key)


def config() -> PayFastConfig:
    """Admin Panel (Store Settings) ki values; jo khaali hon un ke liye .env."""
    from ..database import SessionLocal  # circular import se bachne ke liye
    from ..models import StoreSettings

    row = None
    try:
        with SessionLocal() as db:
            row = db.query(StoreSettings).order_by(StoreSettings.id).first()
    except Exception:
        row = None

    # Admin Panel se ek dafa save ho gaya (mode set hai) to wahi asal hai — wahan khaali
    # key ka matlab "koi key nahi", .env par wapas nahi jaate.
    admin_managed = row is not None and getattr(row, "payfast_mode", None) in URLS

    def pick(attr: str, env_value):
        v = getattr(row, attr, None) if row is not None else None
        if admin_managed and attr in ("payfast_merchant_id", "payfast_secured_key"):
            return v or ""
        return env_value if v in (None, "") else v

    mode = pick("payfast_mode", "")
    if mode in URLS:
        token_url, post_url = URLS[mode]
    else:
        token_url, post_url = settings.PAYFAST_TOKEN_URL, settings.PAYFAST_POST_URL
        mode = "live" if "ipg1." in token_url else ("test" if "ipguat." in token_url else "custom")
    return PayFastConfig(
        merchant_id=str(pick("payfast_merchant_id", settings.PAYFAST_MERCHANT_ID) or "").strip(),
        secured_key=str(pick("payfast_secured_key", settings.PAYFAST_SECURED_KEY) or "").strip(),
        merchant_name=str(pick("payfast_merchant_name", settings.PAYFAST_MERCHANT_NAME) or ""),
        mode=mode,
        token_url=token_url,
        post_url=post_url,
        base_url=str(pick("public_base_url", settings.PUBLIC_BASE_URL)).rstrip("/"),
        demo_mode=bool(pick("payment_demo_mode", settings.PAYMENT_DEMO_MODE)),
    )


def is_configured() -> bool:
    return config().configured


def test_connection(cfg: PayFastConfig) -> tuple[bool, str]:
    """PayFast se Rs 1 ka token maang kar keys check karta hai (koi paisa nahi katta)."""
    if not cfg.configured:
        return False, "Enter the Merchant ID and Secured Key first."
    try:
        r = httpx.post(cfg.token_url, timeout=20, data={
            "MERCHANT_ID": cfg.merchant_id, "SECURED_KEY": cfg.secured_key,
            "BASKET_ID": "CONNTEST" + secrets.token_hex(3).upper(), "TXNAMT": "1.00", "CURRENCY_CODE": "PKR",
        })
        j = r.json()
    except (httpx.HTTPError, ValueError) as e:
        return False, f"Could not reach PayFast ({type(e).__name__}). Check the internet connection."
    if j.get("ACCESS_TOKEN"):
        name = j.get("NAME")
        return True, f"Connected to PayFast ({cfg.mode.upper()})" + (f" · account: {name}" if name else "")
    other = "test" if cfg.mode == "live" else "live"
    return False, (f"PayFast said: {j.get('errorDescription') or 'keys not accepted'}. "
                   f"If these are {other.upper()} keys, switch the mode to {other.title()}.")


def sign_order(order_number: str) -> str:
    return hmac.new(settings.SECRET_KEY.encode(), order_number.encode(), hashlib.sha256).hexdigest()[:32]


def verify_order_sig(order_number: str, sig: str) -> bool:
    return hmac.compare_digest(sign_order(order_number), sig or "")


def checkout_url(order_number: str) -> str:
    return f"{config().base_url}/payments/checkout/{order_number}?sig={sign_order(order_number)}"


def amount_str(amount) -> str:
    return f"{float(amount):.2f}"


def get_access_token(basket_id: str, amount) -> str:
    cfg = config()
    data = {
        "MERCHANT_ID": cfg.merchant_id,
        "SECURED_KEY": cfg.secured_key,
        "BASKET_ID": basket_id,
        "TXNAMT": amount_str(amount),
        "CURRENCY_CODE": "PKR",
    }
    try:
        r = httpx.post(cfg.token_url, data=data, timeout=20)
        r.raise_for_status()
        token = r.json().get("ACCESS_TOKEN")
    except (httpx.HTTPError, ValueError) as e:
        raise PayFastError(f"Could not get a token from PayFast: {e}") from e
    if not token:
        raise PayFastError("PayFast did not return an ACCESS_TOKEN")
    return token


def build_post_form(order, token: str) -> str:
    cfg = config()
    base = cfg.base_url
    fields = {
        "CURRENCY_CODE": "PKR",
        "MERCHANT_ID": cfg.merchant_id,
        "MERCHANT_NAME": cfg.merchant_name,
        "TOKEN": token,
        "PROCCODE": "00",
        "TXNAMT": amount_str(order.total),
        "CUSTOMER_MOBILE_NO": order.customer_phone,
        "CUSTOMER_EMAIL_ADDRESS": order.customer_email or "customer@basitcollection.pk",
        "SIGNATURE": secrets.token_hex(8),
        "VERSION": "BASIT-COLLECTION-1.0",
        "TXNDESC": f"Order {order.order_number}",
        "SUCCESS_URL": f"{base}/payments/payfast/return",
        "FAILURE_URL": f"{base}/payments/payfast/return",
        "BASKET_ID": order.order_number,
        "ORDER_DATE": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "CHECKOUT_URL": f"{base}/payments/payfast/ipn",
        "TRAN_TYPE": "ECOMM_PURCHASE",
    }
    inputs = "\n".join(
        f'<input type="hidden" name="{html.escape(k)}" value="{html.escape(str(v))}">' for k, v in fields.items()
    )
    return f"""<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Secure Payment</title></head>
<body style="font-family:sans-serif;text-align:center;padding-top:80px;color:#1F3A5F">
<p>Taking you to PayFast's secure payment page…</p>
<form id="pf" method="post" action="{html.escape(cfg.post_url)}">{inputs}
<noscript><button type="submit">Continue</button></noscript></form>
<script>document.getElementById('pf').submit();</script></body></html>"""


def verify_callback(params: dict) -> tuple[bool, bool]:
    """Returns (hash_valid, payment_success)."""
    basket_id = params.get("basket_id", "")
    err_code = params.get("err_code", "")
    received = (params.get("validation_hash") or "").lower()
    cfg = config()
    raw = f"{basket_id}|{cfg.secured_key}|{cfg.merchant_id}|{err_code}"
    expected = hashlib.sha256(raw.encode()).hexdigest()
    valid = bool(received) and hmac.compare_digest(expected, received)
    return valid, err_code in ("000", "00")
