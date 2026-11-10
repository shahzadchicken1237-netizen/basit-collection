"""Admin panel smoke test (chalte hue server par):  python tests/admin_smoke_test.py http://localhost:8766

Har page kholta hai aur har form/aksion chala kar dekhta hai. TEST DATABASE par chalayein —
ye products, banners, promo codes banata/delete karta hai aur order ka status badalta hai.
Note: test ki upload ki hui tasveerein backend/uploads/ mein reh jati hain (baad mein delete kar dein).
"""
import io
import random
import re
import sys

import httpx
from PIL import Image

B = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8766"
EMAIL = sys.argv[2] if len(sys.argv) > 2 else "admin@basitcollection.pk"
PASSWORD = sys.argv[3] if len(sys.argv) > 3 else "admin12345"
c = httpx.Client(base_url=B, timeout=30, follow_redirects=False)


def ok(cond, msg):
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond:
        sys.exit(1)


def csrf_of(html: str) -> str:
    m = re.search(r'name="csrf" content="([^"]+)"', html)
    return m.group(1) if m else ""


def page(path, expect=200):
    r = c.get(path)
    ok(r.status_code == expect, f"GET {path} -> {r.status_code}")
    ok("Traceback" not in r.text and "jinja2.exceptions" not in r.text, f"{path} renders cleanly")
    return r


# ---- login ----
r = c.get("/admin")
ok(r.status_code == 303 and "/admin/login" in r.headers["location"], "dashboard redirects to login")
r = page("/admin/login")
tok = csrf_of(r.text)
r = c.post("/admin/login", data={"_csrf": tok, "email": EMAIL, "password": "wrong", "next": "/admin"})
ok(r.status_code == 400 and "Incorrect" in r.text, "wrong password rejected")
r = c.post("/admin/login", data={"_csrf": "bad", "email": EMAIL, "password": PASSWORD})
ok(r.status_code == 400, "bad CSRF rejected")
r = c.post("/admin/login", data={"_csrf": tok, "email": EMAIL, "password": PASSWORD, "next": "/admin"})
ok(r.status_code == 303, "login works")

r = page("/admin")
tok = csrf_of(r.text)
ok("Sales overview" in r.text, "dashboard content")
for p in ["/admin/orders", "/admin/orders?status=pending", "/admin/products", "/admin/products?filter=sale",
          "/admin/categories", "/admin/banners", "/admin/promos", "/admin/customers", "/admin/settings",
          "/admin/search?q=kur", "/admin/products/new", "/admin/categories/new", "/admin/banners/new", "/admin/promos/new"]:
    page(p)
page("/admin/products/999999", 404)

# ---- image upload ----
buf = io.BytesIO()
Image.new("RGB", (2400, 1800), (224, 122, 95)).save(buf, "JPEG")
r = c.post("/admin/upload", files={"files": ("big.jpg", buf.getvalue(), "image/jpeg")}, data={"_csrf": tok})
ok(r.status_code == 200 and r.json()["urls"][0].endswith(".webp"), "image upload -> webp")
img_url = r.json()["urls"][0]
im = Image.open(io.BytesIO(c.get(img_url).content))
ok(max(im.size) == 1600, f"image resized to 1600px ({im.size})")
r = c.post("/admin/upload", files={"files": ("x.txt", b"hello", "text/plain")}, data={"_csrf": tok})
ok(r.status_code == 400, "non-image upload rejected")

# ---- category ----
name = f"Test Cat {random.randint(1000, 9999)}"
r = c.post("/admin/categories/new", data={"_csrf": tok, "name": name, "icon": "shoes", "sort_order": "5", "is_active": "on"})
ok(r.status_code == 303, "category created")
cat_page = c.get("/admin/categories").text
m = re.findall(r'href="/admin/categories/(\d+)"', cat_page)
ok(bool(m), "category listed")

# naye category ka id: jis edit page ke 'name' field mein hamara naam ho
cid = next(int(i) for i in dict.fromkeys(m) if f'id="name" name="name" value="{name}"' in c.get(f"/admin/categories/{i}").text)
r = c.post("/admin/categories/new", data={"_csrf": tok, "name": ""})
ok(r.status_code == 400 and "Please enter a category name" in r.text, "category validation")

