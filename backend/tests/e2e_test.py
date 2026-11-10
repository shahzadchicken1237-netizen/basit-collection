"""End-to-end test against a running server:  python tests/e2e_test.py"""
import re, sys, random
import httpx

B = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8000"
c = httpx.Client(base_url=B, timeout=20)
def ok(cond, msg):
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond: sys.exit(1)

home = c.get("/home").json()
ok(len(home["categories"]) == 3 and home["banners"], "home: categories + banners")
ok(len(home["sale"]) > 0, "home: sale products")
ok(set(home["store"]["payment_methods"]) == {"cod", "payfast", "card"}, "3 payment methods")

clothing = home["categories"][0]
r = c.get("/products", params={"category_id": clothing["id"]}).json()
ok(r["total"] == 5, f"category filter includes subcategories ({r['total']})")
ok(c.get("/products", params={"q": "khussa"}).json()["total"] == 1, "search")
ok(c.get("/products", params={"on_sale": True}).json()["total"] >= 5, "sale filter")
pa = c.get("/products", params={"sort": "price_asc"}).json()["items"]
ok(pa[0]["final_price"] <= pa[-1]["final_price"], "price sort")

phone = "0300" + str(random.randint(1000000, 9999999))
t = c.post("/auth/register", json={"name": "Ali Khan", "phone": phone, "password": "secret12"})
ok(t.status_code == 201, "register")
ok(c.post("/auth/register", json={"name": "Ali", "phone": phone, "password": "secret12"}).status_code == 400, "duplicate register blocked")
ok(c.post("/auth/login", json={"login": phone, "password": "bad"}).status_code == 400, "wrong password rejected")
tok = c.post("/auth/login", json={"login": phone, "password": "secret12"}).json()["access_token"]
H = {"Authorization": f"Bearer {tok}"}
ok(c.get("/auth/me", headers=H).json()["phone"] == phone, "me")
ok(c.get("/orders").status_code == 401, "orders need login")

prods = c.get("/products", params={"page_size": 60}).json()["items"]
shirt = next(p for p in prods if p["name"] == "Classic White Shalwar Kameez")
rice = next(p for p in prods if p["name"] == "Basmati Rice 5kg")

items = [{"product_id": shirt["id"], "quantity": 2, "size": "M", "color": "White"}]
ok(c.post("/cart/quote", headers=H, json={"items": [{"product_id": shirt["id"], "quantity": 1}]}).status_code == 400, "size required")
ok(c.post("/cart/quote", headers=H, json={"items": [{"product_id": rice["id"], "quantity": 30}]}).status_code == 400, "stock check")
q = c.post("/cart/quote", headers=H, json={"items": items}).json()
ok(q["subtotal"] == 5598 and q["delivery_fee"] == 0 and q["total"] == 5598, f"quote w/ sale price + free delivery {q}")
q = c.post("/cart/quote", headers=H, json={"items": items, "promo_code": "eid30"}).json()
ok(q["discount"] == 1500 and q["total"] == 4098, f"promo percent capped at max {q['discount']}")
q = c.post("/cart/quote", headers=H, json={"items": [{"product_id": rice["id"], "quantity": 1}], "promo_code": "EID30"}).json()
ok(q["discount"] == 0 and "2,000" in q["promo_message"], "promo min order")
ok(q["delivery_fee"] == 200, "delivery fee under threshold")
q = c.post("/cart/quote", headers=H, json={"items": items, "promo_code": "NOPE"}).json()
ok(q["discount"] == 0 and q["promo_code"] is None, "invalid promo")

addr = {"customer_name": "Ali Khan", "customer_phone": phone, "address": "House 12, Street 5, Gulberg", "city": "Lahore"}
before = c.get(f"/products/{shirt['id']}").json()["stock"]
r = c.post("/orders", headers=H, json={**addr, "items": items, "promo_code": "EID30", "payment_method": "cod"})
ok(r.status_code == 201 and r.json()["payment_url"] is None, "COD order")
cod = r.json()["order"]
ok(cod["total"] == 4098, "COD total")
ok(c.get(f"/products/{shirt['id']}").json()["stock"] == before - 2, "stock reduced")
r = c.post("/orders", headers=H, json={**addr, "items": items, "promo_code": "EID30", "payment_method": "cod"})
ok(r.status_code == 400, "per-user promo limit")
ok(c.post(f"/orders/{cod['id']}/cancel", headers=H).json()["status"] == "cancelled", "cancel order")
ok(c.get(f"/products/{shirt['id']}").json()["stock"] == before, "stock restored after cancel")

for method in ("payfast", "card"):
    r = c.post("/orders", headers=H, json={**addr, "items": items, "payment_method": method})
    ok(r.status_code == 201 and r.json()["payment_url"], f"{method} order returns payment_url")
    o, url = r.json()["order"], r.json()["payment_url"]
    page = c.get(url.replace("http://localhost:8000", ""))
    ok(page.status_code == 200 and "DEMO" in page.text, f"{method} demo checkout page")
    ok(c.get(url.replace("http://localhost:8000", "").split("?")[0] + "?sig=bad").status_code == 403, "bad sig rejected")
    action = re.search(r'action="([^"]+result=success)"', page.text).group(1).replace("&amp;", "&")
    res = c.post(action, follow_redirects=False)
    ok(res.status_code == 303 and "status=success" in res.headers["location"], f"{method} pay redirect")
    od = c.get(f"/orders/{o['id']}", headers=H).json()
    ok(od["payment_status"] == "paid" and od["status"] == "confirmed", f"{method} order paid+confirmed")
    ok(c.post(f"/orders/{o['id']}/cancel", headers=H).status_code == 400, "paid order cannot self-cancel")

ok(len(c.get("/orders", headers=H).json()) == 3, "my orders list")
ok(c.get("/admin-api/stats", headers=H).status_code == 403, "admin api blocked for customer")
at = c.post("/auth/login", json={"login": "admin@basitcollection.pk", "password": "admin12345"}).json()["access_token"]
AH = {"Authorization": f"Bearer {at}"}
ok(c.get("/admin-api/stats", headers=AH).json()["orders_total"] >= 3, "admin stats")
ok(c.get("/privacy-policy").status_code == 200 and c.get("/delete-account").status_code == 200, "legal pages")
print("\nSab tests pass!")
