from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from ..database import get_db
from ..deps import get_current_user, get_store_settings
from ..models import Order, OrderItem, OrderStatus, PaymentMethod, PaymentStatus, User
from ..payments import payfast
from ..schemas import (
    OrderCreate,
    OrderCreatedOut,
    OrderOut,
    QuoteIn,
    QuoteLine,
    QuoteOut,
)
from ..services import build_quote, new_order_number, restock_and_cancel

router = APIRouter(tags=["Cart & Orders"])


def _quote_out(q) -> QuoteOut:
    return QuoteOut(
        lines=[
            QuoteLine(
                product_id=l.product.id,
                name=l.product.name,
                unit_price=float(l.unit_price),
                quantity=l.item.quantity,
                line_total=float(l.line_total),
            )
            for l in q.lines
        ],
        subtotal=float(q.subtotal),
        discount=float(q.discount),
        delivery_fee=float(q.delivery_fee),
        total=float(q.total),
        promo_code=q.promo.code if q.promo else None,
        promo_message=q.promo_message,
    )


@router.post("/cart/quote", response_model=QuoteOut)
def quote(data: QuoteIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    """Cart ka hisaab: subtotal, promo discount, delivery aur total (server par)."""
    return _quote_out(build_quote(db, data.items, data.promo_code, user.id))


@router.post("/orders", response_model=OrderCreatedOut, status_code=201)
def create_order(data: OrderCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    st = get_store_settings(db)
    enabled = {PaymentMethod.cod: st.cod_enabled, PaymentMethod.payfast: st.payfast_enabled, PaymentMethod.card: st.card_enabled}
    if not enabled.get(data.payment_method):
        raise HTTPException(400, "This payment method is not available right now")

    q = build_quote(db, data.items, data.promo_code, user.id, lock=True)
    if data.promo_code and data.promo_code.strip() and q.promo is None:
        raise HTTPException(400, q.promo_message or "Invalid promo code")

    order = Order(
        order_number=new_order_number(),
        user_id=user.id,
        payment_method=data.payment_method,
        subtotal=q.subtotal,
        discount=q.discount,
        delivery_fee=q.delivery_fee,
        total=q.total,
        promo_code=q.promo.code if q.promo else None,
        customer_name=data.customer_name.strip(),
        customer_phone=data.customer_phone.strip(),
        customer_email=data.customer_email or user.email,
        address=data.address.strip(),
        city=data.city.strip(),
        notes=data.notes,
    )
    for line in q.lines:
        p = line.product
        p.stock -= line.item.quantity
        order.items.append(
            OrderItem(
                product_id=p.id,
                product_name=p.name,
                image=(p.images or [None])[0],
                unit_price=line.unit_price,
                quantity=line.item.quantity,
                size=line.item.size,
                color=line.item.color,
            )
        )
    if q.promo:
        q.promo.used_count += 1
    db.add(order)
    db.commit()
    db.refresh(order)

    payment_url = None
    if order.payment_method in (PaymentMethod.payfast, PaymentMethod.card):
        payment_url = payfast.checkout_url(order.order_number)
    return OrderCreatedOut(order=OrderOut.model_validate(order), payment_url=payment_url)


@router.get("/orders", response_model=list[OrderOut])
def my_orders(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return db.scalars(
        select(Order).options(selectinload(Order.items)).where(Order.user_id == user.id).order_by(Order.created_at.desc())
    ).all()


def _own_order(db: Session, order_id: int, user: User) -> Order:
    order = db.get(Order, order_id)
    if order is None or order.user_id != user.id:
        raise HTTPException(404, "Order not found")
    return order


@router.get("/orders/{order_id}", response_model=OrderOut)
def order_detail(order_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return _own_order(db, order_id, user)


@router.post("/orders/{order_id}/cancel", response_model=OrderOut)
def cancel_order(order_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    order = _own_order(db, order_id, user)
    if order.status not in (OrderStatus.pending, OrderStatus.confirmed):
        raise HTTPException(400, "This order can no longer be cancelled. Please contact support.")
    if order.payment_status == PaymentStatus.paid:
        raise HTTPException(400, "To cancel a paid order, please contact support (for a refund)")
    restock_and_cancel(db, order)
    db.commit()
    return order


@router.post("/orders/{order_id}/pay", response_model=OrderCreatedOut)
def retry_payment(order_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    """Online payment fail ho gayi ho to dobara try karne ke liye."""
    order = _own_order(db, order_id, user)
    if order.payment_method == PaymentMethod.cod:
        raise HTTPException(400, "Cash on delivery orders do not need online payment")
    if order.payment_status == PaymentStatus.paid or order.status == OrderStatus.cancelled:
        raise HTTPException(400, "This order cannot be paid")
    return OrderCreatedOut(order=OrderOut.model_validate(order), payment_url=payfast.checkout_url(order.order_number))