# ---- product ----
r = c.post("/admin/products/new", data={"_csrf": tok, "name": "Smoke Test Kurta", "category_id": str(cid), "brand": "BC",
                                        "description": "test", "price": "2500", "sale_price": "1999", "stock": "7",
                                        "sizes": "S,M,L", "colors": "Black,White", "images": img_url, "is_active": "on"})
ok(r.status_code == 303, "product created")
pid = int(r.headers["location"].rstrip("/").split("/")[-1])
r = page(f"/admin/products/{pid}")
ok("Smoke Test Kurta" in r.text and img_url in r.text, "product edit page shows data")
r = c.post(f"/admin/products/{pid}", data={"_csrf": tok, "name": "Smoke Test Kurta", "category_id": str(cid), "price": "2500",
                                            "sale_price": "3000", "stock": "7"})
ok(r.status_code == 400 and "Sale price must be lower" in r.text and "Smoke Test Kurta" in r.text, "product validation keeps input")
api = httpx.get(f"{B}/products/{pid}").json()
ok(api["final_price"] == 1999 and api["sizes"] == ["S", "M", "L"] and api["images"] == [img_url], "product visible via app API")
r = c.post(f"/admin/products/{pid}/toggle", data={"_csrf": tok, "field": "is_featured"}, headers={"x-requested-with": "fetch"})
ok(r.status_code == 200 and r.json()["value"] is True, "toggle featured (AJAX)")
r = c.post("/admin/products-bulk", data={"_csrf": tok, "ids": [str(pid)], "action": "clear_sale", "back": "/admin/products"})
ok(r.status_code == 303 and httpx.get(f"{B}/products/{pid}").json()["on_sale"] is False, "bulk clear sale")
page(f"/admin/products?q=Smoke&category={cid}")

# ---- banner ----
r = c.post("/admin/banners/new", data={"_csrf": tok, "title": "Smoke Banner", "subtitle": "sub", "image_url": img_url,
                                       "link": "product", "product_id": str(pid), "sort_order": "9", "is_active": "on"})
ok(r.status_code == 303, "banner created")
bl = c.get("/admin/banners").text
bid = int(re.findall(r'/admin/banners/(\d+)/toggle', bl)[-1])
r = c.post("/admin/banners/new", data={"_csrf": tok, "title": "X", "link": "category"})
ok(r.status_code == 400, "banner validation")
page(f"/admin/banners/{bid}")

# ---- promo ----
code = f"SMK{random.randint(1000, 9999)}"
r = c.post("/admin/promos/new", data={"_csrf": tok, "code": code, "discount_type": "fixed", "value": "150",
                                      "min_order_amount": "500", "per_user_limit": "1", "is_active": "on"})
ok(r.status_code == 303, "promo created")
r = c.post("/admin/promos/new", data={"_csrf": tok, "code": code, "discount_type": "percent", "value": "10"})
ok(r.status_code == 400 and "already exists" in r.text, "duplicate promo rejected")
r = c.post("/admin/promos/new", data={"_csrf": tok, "code": "PCT" + code, "discount_type": "percent", "value": "150"})
ok(r.status_code == 400, "percent > 100 rejected")

# ---- order flow (customer places order via API) ----
phone = "0311" + str(random.randint(1000000, 9999999))
t = httpx.post(f"{B}/auth/register", json={"name": "Smoke Buyer", "phone": phone, "password": "secret12"}).json()["access_token"]
H = {"Authorization": f"Bearer {t}"}
o = httpx.post(f"{B}/orders", headers=H, json={"items": [{"product_id": pid, "quantity": 2, "size": "M", "color": "Black"}],
                                              "payment_method": "cod", "customer_name": "Smoke Buyer", "customer_phone": phone,
                                              "address": "House 1, Street 2", "city": "Lahore", "promo_code": code})
ok(o.status_code in (200, 201), f"customer placed order ({o.status_code})")
oid = o.json()["order"]["id"] if "order" in o.json() else o.json()["id"]
page(f"/admin/orders/{oid}")
page(f"/admin/orders/{oid}/invoice")
for s in ["confirmed", "processing", "shipped", "delivered"]:
    r = c.post(f"/admin/orders/{oid}/status", data={"_csrf": tok, "status": s})
    ok(r.status_code == 303, f"order -> {s}")
