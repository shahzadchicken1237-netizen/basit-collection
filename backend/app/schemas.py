from datetime import datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from .models import OrderStatus, PaymentMethod, PaymentStatus


class ORM(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ---------- Auth ----------
class RegisterIn(BaseModel):
    name: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=10, max_length=20)
    email: EmailStr | None = None
    password: str = Field(min_length=6, max_length=72)

    @field_validator("phone")
    @classmethod
    def clean_phone(cls, v: str) -> str:
        digits = "".join(c for c in v if c.isdigit() or c == "+")
        if len(digits.lstrip("+")) < 10:
            raise ValueError("Invalid phone number")
        return digits


class LoginIn(BaseModel):
    login: str = Field(description="Phone number ya email")
    password: str


class UserOut(ORM):
    id: int
    name: str
    phone: str | None
    email: str | None
    is_admin: bool


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class ProfileUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    email: EmailStr | None = None


# ---------- Catalog ----------
class CategoryOut(ORM):
    id: int
    name: str
    slug: str
    parent_id: int | None
    image_url: str | None
    icon: str | None
    sort_order: int


class CategoryTree(CategoryOut):
    children: list[CategoryOut] = []


class ProductOut(ORM):
    id: int
    category_id: int
    name: str
    slug: str
    description: str | None
    brand: str | None
    price: float
    sale_price: float | None
    final_price: float
    on_sale: bool
    sale_ends_at: datetime | None
    stock: int
    sizes: list[str]
    colors: list[str]
    images: list[str]
    is_featured: bool

    @field_validator("sizes", "colors", "images", mode="before")
    @classmethod
    def none_to_list(cls, v):
        return v or []


class ProductPage(BaseModel):
    items: list[ProductOut]
    total: int
    page: int
    page_size: int


class BannerOut(ORM):
    id: int
    title: str
    subtitle: str | None
    image_url: str | None
    category_id: int | None
    product_id: int | None
    promo_code: str | None


class StoreInfoOut(BaseModel):
    delivery_fee: float
    free_delivery_above: float | None
    payment_methods: list[str]
    support_phone: str | None
    support_whatsapp: str | None
    announcement: str | None


class HomeOut(BaseModel):
    banners: list[BannerOut]
    categories: list[CategoryTree]
    sale: list[ProductOut]
    featured: list[ProductOut]
    new_arrivals: list[ProductOut]
    store: StoreInfoOut


# ---------- Cart / Promo / Orders ----------
class CartItemIn(BaseModel):
    product_id: int
    quantity: int = Field(ge=1, le=50)
    size: str | None = None
    color: str | None = None


class QuoteIn(BaseModel):
    items: list[CartItemIn] = Field(min_length=1)
    promo_code: str | None = None


class QuoteLine(BaseModel):
    product_id: int
    name: str
    unit_price: float
    quantity: int
    line_total: float


class QuoteOut(BaseModel):
    lines: list[QuoteLine]
    subtotal: float
    discount: float
    delivery_fee: float
    total: float
    promo_code: str | None
    promo_message: str | None


class OrderCreate(QuoteIn):
    payment_method: PaymentMethod
    customer_name: str = Field(min_length=2, max_length=120)
    customer_phone: str = Field(min_length=10, max_length=20)
    customer_email: EmailStr | None = None
    address: str = Field(min_length=5, max_length=500)
    city: str = Field(min_length=2, max_length=80)
    notes: str | None = Field(default=None, max_length=500)


class OrderItemOut(ORM):
    product_id: int | None
    product_name: str
    image: str | None
    unit_price: float
    quantity: int
    size: str | None
    color: str | None


class OrderOut(ORM):
    id: int
    order_number: str
    status: OrderStatus
    payment_method: PaymentMethod
    payment_status: PaymentStatus
    subtotal: float
    discount: float
    delivery_fee: float
    total: float
    promo_code: str | None
    customer_name: str
    customer_phone: str
    address: str
    city: str
    notes: str | None
    created_at: datetime
    items: list[OrderItemOut]


class OrderCreatedOut(BaseModel):
    order: OrderOut
    payment_url: str | None = Field(
        default=None, description="Online payment ke liye ye page app ke WebView mein kholein"
    )


class OrderStatusUpdate(BaseModel):
    status: OrderStatus | None = None
    payment_status: PaymentStatus | None = None
