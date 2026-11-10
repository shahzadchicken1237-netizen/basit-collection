"""Admin panel ki buniyad: templates, login session, CSRF, flash messages,
tareekh/qeemat ke formatters aur tasveer save karna."""

from __future__ import annotations

import io
import re
import secrets
import time
import uuid
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from pathlib import Path
from urllib.parse import urlencode

from fastapi import HTTPException, Request
from fastapi.templating import Jinja2Templates
from PIL import Image, ImageOps, UnidentifiedImageError
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..config import settings
from ..database import SessionLocal
from ..models import User

HERE = Path(__file__).resolve().parent
UPLOAD_DIR = HERE.parent.parent / "uploads"

# Pakistan Standard Time (DST nahi hota)
PKT = timezone(timedelta(hours=5), "PKT")

templates = Jinja2Templates(directory=str(HERE / "templates"))


# ---------------------------------------------------------------------------
# Formatters
# ---------------------------------------------------------------------------

def rs(v) -> str:
    if v is None:
        return "—"
    return "Rs " + f"{float(v):,.0f}"


def to_pkt(dt: datetime | None) -> datetime | None:
    if dt is None:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(PKT)


def fmt_dt(dt: datetime | None, fmt: str = "%d %b %Y, %I:%M %p") -> str:
    d = to_pkt(dt)
    return d.strftime(fmt) if d else "—"


def ago(dt: datetime | None) -> str:
    if dt is None:
        return "—"
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    s = int((datetime.now(timezone.utc) - dt).total_seconds())
    if s < 60:
        return "just now"
    if s < 3600:
        return f"{s // 60}m ago"
    if s < 86400:
        return f"{s // 3600}h ago"
    if s < 86400 * 7:
        return f"{s // 86400}d ago"
    return fmt_dt(dt, "%d %b %Y")


def dt_input(dt: datetime | None) -> str:
    """<input type=datetime-local> ki value (PKT mein)."""
    d = to_pkt(dt)
    return d.strftime("%Y-%m-%dT%H:%M") if d else ""


def parse_dt_input(v: str | None) -> datetime | None:
    """datetime-local (PKT) -> UTC datetime."""
    v = (v or "").strip()
    if not v:
        return None
    try:
        return datetime.fromisoformat(v).replace(tzinfo=PKT).astimezone(timezone.utc)
    except ValueError:
        return None


def enum_val(v) -> str:
    return getattr(v, "value", v) or ""


STATUS_META = {
    "pending": ("Pending", "amber"),
    "confirmed": ("Confirmed", "blue"),
    "processing": ("Packing", "violet"),
    "shipped": ("Shipped", "indigo"),
    "delivered": ("Delivered", "green"),
    "cancelled": ("Cancelled", "red"),
}
PAYMENT_META = {
    "pending": ("Unpaid", "amber"),
    "paid": ("Paid", "green"),
    "failed": ("Failed", "red"),
    "refunded": ("Refunded", "gray"),
}
METHOD_LABEL = {"cod": "Cash on Delivery", "payfast": "PayFast", "card": "Card"}

CATEGORY_ICONS = [
    "clothing", "shoes", "store", "men", "women", "kids", "grocery", "household", "accessories", "bags", "other",
]

def wa_number(phone: str | None) -> str:
    """WhatsApp link ke liye: '0300 1234567' -> '923001234567'."""
    d = re.sub(r"\D", "", phone or "")
    if d.startswith("00"):
        d = d[2:]
    if d.startswith("0"):
        d = "92" + d[1:]
    return d


templates.env.filters.update(rs=rs, dt=fmt_dt, ago=ago, dt_input=dt_input, ev=enum_val, wa=wa_number)
templates.env.globals.update(
    STATUS_META=STATUS_META,
    PAYMENT_META=PAYMENT_META,
    METHOD_LABEL=METHOD_LABEL,
    APP_NAME=settings.APP_NAME,
)