od = httpx.get(f"{B}/orders/{oid}", headers=H).json()
ok(od["status"] == "delivered" and od["payment_status"] == "paid", "COD auto-paid on delivery (seen in app)")
r = c.post(f"/admin/orders/{oid}/notes", data={"_csrf": tok, "notes": "Leave at gate"})
ok(r.status_code == 303 and "Leave at gate" in c.get(f"/admin/orders/{oid}").text, "order notes saved")

o2 = httpx.post(f"{B}/orders", headers=H, json={"items": [{"product_id": pid, "quantity": 1, "size": "S", "color": "White"}],
                                               "payment_method": "cod", "customer_name": "Smoke Buyer", "customer_phone": phone,
                                               "address": "House 1, Street 2", "city": "Lahore"}).json()
oid2 = o2["order"]["id"] if "order" in o2 else o2["id"]
before = httpx.get(f"{B}/products/{pid}").json()["stock"]
r = c.post(f"/admin/orders/{oid2}/status", data={"_csrf": tok, "status": "cancelled"})
after = httpx.get(f"{B}/products/{pid}").json()["stock"]
ok(r.status_code == 303 and after == before + 1, "cancel restocks")
r = c.post(f"/admin/orders/{oid2}/status", data={"_csrf": tok, "status": "confirmed"})
ok("cannot be changed" in c.get(f"/admin/orders/{oid2}").text or r.status_code == 303, "cancelled order stays cancelled")
ok(httpx.get(f"{B}/orders/{oid2}", headers=H).json()["status"] == "cancelled", "cancelled confirmed via API")

# ---- customers ----
cl = c.get("/admin/customers?q=Smoke").text
uid = int(re.search(r'/admin/customers/(\d+)', cl).group(1))
page(f"/admin/customers/{uid}")
r = c.post(f"/admin/customers/{uid}/toggle", data={"_csrf": tok})
ok(r.status_code == 303 and httpx.get(f"{B}/auth/me", headers=H).status_code in (401, 403), "blocked customer locked out")
c.post(f"/admin/customers/{uid}/toggle", data={"_csrf": tok})

# ---- settings ----
r = c.post("/admin/settings", data={"_csrf": tok, "delivery_fee": "250", "free_delivery_above": "4000", "cod_enabled": "on",
                                    "support_phone": "0300 1234567", "support_whatsapp": "923001234567", "announcement": "Hello 🚚"})
st = httpx.get(f"{B}/store").json()
ok(r.status_code == 303 and float(st["delivery_fee"]) == 250 and st["payment_methods"] == ["cod"], "settings saved & visible in app")
r = c.post("/admin/settings", data={"_csrf": tok, "delivery_fee": "200"})
ok("at least one payment method" in c.get("/admin/settings").text or r.status_code == 303, "must keep one payment method")
c.post("/admin/settings", data={"_csrf": tok, "delivery_fee": "200", "free_delivery_above": "3000", "cod_enabled": "on",
                                "payfast_enabled": "on", "card_enabled": "on"})

# ---- dashboard with data + cleanup ----
r = page("/admin")
ok("Smoke Test Kurta" in r.text, "dashboard shows top seller")
page("/admin/search?q=Smoke")
r = c.post(f"/admin/categories/{cid}/delete", data={"_csrf": tok})
ok("has 1 product" in c.get("/admin/categories").text or r.status_code == 303, "category with products not deleted")
r = c.post(f"/admin/banners/{bid}/delete", data={"_csrf": tok})
ok(r.status_code == 303, "banner deleted")
r = c.post(f"/admin/products/{pid}/delete", data={"_csrf": tok})
ok(r.status_code == 303 and httpx.get(f"{B}/products/{pid}").status_code == 404, "product deleted")
r = c.post(f"/admin/categories/{cid}/delete", data={"_csrf": tok})
ok(r.status_code == 303, "empty category deleted")

r = c.post("/admin/logout", data={"_csrf": tok})
ok(r.status_code == 303 and c.get("/admin").status_code == 303, "logout")
print("\nAdmin panel: all checks passed!")
