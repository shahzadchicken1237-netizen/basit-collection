# Basit Collection – Mukammal Project

Kapre, joote aur general store ki online shopping app.

| Hissa | Technology | Folder |
|---|---|---|
| Mobile App (Android + iPhone) | Flutter | `app/` |
| Backend API | FastAPI (Python) | `backend/` |
| Database | PostgreSQL | – |
| Admin Panel | Website (backend ke andar) | `http://localhost:8000/admin` |

**Payment ke 3 tareeqe:** Cash on Delivery, PayFast, aur Debit/Credit Card. Card payment PayFast ke secure page se hoti hai.

---

## 1) Backend chalana (localhost)

### Zaroori cheezein
- Python 3.11 ya naya
- PostgreSQL 14 ya naya

### Database banayein (sirf pehli dafa)
pgAdmin ya `psql` mein ye chalayein:
```sql
CREATE USER basit WITH PASSWORD 'basit123';
CREATE DATABASE basit_collection OWNER basit;
```

### Backend setup
```bash
cd backend
python -m venv venv
# Windows:      venv\Scripts\activate
# Mac/Linux:    source venv/bin/activate
pip install -r requirements.txt

copy .env.example .env        # Mac/Linux par: cp .env.example .env
# .env kholein aur SECRET_KEY, ADMIN_PASSWORD badal dein

python -m app.seed            # tables + admin + sample products
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Ab ye pages khul jayenge:
- API documentation: http://localhost:8000/docs
- **Admin Panel:** http://localhost:8000/admin
  (login: `.env` wala `ADMIN_EMAIL` / `ADMIN_PASSWORD`, default `admin@basitcollection.pk` / `admin12345`)

### Test chalana
Server chal raha ho, phir doosri terminal mein:
```bash
python tests/e2e_test.py
```
Ye register, login, cart, promo code, stock, COD, PayFast/Card payment aur cancel, sab check karta hai.

---

## 2) Admin Panel mein kya kya hai

| Menu | Kaam |
|---|---|
| **Dashboard** | Aaj ki sale, orders, 14 din ka chart, orders by status, top selling products, kam stock |
| **Orders** | Status ke tabs aur search. Order kholein: ek click se "Mark confirmed / packed / shipped / delivered", notes, payment status, invoice print, customer ko call/WhatsApp. Cancel karne par stock khud wapas aa jata hai. COD order "delivered" karne par payment "paid" ho jati hai |
| **Customers** | Har customer ke orders aur kul kharcha, block/unblock |
| **Products** | Tasveeron wale cards, search, filters (live, hidden, sale, featured, low stock). Form mein tasveerein **drag & drop** se upload (khud chhoti ho jati hain), cover aur tarteeb badlein, sizes/colors ke chips, sale price aur sale end date. Ek saath kai products: show/hide, featured, sale khatam, delete |
| **Categories** | Main aur sub-categories, app ka icon, tasveer, tarteeb |
| **Banners** | Home screen slider, live preview ke saath. Tap par: sale, category, product ya promo code. Start/end date |
| **Promo Codes** | % ya Rs discount, kam az kam order, zyada se zyada discount, kul limit, per-customer limit, tareekhein |
| **Settings** | Delivery charges, free delivery ki had, payment methods on/off, support number, announcement. Apna naam aur password badlein |

Upar search bar (`/` dabayein) se orders, products aur customers ek saath dhoondein. Dark mode ka button bhi upar hai.

---

## 3) Flutter App chalana

### Zaroori cheezein
- Flutter 3.24 ya naya (`flutter --version`)
- Android Studio (emulator ke liye) ya USB se juda Android phone

### Pehli dafa setup
```bash
cd app
flutter create --org pk.basitcollection --project-name basit_collection --platforms android,ios .
flutter pub get
```
> `flutter create .` sirf `android/` aur `ios/` folders banata hai. Hamari `lib/` files, `pubspec.yaml`
> aur `AndroidManifest.xml` nahi badalti. Agar kabhi poochay to overwrite **na** karein.

### App chalayein
```bash
# Android emulator (backend usi computer par):
flutter run

