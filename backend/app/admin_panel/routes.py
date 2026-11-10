"""Admin panel ke saare pages (/admin/...)."""

from __future__ import annotations

import math
import secrets
import string
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from decimal import Decimal

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import JSONResponse, RedirectResponse
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from ..database import get_db
from ..deps import get_store_settings
from ..payments import payfast
from ..models import (
    Banner,
    Category,
    DiscountType,
    Order,
    OrderItem,
    OrderStatus,
    PaymentStatus,
    Product,
    PromoCode,
    User,
)
from ..security import hash_password, verify_password
from ..services import mark_paid, restock_and_cancel
from .core import (
    CATEGORY_ICONS,
    PKT,
    flash,
    form_with_csrf,
    get_admin,
    login_blocked,
    login_failed,
    login_ok,
    parse_dt_input,
    render,
    require_admin,
    save_image,
    split_list,
    to_decimal,
    to_int,
    unique_slug,
)

router = APIRouter(prefix="/admin", include_in_schema=False)
PER_PAGE = 20


def go(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def paginate(db: Session, stmt, page: int, per_page: int = PER_PAGE):
    total = db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0
    pages = max(1, math.ceil(total / per_page))
    page = min(max(1, page), pages)
    items = db.scalars(stmt.limit(per_page).offset((page - 1) * per_page)).unique().all()
    return items, {"page": page, "pages": pages, "total": total, "per_page": per_page}


def today_start_utc() -> datetime:
    now = datetime.now(PKT)
    return now.replace(hour=0, minute=0, second=0, microsecond=0).astimezone(timezone.utc)


# ===========================================================================
# Login / logout
# ===========================================================================

@router.get("/login")
def login_page(request: Request, next: str = "/admin"):
    if get_admin(request):
        return go(next if next.startswith("/admin") else "/admin")
    return render(request, "login.html", next=next, error=None, email="")


@router.post("/login")
async def login(request: Request, db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    ip = request.client.host if request.client else "?"
    email = str(form.get("email", "")).strip().lower()
    password = str(form.get("password", ""))
    nxt = str(form.get("next", "/admin"))
    if not nxt.startswith("/admin") or nxt.startswith("/admin/login"):
        nxt = "/admin"

    if login_blocked(ip):
        return render(request, "login.html", next=nxt, email=email, status_code=429,
                      error="Too many attempts. Please wait 10 minutes and try again.")

    user = db.scalar(select(User).where(or_(func.lower(User.email) == email, User.phone == email)))
    if not (user and user.is_admin and user.is_active and verify_password(password, user.password_hash)):
        login_failed(ip)
        return render(request, "login.html", next=nxt, email=email, status_code=400,
                      error="Incorrect email or password.")
    login_ok(ip)
    request.session.clear()
    request.session["admin_id"] = user.id
    flash(request, f"Welcome back, {user.name.split()[0]}! 👋")
    return go(nxt)


@router.post("/logout")
async def logout(request: Request):
    await form_with_csrf(request)
    request.session.clear()
    return go("/admin/login")


# ===========================================================================
# Dashboard
# ===========================================================================

@router.get("")
@router.get("/")
def dashboard(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    active = Order.status != OrderStatus.cancelled
    t0 = today_start_utc()

    def total(*conds):
        return db.scalar(select(func.coalesce(func.sum(Order.total), 0)).where(*conds)) or 0

    def count(*conds):
        return db.scalar(select(func.count(Order.id)).where(*conds)) or 0

    stats = {
        "today_sales": total(active, Order.created_at >= t0),
        "today_orders": count(Order.created_at >= t0),
        "yesterday_sales": total(active, Order.created_at >= t0 - timedelta(days=1), Order.created_at < t0),
        "total_sales": total(active),
        "received": total(Order.payment_status == PaymentStatus.paid),
        "pending_orders": count(Order.status == OrderStatus.pending),
        "to_ship": count(Order.status.in_([OrderStatus.confirmed, OrderStatus.processing])),
        "orders_total": count(),
        "customers": db.scalar(select(func.count(User.id)).where(User.is_admin.is_(False))) or 0,
        "new_customers": db.scalar(
            select(func.count(User.id)).where(User.is_admin.is_(False), User.created_at >= t0 - timedelta(days=7))
        ) or 0,
        "products": db.scalar(select(func.count(Product.id)).where(Product.is_active.is_(True))) or 0,
        "out_of_stock": db.scalar(select(func.count(Product.id)).where(Product.stock <= 0, Product.is_active.is_(True))) or 0,
    }

    # 14 din ka chart (PKT dinon ke hisaab se)
    days = 14
    start = t0 - timedelta(days=days - 1)
    rows = db.execute(select(Order.created_at, Order.total).where(active, Order.created_at >= start)).all()
    by_day: dict[str, list] = defaultdict(lambda: [0.0, 0])
    for created, tot in rows:
        key = created.astimezone(PKT).strftime("%Y-%m-%d")
        by_day[key][0] += float(tot)
        by_day[key][1] += 1
    chart = []
    for i in range(days):
        d = (start + timedelta(days=i)).astimezone(PKT)
        key = d.strftime("%Y-%m-%d")
        chart.append({"label": d.strftime("%d %b"), "day": d.strftime("%a"), "sales": by_day[key][0], "orders": by_day[key][1]})

    status_counts = dict(db.execute(select(Order.status, func.count(Order.id)).group_by(Order.status)).all())
    status_counts = {getattr(k, "value", k): v for k, v in status_counts.items()}

    top = db.execute(
        select(OrderItem.product_name, func.sum(OrderItem.quantity).label("qty"),
               func.sum(OrderItem.quantity * OrderItem.unit_price).label("amount"), func.max(OrderItem.image))
        .join(Order, Order.id == OrderItem.order_id)
        .where(active)
        .group_by(OrderItem.product_name)
        .order_by(func.sum(OrderItem.quantity).desc())
        .limit(5)
    ).all()

    recent = db.scalars(select(Order).options(selectinload(Order.items)).order_by(Order.created_at.desc()).limit(7)).all()
    low_stock = db.scalars(
        select(Product).where(Product.stock <= 5, Product.is_active.is_(True)).order_by(Product.stock).limit(6)
    ).all()

    hour = datetime.now(PKT).hour
    greeting = "Good morning" if hour < 12 else ("Good afternoon" if hour < 17 else "Good evening")
    return render(request, "dashboard.html", nav="dashboard", admin=admin, stats=stats, chart=chart,
                  status_counts=status_counts, top=top, recent=recent, low_stock=low_stock, greeting=greeting,
                  today=datetime.now(PKT))


# ===========================================================================
# Global search
# ===========================================================================

@router.get("/search")
def search(request: Request, q: str = "", admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    q = q.strip()
    orders = products = customers = []
    if len(q) >= 2:
        like = f"%{q}%"
        orders = db.scalars(select(Order).where(or_(Order.order_number.ilike(like), Order.customer_name.ilike(like),
                                                    Order.customer_phone.ilike(like))).order_by(Order.created_at.desc()).limit(10)).all()
        products = db.scalars(select(Product).where(or_(Product.name.ilike(like), Product.brand.ilike(like))).limit(10)).all()
        customers = db.scalars(select(User).where(User.is_admin.is_(False), or_(User.name.ilike(like), User.phone.ilike(like),
                                                                                  User.email.ilike(like))).limit(10)).all()
    return render(request, "search.html", admin=admin, q=q, orders=orders, products=products, customers=customers)


# ===========================================================================
# Orders
# ===========================================================================

STATUS_FLOW = ["pending", "confirmed", "processing", "shipped", "delivered"]


@router.get("/orders")
def orders_list(request: Request, q: str = "", status: str = "", payment: str = "", page: int = 1,
                admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    stmt = select(Order).options(selectinload(Order.items)).order_by(Order.created_at.desc())
    if q.strip():
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(Order.order_number.ilike(like), Order.customer_name.ilike(like),
                              Order.customer_phone.ilike(like), Order.city.ilike(like)))
    if status in {s.value for s in OrderStatus}:
        stmt = stmt.where(Order.status == OrderStatus(status))
    if payment in {s.value for s in PaymentStatus}:
        stmt = stmt.where(Order.payment_status == PaymentStatus(payment))
    items, pg = paginate(db, stmt, page)
    counts = {getattr(k, "value", k): v for k, v in db.execute(select(Order.status, func.count(Order.id)).group_by(Order.status)).all()}
    counts["all"] = sum(counts.values())
    return render(request, "orders.html", nav="orders", admin=admin, orders=items, pg=pg, q=q, status=status,
                  payment=payment, counts=counts)


def _order(db: Session, order_id: int) -> Order:
    o = db.scalar(select(Order).options(selectinload(Order.items), selectinload(Order.user)).where(Order.id == order_id))
    if not o:
        raise HTTPException(404, "Order not found")
    return o


@router.get("/orders/{order_id}")
def order_detail(request: Request, order_id: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    o = _order(db, order_id)
    customer_orders = db.scalar(select(func.count(Order.id)).where(Order.user_id == o.user_id)) or 0
    return render(request, "order_detail.html", nav="orders", admin=admin, o=o, flow=STATUS_FLOW,
                  customer_orders=customer_orders)


@router.post("/orders/{order_id}/status")
async def order_status(request: Request, order_id: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    o = _order(db, order_id)
    new = str(form.get("status", ""))
    if new not in {s.value for s in OrderStatus}:
        raise HTTPException(400, "Invalid status")
    if o.status == OrderStatus.cancelled:
        flash(request, "Cancelled orders cannot be changed (stock was already returned).", "error")
        return go(f"/admin/orders/{o.id}")
    if new == "cancelled":
        restock_and_cancel(db, o)
        flash(request, f"Order {o.order_number} cancelled and items returned to stock.")
    else:
        o.status = OrderStatus(new)
        if new == "delivered" and o.payment_method.value == "cod" and o.payment_status == PaymentStatus.pending:
            o.payment_status = PaymentStatus.paid  # COD ka cash mil gaya
        flash(request, f"Order marked as {new}.")
    db.commit()
    return go(f"/admin/orders/{o.id}")


@router.post("/orders/{order_id}/payment")
async def order_payment(request: Request, order_id: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    o = _order(db, order_id)
    new = str(form.get("payment_status", ""))
    if new == "paid":
        mark_paid(db, o, o.transaction_id or "MANUAL")
    elif new in {s.value for s in PaymentStatus}:
        o.payment_status = PaymentStatus(new)
    db.commit()
    flash(request, "Payment status updated.")
    return go(f"/admin/orders/{o.id}")


@router.post("/orders/{order_id}/notes")
async def order_notes(request: Request, order_id: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    o = _order(db, order_id)
    o.notes = str(form.get("notes", "")).strip() or None
    db.commit()
    flash(request, "Notes saved.")
    return go(f"/admin/orders/{o.id}")


@router.get("/orders/{order_id}/invoice")
def order_invoice(request: Request, order_id: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    o = _order(db, order_id)
    st = get_store_settings(db)
    return render(request, "invoice.html", admin=admin, o=o, store=st)


# ===========================================================================
# Products
# ===========================================================================

def _category_options(db: Session) -> list[tuple[int, str]]:
    cats = db.scalars(select(Category).order_by(Category.sort_order, Category.name)).all()
    tops = [c for c in cats if c.parent_id is None]
    out: list[tuple[int, str]] = []
    for t in tops:
        out.append((t.id, t.name))
        for c in cats:
            if c.parent_id == t.id:
                out.append((c.id, f"{t.name} › {c.name}"))
    seen = {i for i, _ in out}
    out += [(c.id, c.name) for c in cats if c.id not in seen]
    return out


@router.get("/products")
def products_list(request: Request, q: str = "", category: int | None = None, filter: str = "", page: int = 1,
                  admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    stmt = select(Product).options(selectinload(Product.category)).order_by(Product.id.desc())
    if q.strip():
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(Product.name.ilike(like), Product.brand.ilike(like)))
    if category:
        ids = [category] + list(db.scalars(select(Category.id).where(Category.parent_id == category)))
        stmt = stmt.where(Product.category_id.in_(ids))
    if filter == "active":
        stmt = stmt.where(Product.is_active.is_(True))
    elif filter == "hidden":
        stmt = stmt.where(Product.is_active.is_(False))
    elif filter == "low":
        stmt = stmt.where(Product.stock > 0, Product.stock <= 5)
    elif filter == "out":
        stmt = stmt.where(Product.stock <= 0)
    elif filter == "sale":
        stmt = stmt.where(Product.sale_price.is_not(None), Product.sale_price < Product.price)
    elif filter == "featured":
        stmt = stmt.where(Product.is_featured.is_(True))
    items, pg = paginate(db, stmt, page, 24)
    return render(request, "products.html", nav="products", admin=admin, products=items, pg=pg, q=q,
                  category=category, filter=filter, categories=_category_options(db))


def _product_from_form(db: Session, p: Product, form) -> dict[str, str]:
    errors: dict[str, str] = {}
    p.name = str(form.get("name", "")).strip()
    if len(p.name) < 2:
        errors["name"] = "Please enter a product name"
    p.brand = str(form.get("brand", "")).strip() or None
    p.description = str(form.get("description", "")).strip() or None
    cat_id = to_int(form.get("category_id"))
    if not cat_id or not db.get(Category, cat_id):
        errors["category_id"] = "Please choose a category"
    else:
        p.category_id = cat_id
    price = to_decimal(form.get("price"))
    if price is None or price <= 0:
        errors["price"] = "Enter a price greater than 0"
    else:
        p.price = price
    sale = to_decimal(form.get("sale_price"))
    if sale is not None and price is not None and sale >= price:
        errors["sale_price"] = "Sale price must be lower than the price"
    p.sale_price = sale if sale and sale > 0 else None
    p.sale_ends_at = parse_dt_input(form.get("sale_ends_at")) if p.sale_price else None
    stock = to_int(form.get("stock"), 0)
    p.stock = max(0, stock or 0)
    p.sizes = split_list(form.get("sizes"))
    p.colors = split_list(form.get("colors"))
    p.images = [u for u in split_list(form.get("images")) if u.startswith("/uploads/") or u.startswith("http")]
    p.is_featured = form.get("is_featured") == "on"
    p.is_active = form.get("is_active") == "on"
    return errors


@router.get("/products/new")
def product_new(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    p = Product(is_active=True, is_featured=False, stock=10, sizes=[], colors=[], images=[])
    return render(request, "product_form.html", nav="products", admin=admin, p=p, errors={},
                  categories=_category_options(db), is_new=True)


@router.post("/products/new")
async def product_create(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    p = Product()
    errors = _product_from_form(db, p, form)
    if errors:
        return render(request, "product_form.html", nav="products", admin=admin, p=p, errors=errors,
                      categories=_category_options(db), is_new=True, status_code=400)
    p.slug = unique_slug(db, Product, p.name)
    db.add(p)
    db.commit()
    flash(request, f"“{p.name}” added. It's now live in the app." if p.is_active else f"“{p.name}” saved as hidden.")
    return go("/admin/products/new" if form.get("_another") else f"/admin/products/{p.id}")


@router.get("/products/{pid}")
def product_edit(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    p = db.get(Product, pid)
    if not p:
        raise HTTPException(404, "Product not found")
    sold = db.scalar(select(func.coalesce(func.sum(OrderItem.quantity), 0)).join(Order, Order.id == OrderItem.order_id)
                     .where(OrderItem.product_id == pid, Order.status != OrderStatus.cancelled)) or 0
    return render(request, "product_form.html", nav="products", admin=admin, p=p, errors={},
                  categories=_category_options(db), is_new=False, sold=sold)


@router.post("/products/{pid}")
async def product_update(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    p = db.get(Product, pid)
    if not p:
        raise HTTPException(404, "Product not found")
    errors = _product_from_form(db, p, form)
    if errors:
        # commit nahi hota, is liye DB mein kuch nahi badalta; form mein likha hua wapas dikhta hai
        return render(request, "product_form.html", nav="products", admin=admin, p=p, errors=errors,
                      categories=_category_options(db), is_new=False, status_code=400)
    db.commit()
    flash(request, f"“{p.name}” updated.")
    return go(f"/admin/products/{p.id}")


@router.post("/products/{pid}/delete")
async def product_delete(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    p = db.get(Product, pid)
    if p:
        name = p.name
        db.delete(p)
        db.commit()
        flash(request, f"“{name}” deleted.")
    return go("/admin/products")


@router.post("/products/{pid}/toggle")
async def product_toggle(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    p = db.get(Product, pid)
    field = str(form.get("field", ""))
    if not p or field not in {"is_active", "is_featured"}:
        raise HTTPException(400, "Invalid request")
    setattr(p, field, not getattr(p, field))
    db.commit()
    return JSONResponse({"ok": True, "value": getattr(p, field)})


@router.post("/products-bulk")
async def product_bulk(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    ids = [int(i) for i in form.getlist("ids") if str(i).isdigit()]
    action = str(form.get("action", ""))
    if not ids:
        flash(request, "Select at least one product.", "error")
        return go(str(form.get("back") or "/admin/products"))
    prods = db.scalars(select(Product).where(Product.id.in_(ids))).all()
    for p in prods:
        if action == "activate":
            p.is_active = True
        elif action == "hide":
            p.is_active = False
        elif action == "feature":
            p.is_featured = True
        elif action == "unfeature":
            p.is_featured = False
        elif action == "clear_sale":
            p.sale_price, p.sale_ends_at = None, None
        elif action == "delete":
            db.delete(p)
    db.commit()
    flash(request, f"{len(prods)} product(s) updated.")
    return go(str(form.get("back") or "/admin/products"))


# ===========================================================================
# Image upload (AJAX)
# ===========================================================================

@router.post("/upload")
async def upload(request: Request, admin: User = Depends(require_admin)):
    form = await form_with_csrf(request)
    files = [f for f in form.getlist("files") if getattr(f, "filename", "")]
    if not files:
        return JSONResponse({"error": "No file selected"}, status_code=400)
    urls = []
    try:
        for f in files[:10]:
            urls.append(save_image(await f.read()))
    except HTTPException as e:
        return JSONResponse({"error": e.detail, "urls": urls}, status_code=400)
    return JSONResponse({"urls": urls})


# ===========================================================================
# Categories
# ===========================================================================

@router.get("/categories")
def categories_list(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    cats = db.scalars(select(Category).order_by(Category.sort_order, Category.name)).all()
    counts = dict(db.execute(select(Product.category_id, func.count(Product.id)).group_by(Product.category_id)).all())
    tops = [c for c in cats if c.parent_id is None]
    tree = [(t, [c for c in cats if c.parent_id == t.id]) for t in tops]
    orphans = [c for c in cats if c.parent_id is not None and c.parent_id not in {t.id for t in tops}]
    return render(request, "categories.html", nav="categories", admin=admin, tree=tree, orphans=orphans, counts=counts)


def _category_from_form(db: Session, c: Category, form) -> dict[str, str]:
    errors = {}
    c.name = str(form.get("name", "")).strip()
    if len(c.name) < 2:
        errors["name"] = "Please enter a category name"
    parent = to_int(form.get("parent_id"))
    c.parent_id = parent if parent and parent != c.id else None
    icon = str(form.get("icon", "")).strip()
    c.icon = icon if icon in CATEGORY_ICONS else None
    c.image_url = str(form.get("image_url", "")).strip() or None
    c.sort_order = to_int(form.get("sort_order"), 0) or 0
    c.is_active = form.get("is_active") == "on"
    return errors


def _parent_options(db: Session, exclude: int | None = None):
    return db.scalars(select(Category).where(Category.parent_id.is_(None), Category.id != (exclude or 0))
                      .order_by(Category.sort_order, Category.name)).all()


@router.get("/categories/new")
def category_new(request: Request, parent: int | None = None, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    c = Category(is_active=True, sort_order=0, parent_id=parent)
    return render(request, "category_form.html", nav="categories", admin=admin, c=c, errors={}, is_new=True,
                  parents=_parent_options(db), icons=CATEGORY_ICONS)


@router.post("/categories/new")
async def category_create(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    c = Category()
    errors = _category_from_form(db, c, form)
    if errors:
        return render(request, "category_form.html", nav="categories", admin=admin, c=c, errors=errors, is_new=True,
                      parents=_parent_options(db), icons=CATEGORY_ICONS, status_code=400)
    c.slug = unique_slug(db, Category, c.name)
    db.add(c)
    db.commit()
    flash(request, f"Category “{c.name}” added.")
    return go("/admin/categories")


@router.get("/categories/{cid}")
def category_edit(request: Request, cid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    c = db.get(Category, cid)
    if not c:
        raise HTTPException(404, "Category not found")
    return render(request, "category_form.html", nav="categories", admin=admin, c=c, errors={}, is_new=False,
                  parents=_parent_options(db, cid), icons=CATEGORY_ICONS)


@router.post("/categories/{cid}")
async def category_update(request: Request, cid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    c = db.get(Category, cid)
    if not c:
        raise HTTPException(404, "Category not found")
    errors = _category_from_form(db, c, form)
    if errors:
        return render(request, "category_form.html", nav="categories", admin=admin, c=c, errors=errors, is_new=False,
                      parents=_parent_options(db, cid), icons=CATEGORY_ICONS, status_code=400)
    db.commit()
    flash(request, f"Category “{c.name}” updated.")
    return go("/admin/categories")


@router.post("/categories/{cid}/delete")
async def category_delete(request: Request, cid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    c = db.get(Category, cid)
    if c:
        n = db.scalar(select(func.count(Product.id)).where(Product.category_id == cid)) or 0
        if n:
            flash(request, f"“{c.name}” has {n} product(s). Move or delete them first.", "error")
            return go("/admin/categories")
        name = c.name
        db.delete(c)
        db.commit()
        flash(request, f"Category “{name}” deleted.")
    return go("/admin/categories")


# ===========================================================================
# Banners
# ===========================================================================

@router.get("/banners")
def banners_list(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    banners = db.scalars(select(Banner).order_by(Banner.sort_order, Banner.id)).all()
    return render(request, "banners.html", nav="banners", admin=admin, banners=banners, now=datetime.now(timezone.utc))


def _banner_from_form(db: Session, b: Banner, form) -> dict[str, str]:
    errors = {}
    b.title = str(form.get("title", "")).strip()
    if len(b.title) < 2:
        errors["title"] = "Please enter a title"
    b.subtitle = str(form.get("subtitle", "")).strip() or None
    b.image_url = str(form.get("image_url", "")).strip() or None
    link = str(form.get("link", "none"))
    b.category_id = to_int(form.get("category_id")) if link == "category" else None
    b.product_id = to_int(form.get("product_id")) if link == "product" else None
    b.promo_code = (str(form.get("promo_code", "")).strip().upper() or None) if link == "promo" else None
    if link == "category" and not b.category_id:
        errors["category_id"] = "Choose a category"
    if link == "product" and not b.product_id:
        errors["product_id"] = "Choose a product"
    if link == "promo" and not b.promo_code:
        errors["promo_code"] = "Enter a promo code"
    b.sort_order = to_int(form.get("sort_order"), 0) or 0
    b.starts_at = parse_dt_input(form.get("starts_at"))
    b.ends_at = parse_dt_input(form.get("ends_at"))
    if b.starts_at and b.ends_at and b.ends_at <= b.starts_at:
        errors["ends_at"] = "End must be after start"
    b.is_active = form.get("is_active") == "on"
    return errors


def _banner_ctx(db: Session):
    return {
        "categories": _category_options(db),
        "products": db.execute(select(Product.id, Product.name).order_by(Product.name)).all(),
        "promos": db.scalars(select(PromoCode.code).where(PromoCode.is_active.is_(True))).all(),
    }


@router.get("/banners/new")
def banner_new(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    b = Banner(is_active=True, sort_order=0)
    return render(request, "banner_form.html", nav="banners", admin=admin, b=b, errors={}, is_new=True, **_banner_ctx(db))


@router.post("/banners/new")
async def banner_create(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    b = Banner()
    errors = _banner_from_form(db, b, form)
    if errors:
        return render(request, "banner_form.html", nav="banners", admin=admin, b=b, errors=errors, is_new=True,
                      status_code=400, **_banner_ctx(db))
    db.add(b)
    db.commit()
    flash(request, f"Banner “{b.title}” added.")
    return go("/admin/banners")


@router.get("/banners/{bid}")
def banner_edit(request: Request, bid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    b = db.get(Banner, bid)
    if not b:
        raise HTTPException(404, "Banner not found")
    return render(request, "banner_form.html", nav="banners", admin=admin, b=b, errors={}, is_new=False, **_banner_ctx(db))


@router.post("/banners/{bid}")
async def banner_update(request: Request, bid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    b = db.get(Banner, bid)
    if not b:
        raise HTTPException(404, "Banner not found")
    errors = _banner_from_form(db, b, form)
    if errors:
        return render(request, "banner_form.html", nav="banners", admin=admin, b=b, errors=errors, is_new=False,
                      status_code=400, **_banner_ctx(db))
    db.commit()
    flash(request, f"Banner “{b.title}” updated.")
    return go("/admin/banners")


@router.post("/banners/{bid}/delete")
async def banner_delete(request: Request, bid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    b = db.get(Banner, bid)
    if b:
        db.delete(b)
        db.commit()
        flash(request, "Banner deleted.")
    return go("/admin/banners")


@router.post("/banners/{bid}/toggle")
async def banner_toggle(request: Request, bid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    b = db.get(Banner, bid)
    if not b:
        raise HTTPException(404)
    b.is_active = not b.is_active
    db.commit()
    return JSONResponse({"ok": True, "value": b.is_active})


# ===========================================================================
# Promo codes
# ===========================================================================

@router.get("/promos")
def promos_list(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    promos = db.scalars(select(PromoCode).order_by(PromoCode.is_active.desc(), PromoCode.id.desc())).all()
    return render(request, "promos.html", nav="promos", admin=admin, promos=promos, now=datetime.now(timezone.utc))


def _promo_from_form(db: Session, p: PromoCode, form) -> dict[str, str]:
    errors = {}
    p.code = str(form.get("code", "")).strip().upper().replace(" ", "")
    if len(p.code) < 3:
        errors["code"] = "Code must be at least 3 characters"
    else:
        other = db.scalar(select(PromoCode.id).where(func.upper(PromoCode.code) == p.code))
        if other and other != p.id:
            errors["code"] = "This code already exists"
    p.description = str(form.get("description", "")).strip() or None
    p.discount_type = DiscountType.fixed if form.get("discount_type") == "fixed" else DiscountType.percent
    val = to_decimal(form.get("value"))
    if val is None or val <= 0:
        errors["value"] = "Enter a discount value"
    elif p.discount_type == DiscountType.percent and val > 100:
        errors["value"] = "Percent cannot be more than 100"
    else:
        p.value = val
    p.min_order_amount = to_decimal(form.get("min_order_amount"), Decimal(0)) or Decimal(0)
    p.max_discount = to_decimal(form.get("max_discount")) if p.discount_type == DiscountType.percent else None
    p.usage_limit = to_int(form.get("usage_limit"))
    p.per_user_limit = to_int(form.get("per_user_limit"))
    p.valid_from = parse_dt_input(form.get("valid_from"))
    p.valid_to = parse_dt_input(form.get("valid_to"))
    if p.valid_from and p.valid_to and p.valid_to <= p.valid_from:
        errors["valid_to"] = "End must be after start"
    p.is_active = form.get("is_active") == "on"
    return errors


@router.get("/promos/new")
def promo_new(request: Request, admin: User = Depends(require_admin)):
    code = "".join(secrets.choice(string.ascii_uppercase + string.digits) for _ in range(8))
    p = PromoCode(code=code, is_active=True, discount_type=DiscountType.percent, min_order_amount=0, per_user_limit=1)
    return render(request, "promo_form.html", nav="promos", admin=admin, p=p, errors={}, is_new=True)


@router.post("/promos/new")
async def promo_create(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    p = PromoCode(used_count=0)
    errors = _promo_from_form(db, p, form)
    if errors:
        return render(request, "promo_form.html", nav="promos", admin=admin, p=p, errors=errors, is_new=True, status_code=400)
    db.add(p)
    db.commit()
    flash(request, f"Promo code {p.code} created.")
    return go("/admin/promos")


@router.get("/promos/{pid}")
def promo_edit(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    p = db.get(PromoCode, pid)
    if not p:
        raise HTTPException(404, "Promo code not found")
    return render(request, "promo_form.html", nav="promos", admin=admin, p=p, errors={}, is_new=False)


@router.post("/promos/{pid}")
async def promo_update(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    p = db.get(PromoCode, pid)
    if not p:
        raise HTTPException(404, "Promo code not found")
    errors = _promo_from_form(db, p, form)
    if errors:
        return render(request, "promo_form.html", nav="promos", admin=admin, p=p, errors=errors, is_new=False, status_code=400)
    db.commit()
    flash(request, f"Promo code {p.code} updated.")
    return go("/admin/promos")


@router.post("/promos/{pid}/delete")
async def promo_delete(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    p = db.get(PromoCode, pid)
    if p:
        db.delete(p)
        db.commit()
        flash(request, "Promo code deleted.")
    return go("/admin/promos")


@router.post("/promos/{pid}/toggle")
async def promo_toggle(request: Request, pid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    p = db.get(PromoCode, pid)
    if not p:
        raise HTTPException(404)
    p.is_active = not p.is_active
    db.commit()
    return JSONResponse({"ok": True, "value": p.is_active})


# ===========================================================================
# Customers
# ===========================================================================

@router.get("/customers")
def customers_list(request: Request, q: str = "", page: int = 1, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    stats = (
        select(Order.user_id, func.count(Order.id).label("n"),
               func.coalesce(func.sum(Order.total), 0).label("spent"), func.max(Order.created_at).label("last"))
        .where(Order.status != OrderStatus.cancelled)
        .group_by(Order.user_id)
        .subquery()
    )
    stmt = select(User).where(User.is_admin.is_(False)).order_by(User.created_at.desc())
    if q.strip():
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(User.name.ilike(like), User.phone.ilike(like), User.email.ilike(like)))
    users, pg = paginate(db, stmt, page)
    ids = [u.id for u in users]
    st = {r.user_id: r for r in db.execute(select(stats).where(stats.c.user_id.in_(ids))).all()} if ids else {}
    return render(request, "customers.html", nav="customers", admin=admin, users=users, stats=st, pg=pg, q=q)


@router.get("/customers/{uid}")
def customer_detail(request: Request, uid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    u = db.get(User, uid)
    if not u or u.is_admin:
        raise HTTPException(404, "Customer not found")
    orders = db.scalars(select(Order).options(selectinload(Order.items)).where(Order.user_id == uid)
                        .order_by(Order.created_at.desc())).all()
    valid = [o for o in orders if o.status != OrderStatus.cancelled]
    spent = sum((o.total for o in valid), Decimal(0))
    return render(request, "customer_detail.html", nav="customers", admin=admin, u=u, orders=orders, spent=spent,
                  avg=(spent / len(valid)) if valid else 0)


@router.post("/customers/{uid}/toggle")
async def customer_toggle(request: Request, uid: int, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    await form_with_csrf(request)
    u = db.get(User, uid)
    if not u or u.is_admin:
        raise HTTPException(404)
    u.is_active = not u.is_active
    db.commit()
    flash(request, f"{u.name} is now {'active' if u.is_active else 'blocked'}.")
    return go(f"/admin/customers/{uid}")


# ===========================================================================
# Settings
# ===========================================================================

@router.get("/settings")
def settings_page(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    return render(request, "settings.html", nav="settings", admin=admin, s=get_store_settings(db), errors={},
                  pf=payfast.config())


@router.post("/settings/payfast")
async def settings_payfast(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    s = get_store_settings(db)
    cur = payfast.config()  # abhi jo chal raha hai (.env ya pehle se saved)
    s.payfast_mode = "test" if form.get("payfast_mode") == "test" else "live"
    s.payfast_merchant_id = str(form.get("payfast_merchant_id", "")).strip() or None
    new_key = str(form.get("payfast_secured_key", "")).strip()
    if form.get("clear_key") == "1":
        s.payfast_secured_key = None
    elif new_key:
        s.payfast_secured_key = new_key
    elif not s.payfast_secured_key and cur.secured_key:
        s.payfast_secured_key = cur.secured_key  # .env wali key ko DB mein le aao
    s.payfast_merchant_name = str(form.get("payfast_merchant_name", "")).strip() or None
    base = str(form.get("public_base_url", "")).strip().rstrip("/")
    if base and not base.startswith(("http://", "https://")):
        flash(request, "Server address must start with http:// or https://", "error")
        return go("/admin/settings#payments")
    s.public_base_url = base or None
    s.payment_demo_mode = form.get("payment_demo_mode") == "on"
    db.commit()
    ok, msg = payfast.test_connection(payfast.config()) if s.payfast_merchant_id else (False, "")
    if ok:
        flash(request, "Payment settings saved. " + msg + " ✅")
    elif s.payfast_merchant_id:
        flash(request, "Saved, but the connection test failed: " + msg, "error")
    else:
        flash(request, "Payment settings saved. PayFast is not set up yet.")
    return go("/admin/settings#payments")


@router.post("/settings/payfast/test")
async def settings_payfast_test(request: Request, admin: User = Depends(require_admin)):
    await form_with_csrf(request)
    ok, msg = payfast.test_connection(payfast.config())
    return JSONResponse({"ok": ok, "message": msg})


@router.post("/settings")
async def settings_save(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    s = get_store_settings(db)
    s.delivery_fee = to_decimal(form.get("delivery_fee"), Decimal(0)) or Decimal(0)
    s.free_delivery_above = to_decimal(form.get("free_delivery_above"))
    s.cod_enabled = form.get("cod_enabled") == "on"
    s.payfast_enabled = form.get("payfast_enabled") == "on"
    s.card_enabled = form.get("card_enabled") == "on"
    if not (s.cod_enabled or s.payfast_enabled or s.card_enabled):
        db.rollback()
        flash(request, "Keep at least one payment method turned on.", "error")
        return go("/admin/settings")
    s.support_phone = str(form.get("support_phone", "")).strip() or None
    s.support_whatsapp = str(form.get("support_whatsapp", "")).strip() or None
    s.announcement = str(form.get("announcement", "")).strip()[:200] or None
    db.commit()
    flash(request, "Store settings saved. The app will show them right away.")
    return go("/admin/settings")


@router.post("/settings/profile")
async def settings_profile(request: Request, admin: User = Depends(require_admin), db: Session = Depends(get_db)):
    form = await form_with_csrf(request)
    me = db.get(User, admin.id)
    name = str(form.get("name", "")).strip()
    current = str(form.get("current_password", ""))
    new = str(form.get("new_password", ""))
    confirm = str(form.get("confirm_password", ""))
    if len(name) >= 2:
        me.name = name
    if new or current:
        if not verify_password(current, me.password_hash):
            db.rollback()
            flash(request, "Current password is incorrect.", "error")
            return go("/admin/settings#account")
        if len(new) < 8:
            db.rollback()
            flash(request, "New password must be at least 8 characters.", "error")
            return go("/admin/settings#account")
        if new != confirm:
            db.rollback()
            flash(request, "New passwords do not match.", "error")
            return go("/admin/settings#account")
        me.password_hash = hash_password(new)
        flash(request, "Password changed successfully. 🔒")
    else:
        flash(request, "Profile updated.")
    db.commit()
    return go("/admin/settings#account")