def slugify(s: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")
    return s or "item"


def unique_slug(db: Session, model, base: str, exclude_id: int | None = None) -> str:
    base = slugify(base)
    slug, n = base, 2
    while True:
        stmt = select(model.id).where(model.slug == slug)
        found = db.scalar(stmt)
        if found is None or found == exclude_id:
            return slug
        slug = f"{base}-{n}"
        n += 1


def to_decimal(v, default: Decimal | None = None) -> Decimal | None:
    v = (str(v) if v is not None else "").replace(",", "").strip()
    if not v:
        return default
    try:
        d = Decimal(v)
    except Exception:
        return default
    return d


def to_int(v, default: int | None = None) -> int | None:
    v = (str(v) if v is not None else "").strip()
    if not v:
        return default
    try:
        return int(float(v))
    except ValueError:
        return default


def split_list(v: str | None) -> list[str]:
    """'S, M ,L' -> ['S','M','L'] (duplicates hata kar)."""
    out: list[str] = []
    for part in (v or "").split(","):
        p = part.strip()
        if p and p.lower() not in (x.lower() for x in out):
            out.append(p)
    return out


# ---------------------------------------------------------------------------
# Auth + CSRF + flash
# ---------------------------------------------------------------------------

class AdminRequired(Exception):
    """Login nahi hai -> login page par bhejna."""

    def __init__(self, next_url: str = "/admin"):
        self.next_url = next_url


def get_admin(request: Request) -> User | None:
    admin_id = request.session.get("admin_id")
    if not admin_id:
        return None
    with SessionLocal() as db:
        u = db.get(User, admin_id)
        if u and u.is_admin and u.is_active:
            return u
    return None


def require_admin(request: Request) -> User:
    u = get_admin(request)
    if u is None:
        raise AdminRequired(str(request.url.path))
    return u


def csrf_token(request: Request) -> str:
    tok = request.session.get("csrf")
    if not tok:
        tok = secrets.token_urlsafe(24)
        request.session["csrf"] = tok
    return tok


async def form_with_csrf(request: Request):
    form = await request.form()
    sent = form.get("_csrf") or request.headers.get("x-csrf-token")
    if not sent or not secrets.compare_digest(str(sent), str(request.session.get("csrf", ""))):
        raise HTTPException(400, "Your session expired. Please refresh the page and try again.")
    return form


def flash(request: Request, message: str, kind: str = "success") -> None:
    request.session.setdefault("flash", [])
    msgs = list(request.session["flash"])
    msgs.append({"m": message, "k": kind})
    request.session["flash"] = msgs


def pop_flash(request: Request) -> list[dict]:
    return request.session.pop("flash", []) or []


# Login ki baar baar ghalat koshish rokne ke liye (IP par, 10 min mein 8 dafa)
_attempts: dict[str, list[float]] = {}


def login_blocked(ip: str) -> bool:
    now = time.time()
    hits = [t for t in _attempts.get(ip, []) if now - t < 600]
    _attempts[ip] = hits
    return len(hits) >= 8


def login_failed(ip: str) -> None:
    _attempts.setdefault(ip, []).append(time.time())


def login_ok(ip: str) -> None:
    _attempts.pop(ip, None)


def url_with(request: Request, **params) -> str:
    """Maujooda URL ke query params badal kar naya link (filters/pagination)."""
    q = dict(request.query_params)
    for k, v in params.items():
        if v in (None, ""):
            q.pop(k, None)
        else:
            q[k] = str(v)
    return str(request.url.path) + ("?" + urlencode(q) if q else "")


templates.env.globals["url_with"] = url_with


def _nav_counts() -> dict:
    from ..models import Order, OrderStatus  # local import (circular se bachao)

    with SessionLocal() as db:
        pending = db.scalar(select(func.count(Order.id)).where(Order.status == OrderStatus.pending)) or 0
    return {"orders": pending}


def render(request: Request, name: str, nav: str = "", status_code: int = 200, **ctx):
    admin = ctx.pop("admin", None) or get_admin(request)
    base = {
        "request": request,
        "admin": admin,
        "nav": nav,
        "csrf": csrf_token(request),
        "flashes": pop_flash(request),
        "nav_counts": _nav_counts() if admin else {},
    }
    base.update(ctx)
    return templates.TemplateResponse(request, name, base, status_code=status_code)


# ---------------------------------------------------------------------------
# Images
# ---------------------------------------------------------------------------

MAX_SIDE = 1600


def save_image(data: bytes) -> str:
    """Tasveer check karta hai, seedhi karta hai (EXIF), 1600px tak chhoti karta
    hai aur WEBP mein save karta hai. Wapas '/uploads/xyz.webp'."""
    if len(data) > settings.MAX_UPLOAD_MB * 1024 * 1024 * 3:  # resize se pehle 3x tak qubool
        raise HTTPException(400, f"Image is too large (max {settings.MAX_UPLOAD_MB * 3} MB)")
    try:
        img = Image.open(io.BytesIO(data))
        img.load()
    except (UnidentifiedImageError, OSError):
        raise HTTPException(400, "Please upload a valid JPG, PNG or WEBP image")
    if (img.format or "").upper() not in {"JPEG", "PNG", "WEBP", "MPO"}:
        raise HTTPException(400, "Only JPG, PNG or WEBP images are allowed")
    img = ImageOps.exif_transpose(img)
    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGBA" if "A" in img.getbands() else "RGB")
    img.thumbnail((MAX_SIDE, MAX_SIDE), Image.LANCZOS)
    buf = io.BytesIO()
    img.save(buf, "WEBP", quality=86, method=5)
    webp = buf.getvalue()
    name = f"{uuid.uuid4().hex}.webp"

    if cloudinary_enabled():
        return _upload_cloudinary(webp, name)

    UPLOAD_DIR.mkdir(exist_ok=True)
    (UPLOAD_DIR / name).write_bytes(webp)
    return f"/uploads/{name}"


def cloudinary_enabled() -> bool:
    return bool(settings.CLOUDINARY_CLOUD_NAME and settings.CLOUDINARY_API_KEY and settings.CLOUDINARY_API_SECRET)


def _upload_cloudinary(data: bytes, name: str) -> str:
    """Cloudinary par signed upload (koi SDK nahi). Wapas https link."""
    import hashlib

    import httpx

    ts = str(int(time.time()))
    public_id = name.rsplit(".", 1)[0]
    params = {"folder": settings.CLOUDINARY_FOLDER, "public_id": public_id, "timestamp": ts}
    to_sign = "&".join(f"{k}={params[k]}" for k in sorted(params)) + settings.CLOUDINARY_API_SECRET
    signature = hashlib.sha1(to_sign.encode()).hexdigest()
    try:
        r = httpx.post(
            f"https://api.cloudinary.com/v1_1/{settings.CLOUDINARY_CLOUD_NAME}/image/upload",
            data={**params, "api_key": settings.CLOUDINARY_API_KEY, "signature": signature},
            files={"file": (name, data, "image/webp")},
            timeout=60,
        )
        j = r.json()
    except (httpx.HTTPError, ValueError) as e:
        raise HTTPException(502, f"Could not upload to Cloudinary ({type(e).__name__}). Please try again.")
    url = j.get("secure_url")
    if not url:
        msg = (j.get("error") or {}).get("message", "unknown error")
        raise HTTPException(502, f"Cloudinary rejected the upload: {msg}")
    return url


templates.env.globals["cloudinary_enabled"] = cloudinary_enabled
