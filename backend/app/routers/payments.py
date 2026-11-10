import html

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..models import Order, OrderStatus, PaymentStatus
from ..payments import payfast
from ..services import mark_paid

router = APIRouter(prefix="/payments", tags=["Payments"], include_in_schema=True)

PAGE = """<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title><style>
body{{font-family:-apple-system,Roboto,sans-serif;background:#F7F5F2;color:#1F3A5F;margin:0;padding:32px;text-align:center}}
.card{{background:#fff;border-radius:16px;padding:28px;max-width:420px;margin:40px auto;box-shadow:0 6px 24px rgba(31,58,95,.08)}}
.amt{{font-size:28px;font-weight:700;margin:12px 0}} button{{width:100%;padding:14px;border:0;border-radius:12px;
font-size:16px;font-weight:600;margin-top:12px;cursor:pointer}} .ok{{background:#E07A5F;color:#fff}}
.no{{background:#eee;color:#333}} .tag{{display:inline-block;background:#FDECE7;color:#B5533A;padding:4px 10px;border-radius:20px;font-size:12px}}
</style></head><body><div class="card">{body}</div></body></html>"""


def _result_redirect(order: Order, ok: bool) -> RedirectResponse:
    status = "success" if ok else "failed"
    return RedirectResponse(f"/payments/result?status={status}&order={order.order_number}", status_code=303)


def _order_by_number(db: Session, number: str) -> Order:
    order = db.scalar(select(Order).where(Order.order_number == number))
    if order is None:
        raise HTTPException(404, "Order not found")
    return order


@router.get("/checkout/{order_number}", response_class=HTMLResponse)
def checkout(order_number: str, sig: str = "", db: Session = Depends(get_db)):
    if not payfast.verify_order_sig(order_number, sig):
        raise HTTPException(403, "Invalid payment link")
    order = _order_by_number(db, order_number)
    if order.payment_status == PaymentStatus.paid:
        return _result_redirect(order, True)
    if order.status == OrderStatus.cancelled:
        return _result_redirect(order, False)

    if payfast.is_configured():
        try:
            token = payfast.get_access_token(order.order_number, order.total)
        except payfast.PayFastError:
            return HTMLResponse(
                PAGE.format(title="Error", body="<h3>Could not reach the payment service</h3><p>Please try again in a little while.</p>"),
                status_code=502,
            )
        return HTMLResponse(payfast.build_post_form(order, token))

    if not payfast.config().demo_mode:
        return HTMLResponse(PAGE.format(title="Unavailable", body="<h3>Online payment is not available right now</h3>"), status_code=503)

    # Demo mode: PayFast keys abhi nahi lagi. Sirf testing ke liye.
    sig_q = html.escape(sig)
    body = f"""<span class="tag">DEMO / TEST MODE</span>
<h3>Basit Collection - Secure Payment</h3><p>Order {html.escape(order.order_number)}</p>
<div class="amt">Rs {float(order.total):,.0f}</div>
<p style="font-size:13px;color:#666">The real PayFast page will open here once PayFast keys are configured.</p>
<form method="post" action="/payments/demo/{html.escape(order.order_number)}?sig={sig_q}&result=success"><button class="ok">Pay (test success)</button></form>
<form method="post" action="/payments/demo/{html.escape(order.order_number)}?sig={sig_q}&result=failed"><button class="no">Cancel (test fail)</button></form>"""
    return HTMLResponse(PAGE.format(title="Payment", body=body))


@router.post("/demo/{order_number}")
def demo_result(order_number: str, sig: str = "", result: str = "failed", db: Session = Depends(get_db)):
    cfg = payfast.config()
    if not cfg.demo_mode or cfg.configured:
        raise HTTPException(404)
    if not payfast.verify_order_sig(order_number, sig):
        raise HTTPException(403, "Invalid payment link")
    order = _order_by_number(db, order_number)
    ok = result == "success"
    if ok:
        mark_paid(db, order, f"DEMO-{order_number}")
    elif order.payment_status != PaymentStatus.paid:
        order.payment_status = PaymentStatus.failed
    db.commit()
    return _result_redirect(order, ok)


def _handle_payfast(params: dict, db: Session) -> tuple[Order | None, bool]:
    valid, success = payfast.verify_callback(params)
    order = db.scalar(select(Order).where(Order.order_number == params.get("basket_id", "")))
    if order is None or not valid:
        return order, False
    if success:
        mark_paid(db, order, params.get("transaction_id"))
    elif order.payment_status != PaymentStatus.paid:
        order.payment_status = PaymentStatus.failed
    db.commit()
    return order, success and order.payment_status == PaymentStatus.paid


@router.api_route("/payfast/return", methods=["GET", "POST"])
async def payfast_return(request: Request, db: Session = Depends(get_db)):
    params = dict(request.query_params)
    if request.method == "POST":
        params.update(dict(await request.form()))
    order, ok = _handle_payfast(params, db)
    if order is None:
        return RedirectResponse("/payments/result?status=failed", status_code=303)
    return _result_redirect(order, ok)


@router.api_route("/payfast/ipn", methods=["GET", "POST"])
async def payfast_ipn(request: Request, db: Session = Depends(get_db)):
    params = dict(request.query_params)
    if request.method == "POST":
        params.update(dict(await request.form()))
    order, ok = _handle_payfast(params, db)
    return {"received": True, "paid": ok}


@router.get("/result", response_class=HTMLResponse)
def result(status: str = "failed", order: str = ""):
    if status == "success":
        body = f"<h2>✅ Payment successful</h2><p>Order {html.escape(order)} is confirmed. Thank you!</p>"
    else:
        body = f"<h2>Payment failed</h2><p>Payment for order {html.escape(order)} was not completed. Please try again in the app.</p>"
    return HTMLResponse(PAGE.format(title="Payment Result", body=body))
