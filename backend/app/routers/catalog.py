from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session

from ..database import get_db
from ..deps import get_store_settings
from ..models import Banner, Category, Product, utcnow
from ..schemas import (
    BannerOut,
    CategoryOut,
    CategoryTree,
    HomeOut,
    ProductOut,
    ProductPage,
    StoreInfoOut,
)

router = APIRouter(tags=["Catalog"])


def _category_tree(db: Session) -> list[CategoryTree]:
    cats = db.scalars(
        select(Category).where(Category.is_active.is_(True)).order_by(Category.sort_order, Category.name)
    ).all()
    tops = [c for c in cats if c.parent_id is None]
    return [
        CategoryTree(
            **CategoryOut.model_validate(t).model_dump(),
            children=[CategoryOut.model_validate(c) for c in cats if c.parent_id == t.id],
        )
        for t in tops
    ]


def _descendant_ids(db: Session, category_id: int) -> list[int]:
    ids, frontier = [category_id], [category_id]
    while frontier:
        frontier = list(db.scalars(select(Category.id).where(Category.parent_id.in_(frontier))))
        ids.extend(frontier)
    return ids


def store_info(db: Session) -> StoreInfoOut:
    st = get_store_settings(db)
    methods = [m for m, on in (("cod", st.cod_enabled), ("payfast", st.payfast_enabled), ("card", st.card_enabled)) if on]
    return StoreInfoOut(
        delivery_fee=float(st.delivery_fee or 0),
        free_delivery_above=float(st.free_delivery_above) if st.free_delivery_above is not None else None,
        payment_methods=methods,
        support_phone=st.support_phone,
        support_whatsapp=st.support_whatsapp,
        announcement=st.announcement,
    )


@router.get("/home", response_model=HomeOut)
def home(db: Session = Depends(get_db)):
    now = utcnow()
    banners = db.scalars(
        select(Banner)
        .where(
            Banner.is_active.is_(True),
            or_(Banner.starts_at.is_(None), Banner.starts_at <= now),
            or_(Banner.ends_at.is_(None), Banner.ends_at >= now),
        )
        .order_by(Banner.sort_order, Banner.id)
    ).all()
    active = select(Product).where(Product.is_active.is_(True))
    sale = [
        p
        for p in db.scalars(
            active.where(Product.sale_price.is_not(None), Product.sale_price < Product.price)
            .order_by(Product.created_at.desc())
            .limit(30)
        )
        if p.on_sale
    ][:12]
    featured = db.scalars(active.where(Product.is_featured.is_(True)).order_by(Product.created_at.desc()).limit(12)).all()
    new_arrivals = db.scalars(active.order_by(Product.created_at.desc()).limit(12)).all()
    return HomeOut(
        banners=[BannerOut.model_validate(b) for b in banners],
        categories=_category_tree(db),
        sale=[ProductOut.model_validate(p) for p in sale],
        featured=[ProductOut.model_validate(p) for p in featured],
        new_arrivals=[ProductOut.model_validate(p) for p in new_arrivals],
        store=store_info(db),
    )


@router.get("/store", response_model=StoreInfoOut)
def store(db: Session = Depends(get_db)):
    return store_info(db)


@router.get("/categories", response_model=list[CategoryTree])
def categories(db: Session = Depends(get_db)):
    return _category_tree(db)


@router.get("/products", response_model=ProductPage)
def products(
    db: Session = Depends(get_db),
    category_id: int | None = None,
    q: str | None = Query(default=None, max_length=100),
    on_sale: bool = False,
    featured: bool = False,
    min_price: float | None = None,
    max_price: float | None = None,
    sort: Literal["new", "price_asc", "price_desc", "name"] = "new",
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=20, ge=1, le=60),
):
    stmt = select(Product).where(Product.is_active.is_(True))
    if category_id:
        stmt = stmt.where(Product.category_id.in_(_descendant_ids(db, category_id)))
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(Product.name.ilike(like), Product.brand.ilike(like), Product.description.ilike(like)))
    if on_sale:
        now = utcnow()
        stmt = stmt.where(
            Product.sale_price.is_not(None),
            Product.sale_price < Product.price,
            or_(Product.sale_ends_at.is_(None), Product.sale_ends_at >= now),
        )
    if featured:
        stmt = stmt.where(Product.is_featured.is_(True))
    effective = func.coalesce(Product.sale_price, Product.price)
    if min_price is not None:
        stmt = stmt.where(effective >= min_price)
    if max_price is not None:
        stmt = stmt.where(effective <= max_price)

    order = {
        "new": Product.created_at.desc(),
        "price_asc": effective.asc(),
        "price_desc": effective.desc(),
        "name": Product.name.asc(),
    }[sort]
    total = db.scalar(select(func.count()).select_from(stmt.subquery()))
    items = db.scalars(stmt.order_by(order, Product.id.desc()).offset((page - 1) * page_size).limit(page_size)).all()
    return ProductPage(
        items=[ProductOut.model_validate(p) for p in items], total=total, page=page, page_size=page_size
    )


@router.get("/products/{product_id}", response_model=ProductOut)
def product_detail(product_id: int, db: Session = Depends(get_db)):
    p = db.get(Product, product_id)
    if p is None or not p.is_active:
        raise HTTPException(404, "Product not found")
    return p


@router.get("/products/{product_id}/related", response_model=list[ProductOut])
def related(product_id: int, db: Session = Depends(get_db)):
    p = db.get(Product, product_id)
    if p is None:
        raise HTTPException(404, "Product not found")
    return db.scalars(
        select(Product)
        .where(Product.category_id == p.category_id, Product.id != p.id, Product.is_active.is_(True))
        .order_by(Product.created_at.desc())
        .limit(10)
    ).all()
