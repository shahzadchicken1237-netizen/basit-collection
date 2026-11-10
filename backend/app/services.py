"""Pricing, promo codes and stock logic. Prices always come from the database,
never from the app, so nobody can change a price from their phone."""

import secrets
from dataclasses import dataclass, field
from datetime import datetime, timezone
from decimal import ROUND_HALF_UP, Decimal

from fastapi import HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .deps import get_store_settings
from .models import (
    DiscountType,
    Order,
    OrderStatus,
    PaymentStatus,
    Product,
    PromoCode,
    utcnow,
)
from .schemas import CartItemIn

TWO = Decimal("0.01")


def money(v: Decimal) -> Decimal:
    return Decimal(v).quantize(TWO, rounding=ROUND_HALF_UP)


@dataclass
class PricedLine:
    product: Product
    item: CartItemIn
    unit_price: Decimal

    @property
    def line_total(self) -> Decimal:
        return money(self.unit_price * self.item.quantity)


@dataclass
class Quote:
    lines: list[PricedLine] = field(default_factory=list)
    subtotal: Decimal = Decimal(0)
    discount: Decimal = Decimal(0)
    delivery_fee: Decimal = Decimal(0)
    total: Decimal = Decimal(0)
    promo: PromoCode | None = None
    promo_message: str | None = None


def _aware(dt: datetime | None) -> datetime | None:
    if dt is not None and dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def check_promo(db: Session, code: str, subtotal: Decimal, user_id: int | None) -> tuple[PromoCode | None, Decimal, str]:
    promo = db.scalar(select(PromoCode).where(func.upper(PromoCode.code) == code.strip().upper()))
    now = utcnow()
    if promo is None or not promo.is_active:
        return None, Decimal(0), "Invalid promo code"
    if promo.valid_from and _aware(promo.valid_from) > now:
        return None, Decimal(0), "This promo code is not active yet"
    if promo.valid_to and _aware(promo.valid_to) < now:
        return None, Decimal(0), "This promo code has expired"
    if promo.usage_limit is not None and promo.used_count >= promo.usage_limit:
        return None, Decimal(0), "This promo code has reached its usage limit"
    if subtotal < (promo.min_order_amount or 0):
        return None, Decimal(0), f"This code is valid on orders above Rs {promo.min_order_amount:,.0f}"
    if user_id is not None and promo.per_user_limit:
        used = db.scalar(
            select(func.count(Order.id)).where(
                Order.user_id == user_id,
                func.upper(Order.promo_code) == promo.code.upper(),
                Order.status != OrderStatus.cancelled,
            )
        )
        if used >= promo.per_user_limit:
            return None, Decimal(0), "Aap ye promo code pehle istemal kar chuke hain"

    if promo.discount_type == DiscountType.percent:
        discount = subtotal * promo.value / 100
    else:
        discount = promo.value
    if promo.max_discount is not None:
        discount = min(discount, promo.max_discount)
    discount = money(min(discount, subtotal))
    return promo, discount, f"Congratulations! You saved Rs {discount:,.0f}"


def build_quote(
    db: Session,
    items: list[CartItemIn],
    promo_code: str | None,
    user_id: int | None,
    lock: bool = False,
) -> Quote:
    ids = {i.product_id for i in items}
    stmt = select(Product).where(Product.id.in_(ids))
    if lock:
        stmt = stmt.with_for_update()
    products = {p.id: p for p in db.scalars(stmt)}

    q = Quote()
    needed: dict[int, int] = {}
    for item in items:
        p = products.get(item.product_id)
        if p is None or not p.is_active:
            raise HTTPException(400, "A product in your cart is no longer available")
        if p.sizes and item.size not in p.sizes:
            raise HTTPException(400, f"Please select a size for '{p.name}'")
        if p.colors and item.color not in p.colors:
            raise HTTPException(400, f"Please select a color for '{p.name}'")
        needed[p.id] = needed.get(p.id, 0) + item.quantity
        if needed[p.id] > p.stock:
            raise HTTPException(400, f"Only {p.stock} left in stock for '{p.name}'")
        q.lines.append(PricedLine(product=p, item=item, unit_price=money(p.final_price)))

    q.subtotal = money(sum((l.line_total for l in q.lines), Decimal(0)))

    if promo_code and promo_code.strip():
        promo, discount, msg = check_promo(db, promo_code, q.subtotal, user_id)
        q.promo, q.discount, q.promo_message = promo, discount, msg

    st = get_store_settings(db)
    after_discount = q.subtotal - q.discount
    if st.free_delivery_above is not None and after_discount >= st.free_delivery_above:
        q.delivery_fee = Decimal(0)
    else:
        q.delivery_fee = money(st.delivery_fee or 0)
    q.total = money(after_discount + q.delivery_fee)
    return q


def new_order_number() -> str:
    return "BC" + datetime.now(timezone.utc).strftime("%y%m%d") + secrets.token_hex(3).upper()


def restock_and_cancel(db: Session, order: Order) -> None:
    """Cancel an order and put its items back in stock (idempotent)."""
    if order.status == OrderStatus.cancelled:
        return
    for it in order.items:
        if it.product_id:
            p = db.get(Product, it.product_id, with_for_update=True)
            if p:
                p.stock += it.quantity
    if order.promo_code:
        promo = db.scalar(select(PromoCode).where(func.upper(PromoCode.code) == order.promo_code.upper()))
        if promo and promo.used_count > 0:
            promo.used_count -= 1
    order.status = OrderStatus.cancelled
    if order.payment_status == PaymentStatus.pending:
        order.payment_status = PaymentStatus.failed


def mark_paid(db: Session, order: Order, transaction_id: str | None) -> None:
    if order.payment_status == PaymentStatus.paid:
        return
    order.payment_status = PaymentStatus.paid
    order.transaction_id = transaction_id
    if order.status == OrderStatus.pending:
        order.status = OrderStatus.confirmed
