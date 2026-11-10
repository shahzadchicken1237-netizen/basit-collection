"""JSON admin endpoints (for a future admin app). The web admin panel is at /admin."""

from fastapi import APIRouter, Depends, File, HTTPException, UploadFile
from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from ..database import get_db
from ..deps import get_admin_user
from ..models import Order, OrderStatus, PaymentStatus, Product, User
from ..schemas import OrderOut, OrderStatusUpdate
from ..services import restock_and_cancel

router = APIRouter(prefix="/admin-api", tags=["Admin API"], dependencies=[Depends(get_admin_user)])


def save_upload(file: UploadFile) -> str:
    """Tasveer ko check kar ke, chhota (1600px) kar ke WEBP mein save karta hai."""
    from ..admin_panel.core import save_image  # circular import se bachne ke liye

    return save_image(file.file.read())


@router.post("/upload")
def upload_image(file: UploadFile = File(...)):
    return {"url": save_upload(file)}


@router.get("/stats")
def stats(db: Session = Depends(get_db)):
    paid_or_cod = Order.status != OrderStatus.cancelled
    return {
        "orders_total": db.scalar(select(func.count(Order.id))),
        "orders_pending": db.scalar(select(func.count(Order.id)).where(Order.status == OrderStatus.pending)),
        "revenue": float(db.scalar(select(func.coalesce(func.sum(Order.total), 0)).where(paid_or_cod)) or 0),
        "customers": db.scalar(select(func.count(User.id)).where(User.is_admin.is_(False))),
        "low_stock": db.scalar(select(func.count(Product.id)).where(Product.stock <= 5, Product.is_active.is_(True))),
    }


@router.get("/orders", response_model=list[OrderOut])
def all_orders(status: OrderStatus | None = None, db: Session = Depends(get_db)):
    stmt = select(Order).options(selectinload(Order.items)).order_by(Order.created_at.desc()).limit(200)
    if status:
        stmt = stmt.where(Order.status == status)
    return db.scalars(stmt).all()


@router.patch("/orders/{order_id}", response_model=OrderOut)
def update_order(order_id: int, data: OrderStatusUpdate, db: Session = Depends(get_db)):
    order = db.get(Order, order_id)
    if order is None:
        raise HTTPException(404, "Order not found")
    if data.status == OrderStatus.cancelled:
        restock_and_cancel(db, order)
    elif data.status:
        if order.status == OrderStatus.cancelled:
            raise HTTPException(400, "A cancelled order cannot be reopened")
        order.status = data.status
    if data.payment_status:
        order.payment_status = data.payment_status
    if order.status == OrderStatus.delivered and order.payment_status == PaymentStatus.pending:
        order.payment_status = PaymentStatus.paid  # COD collected on delivery
    db.commit()
    return order
