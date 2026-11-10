"""Run once:  python -m app.seed
Creates tables, the admin user, store settings and sample categories/products."""

from datetime import timedelta
from decimal import Decimal

from sqlalchemy import select

from .config import settings
from .database import Base, SessionLocal, engine
from .migrate import ensure_columns
from .models import Banner, Category, DiscountType, Product, PromoCode, StoreSettings, User, utcnow
from .security import hash_password

CATALOG = {
    ("Clothing", "clothing", "clothing"): {
        ("Men", "men-clothing"): [
            ("Classic White Shalwar Kameez", 3499, 2799, ["S", "M", "L", "XL"], ["White"], True),
            ("Cotton Kurta - Navy", 2499, None, ["M", "L", "XL"], ["Navy", "Black"], False),
        ],
        ("Women", "women-clothing"): [
            ("Lawn 3-Piece Suit", 5999, 4499, ["S", "M", "L"], ["Pink", "Mint"], True),
            ("Embroidered Kurti", 2999, None, ["S", "M", "L"], ["Maroon"], False),
        ],
        ("Kids", "kids-clothing"): [
            ("Kids Eid Kurta Set", 1999, 1599, ["2-3Y", "4-5Y", "6-7Y"], ["Sky Blue"], False),
        ],
    },
    ("Shoes", "shoes", "shoes"): {
        ("Men Shoes", "men-shoes"): [
            ("Leather Peshawari Chappal", 3999, None, ["40", "41", "42", "43", "44"], ["Brown", "Black"], True),
            ("Running Sneakers", 4999, 3999, ["40", "41", "42", "43"], ["Grey"], False),
        ],
        ("Women Shoes", "women-shoes"): [
            ("Embellished Khussa", 2499, 1999, ["36", "37", "38", "39"], ["Gold"], True),
        ],
    },
    ("General Store", "general-store", "store"): {
        ("Grocery", "grocery"): [
            ("Basmati Rice 5kg", 1850, None, [], [], False),
            ("Cooking Oil 3L", 1650, 1550, [], [], False),
        ],
        ("Household", "household"): [
            ("Detergent Powder 2kg", 899, None, [], [], False),
        ],
    },
}


def slugify(s: str) -> str:
    return "".join(c if c.isalnum() else "-" for c in s.lower()).strip("-").replace("--", "-")


def run() -> None:
    Base.metadata.create_all(engine)
    ensure_columns(engine)
    with SessionLocal() as db:
        if not db.scalar(select(User).where(User.email == settings.ADMIN_EMAIL.lower())):
            db.add(User(name="Admin", email=settings.ADMIN_EMAIL.lower(), phone=None,
                        password_hash=hash_password(settings.ADMIN_PASSWORD), is_admin=True))
            print(f"Admin bana diya: {settings.ADMIN_EMAIL} / {settings.ADMIN_PASSWORD}")

        if not db.scalar(select(StoreSettings)):
            db.add(StoreSettings(delivery_fee=Decimal(200), free_delivery_above=Decimal(3000),
                                 support_phone="+92 300 0000000", support_whatsapp="+923000000000",
                                 announcement="Rs 3,000 se upar free delivery!"))

        if db.scalar(select(Category)) is None:
            for top_i, ((top, top_slug, icon), subs) in enumerate(CATALOG.items()):
                parent = Category(name=top, slug=top_slug, icon=icon, sort_order=top_i)
                db.add(parent)
                for sub_i, ((sub, sub_slug), items) in enumerate(subs.items()):
                    child = Category(name=sub, slug=sub_slug, icon=icon, parent=parent, sort_order=sub_i)
                    db.add(child)
                    for name, price, sale, sizes, colors, featured in items:
                        db.add(Product(
                            category=child, name=name, slug=slugify(name), price=Decimal(price),
                            sale_price=Decimal(sale) if sale else None, stock=25, sizes=sizes, colors=colors,
                            images=[], is_featured=featured, brand="Basit Collection",
                            description=f"{name} - premium quality at a fair price. A special offer from Basit Collection.",
                        ))
            db.add_all([
                Banner(title="Eid Sale - 30% Off", subtitle="Special discount on clothing and shoes", promo_code="EID30", sort_order=0),
                Banner(title="Free Delivery", subtitle="On every order above Rs 3,000", sort_order=1),
            ])
            db.add_all([
                PromoCode(code="EID30", description="Eid special 30% off", discount_type=DiscountType.percent,
                          value=Decimal(30), min_order_amount=Decimal(2000), max_discount=Decimal(1500),
                          valid_to=utcnow() + timedelta(days=60)),
                PromoCode(code="WELCOME200", description="Rs 200 off your first order", discount_type=DiscountType.fixed,
                          value=Decimal(200), min_order_amount=Decimal(1000)),
            ])
            print("Sample categories, products, banners aur promo codes add ho gaye")
        db.commit()
    print("Seed mukammal!")


if __name__ == "__main__":
    run()