# Asal phone (phone aur computer ek hi WiFi par):
#   computer ka IP maloom karein (Windows: ipconfig, Mac: ifconfig) masalan 192.168.1.5
flutter run --dart-define=API_URL=http://192.168.1.5:8000
```

### App ki screens
Home (banners, categories, sale, featured, naye products) · Categories · Search + sort · Product detail
(size, color, quantity) · Cart · Checkout (address, promo code, 3 payment methods) · Payment (secure WebView) ·
Orders + tracking timeline · Order cancel / dobara payment · Login / Register · Profile (WhatsApp, call,
privacy policy, account delete)

### Rang (Colour theme)
Rang `lib/theme.dart` mein hain:
- **Navy `#1F3A5F`:** bharosa aur premium feel (main colour)
- **Coral `#E07A5F`:** navy ka complementary rang. Sirf "Buy", "Checkout" jaise action buttons par, taake nazar foran wahan jaye
- **Ivory `#F7F5F2`:** background. Is par kapron ki tasveerein natural lagti hain
- **Red:** sirf sale, **Green:** sirf success. Har rang ka ek hi matlab hai

---

## 4) PayFast lagana (approval milne ke baad)

Jab tak keys nahi lagti, app mein **DEMO payment page** khulta hai, taake poora flow test ho sake.

1. PayFast se **Merchant ID** aur **Secured Key** lein
2. `backend/.env` mein likhein:
   ```
   PAYFAST_MERCHANT_ID=xxxx
   PAYFAST_SECURED_KEY=xxxx
   ```
3. Pehle UAT (test) URLs ke saath test karein. Live hone par PayFast jo **live URLs** de, woh `PAYFAST_TOKEN_URL` aur `PAYFAST_POST_URL` mein lagayein
4. `PUBLIC_BASE_URL` ko apne live server ka HTTPS address karein. PayFast customer ko wapas isi address par bhejta hai
5. `PAYMENT_DEMO_MODE=False` kar dein
6. PayFast ki integration guide (jo woh account ke saath bhejte hain) se field names ek dafa mila lein.
   Code `backend/app/payments/payfast.py` mein hai

> **Google Pay ke bare mein:** Pakistan mein Google Pay ka direct merchant setup aam nahi hai. Is liye
> "Card" option PayFast ke zariye Visa/Mastercard card leta hai. Agar baad mein koi aisa gateway mile jo
> Google Pay support karta ho, to sirf `payments/` folder mein naya provider add karna hoga.

---

## 5) Google Play par daalne se pehle (zaroori checklist)

- [ ] **Backend online server par** lagayein (VPS: DigitalOcean, Hostinger, Contabo waghera) **HTTPS** ke saath. Localhost par app logon ke phone se nahi chalegi
- [ ] Flutter build live URL ke saath banayein:
      `flutter build appbundle --dart-define=API_URL=https://api.aapkadomain.pk`
- [ ] `AndroidManifest.xml` mein `usesCleartextTraffic="false"` kar dein
- [ ] `.env` mein mazboot `SECRET_KEY` aur naya `ADMIN_PASSWORD` lagayein, `PAYMENT_DEMO_MODE=False`
- [ ] Play Console → **Privacy Policy URL:** `https://api.aapkadomain.pk/privacy-policy`
- [ ] Play Console → **Account deletion URL:** `https://api.aapkadomain.pk/delete-account` (app ke andar bhi "Account Delete" button mojood hai)
- [ ] **Data Safety form:** naam, phone, email, address (order ke liye) collect hota hai. Card data app save nahi karti
- [ ] App icon lagayein (`flutter_launcher_icons` package se) aur screenshots tayyar karein
- [ ] App **signing key** banayein aur mehfooz rakhein. Iske baghair update nahi ho sakti
- [ ] Asal products aur tasveerein admin panel se daalein, aur sample products hata dein
- [ ] Database ka rozana **backup** lagayein

Physical products (kapre, joote, grocery) bechne wali apps ke liye Google Play Billing zaroori nahi.
Is liye PayFast, card aur COD lagana Play policy ke andar hai.

---

## 6) Folder structure
```
backend/
  app/
    main.py            # FastAPI app, privacy policy page
    models.py          # Database tables
    schemas.py         # API request/response
    services.py        # Qeemat, promo code, stock ka hisaab
    admin_panel/       # Admin panel (routes, templates, CSS/JS)
    seed.py            # Sample data
    routers/           # auth, catalog, orders, payments, admin_api
    payments/payfast.py
  tests/e2e_test.py, tests/admin_smoke_test.py
  uploads/             # Upload ki gayi tasveerein
app/
  lib/
    main.dart, config.dart (API URL), theme.dart (rang), api.dart, models.dart
    state/             # Login aur cart
    screens/           # Saari screens
    widgets/           # Product card waghera
```

## Security notes
- Qeemat, discount aur delivery hamesha **server** par calculate hoti hai. App se koi qeemat nahi badal sakta
- Passwords bcrypt se encrypted hote hain, login JWT token se hota hai
- Payment links signed hote hain. PayFast ka jawab `validation_hash` se verify hota hai
- Order par stock kam hota hai, cancel par wapas aata hai
