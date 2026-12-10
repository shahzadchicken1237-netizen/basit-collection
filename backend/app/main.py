from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles

from .admin import setup_admin
from .config import settings
from .database import Base, engine
from .migrate import ensure_columns
from .routers import admin_api, auth, catalog, orders, payments

UPLOADS = Path(__file__).resolve().parent.parent / "uploads"


@asynccontextmanager
async def lifespan(app: FastAPI):
    Base.metadata.create_all(engine)
    ensure_columns(engine)
    yield


app = FastAPI(title="Basit Collection API", version="1.0.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

UPLOADS.mkdir(exist_ok=True)
app.mount("/uploads", StaticFiles(directory=UPLOADS), name="uploads")

for r in (auth.router, catalog.router, orders.router, payments.router, admin_api.router):
    app.include_router(r)

setup_admin(app)


@app.get("/", include_in_schema=False)
def root():
    return RedirectResponse("/docs")


@app.get("/health", tags=["System"])
def health():
    return {"status": "ok", "app": settings.APP_NAME}


LEGAL = """<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} - {store}</title><style>body{{font-family:sans-serif;max-width:760px;margin:auto;padding:24px;
line-height:1.6;color:#1F2933}}h1{{color:{color}}}</style></head><body>{body}</body></html>"""

# Ek backend, do apps. Page ke link mein ?app=basitmart ho to Basit Mart ka naam/rang,
# warna Basit Collection (purane links bilkul waise hi chalte hain).
APP_BRANDS = {
    "basit": ("Basit Collection", "#1F3A5F"),
    "basitmart": ("Basit Mart", "#1A1A1A"),
}


def _brand(app_id: str | None) -> tuple[str, str, str]:
    """(store ka naam, heading ka rang, links mein lagane wala ?app=...)"""
    key = (app_id or "").strip().lower()
    if key in APP_BRANDS and key != "basit":
        name, color = APP_BRANDS[key]
        return name, color, f"?app={key}"
    name, color = APP_BRANDS["basit"]
    return name, color, ""


@app.get("/privacy-policy", response_class=HTMLResponse, tags=["System"])
def privacy_policy(app_id: str | None = Query(None, alias="app")):
    """Google Play listing ke liye Privacy Policy URL (?app=basitmart = Basit Mart)."""
    store, color, q = _brand(app_id)
    body = f"""<h1>Privacy Policy</h1>
<p>{store} ("we") respects your privacy. This policy explains what data we collect and why.</p>
<h3>What data we collect</h3><ul>
<li>Name, phone number and email (to create your account)</li>
<li>Delivery address and city (to deliver your orders)</li>
<li>Order history</li></ul>
<h3>Payments</h3><p>Card and online payments are processed on PayFast's secure page. We do not save or store your card details.</p>
<h3>How we use your data</h3><p>Your data is used only to process orders, for delivery and for customer support. We never sell your data.
Information needed for delivery is shared with our courier company.</p>
<h3>Data security</h3><p>Passwords are stored in encrypted (hashed) form and data is sent over a secure connection (HTTPS).</p>
<h3>Deleting your account</h3><p>You can delete your account in the app from Profile &gt; "Delete Account",
or follow the instructions on <a href="/delete-account{q}">this page</a>.</p>
<h3>Contact</h3><p>For any questions, please contact us on the support number provided in the app.</p>"""
    return HTMLResponse(LEGAL.format(title="Privacy Policy", store=store, color=color, body=body))


@app.get("/delete-account", response_class=HTMLResponse, tags=["System"])
def delete_account_info(app_id: str | None = Query(None, alias="app")):
    """Google Play 'Data deletion' URL (?app=basitmart = Basit Mart)."""
    store, color, _ = _brand(app_id)
    body = f"""<h1>Delete Your Account and Data</h1>
<ol><li>Open the {store} app and log in</li>
<li>Go to the Profile tab</li><li>Tap "Delete Account" and confirm</li></ol>
<p>When your account is deleted, your name, phone number and email are removed. Order records may be kept for a limited
time for legal and accounting purposes. To request deletion without the app, please contact support.</p>"""
    return HTMLResponse(LEGAL.format(title="Delete Account", store=store, color=color, body=body))
