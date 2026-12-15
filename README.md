# 🛍️ M2 Shop — Shop Smart. Live Better.

A real full-stack e-commerce system: **Flutter** app (Android / iOS / Web / desktop)
backed by a **Node.js + Express + MongoDB** API. Premium black-and-purple design,
guest browsing, accounts for buyers and sellers, server-priced checkout,
Cash on Delivery today and Stripe card payments when keys are configured.

---

## ✨ Features

**Shopping**
- Splash screen with session restore, then guest-first browsing (sign-in gates checkout/profile)
- Home: promo banner, category chips, Featured Products, Daily Deals, Popular Products, Recently Viewed
- Categories grid with live product counts
- Search + sort (newest, price ↑↓, rating, popular) with server-side literal search
- Product details: photo, rating/sold, discount, stock, quantity, specifications, reviews (write/read)
- Wishlist, compare tray + compare screen, recently viewed — all persisted on-device
- Cart persisted across restarts, quantity steppers, free-delivery threshold

**Checkout & orders (real, server-priced)**
- Delivery address: saved addresses or a new one at checkout
- Coupons quoted server-side (`WELCOME10` = 10% off, seeded) and re-validated at order creation
- Payment methods from the server: **Cash on Delivery** always; **Card (Stripe)** when `STRIPE_SECRET_KEY` is set
- Orders are priced entirely on the server (clients send product + quantity only), stock is reserved atomically
- Order history and tracking timeline (confirmed → packed → shipped → delivered) with tracking numbers
- Seller/admin accounts can advance order status from the app

**Accounts**
- Register as buyer or seller, login, change password
- Forgot/reset password via emailed one-time code (SMTP when configured)
- Edit profile, saved addresses CRUD, profile shows real orders/coupons/payment methods
- JWT in platform secure storage (Keychain/Keystore), 8+ character password policy, validated email

**Offline resilience**
- If the backend is unreachable the app shows a clearly-labelled demo catalogue instead of a dead screen

**Marketplace (multi-vendor)**
- Sellers register, create a store (pending → admin-approved), and only then can sell — enforced by the backend
- One checkout, many sellers: the backend splits each customer order into per-store seller orders behind the scenes
- Commission ledger per seller order (store override or marketplace default %, admin-configurable), seller wallets with pending → available release on delivery, and payout requests an admin pays/rejects
- Delivery couriers (delivery role) get assigned seller orders and update pick-up/delivery status, syncing customer tracking
- Product Q&A, support tickets with threaded replies, category hierarchy (sub-categories)
- Store discovery in the app (“Our Stores”), sold-by-store on product pages

**Seller & Admin web dashboard** (`web-dashboard/`, React + TypeScript, served by the backend at `/dashboard`)
- Sellers: store management + logo upload, product CRUD with photo upload and stock controls, order processing, wallet/payouts, earnings chart, product reviews
- Admins: marketplace overview (revenue, commission, 7-day sales chart), store approval/suspension + per-store commission rates, user/role management, commission ledger, payout processing, delivery assignment, support inbox, store settings (fees/commission/support/bank details), audit log
- Build: `cd web-dashboard && npm install && npm run build` (`run.sh` builds it automatically when missing; dev mode proxies `/api` to the backend via Vite)

---

## 🧰 Tech stack

| Layer | Tech |
|---|---|
| Frontend | Flutter 3.x (Material 3), Provider, `http`, `shared_preferences`, `flutter_secure_storage`, `google_fonts` (Poppins), `flutter_stripe` |
| Backend | Node.js 20+, Express 5, Mongoose 9, JWT + bcryptjs, Helmet, CORS, express-rate-limit, Multer |
| Database | MongoDB 5+ |
| Payments | Cash on Delivery; Stripe cards; Paynow EcoCash/OneMoney/InnBucks; bank transfer (all provider-verified, see below) |
| Dashboards | React + TypeScript + Vite (seller/admin web app in `web-dashboard/`) |
| Tests | Flutter unit/widget tests (mock HTTP), backend integration tests (`node --test` + in-memory MongoDB) |

## 🎨 Design system

Defined in `lib/theme/app_theme.dart` and used across every screen:

| Token | Value |
|---|---|
| Background | `#08080D` |
| Card surface | `#191923` |
| Primary (purple) | `#792BFA` |
| Text | `#FFFFFF` on `#9A9AB0` secondary |
| Type | Poppins |
| Navigation | Bottom tabs: Home · Categories · Wishlist · Cart · Profile |

---

## ⚡ Quick start

### One command (whole system)

```bash
./run.sh            # MongoDB + backend (+ seed if empty) + build/install/launch the app on a USB-connected phone
./run.sh --no-app   # backend only, no phone step
./run.sh stop       # stop backend + MongoDB
```

`run.sh` starts MongoDB (`~/.local/share/m2-mongo`, port 27017), starts the
backend on `0.0.0.0:5000` (logs: `logs/backend.log`), seeds the catalogue if
it is empty, forwards the phone's `localhost:5000` to this machine with
`adb reverse`, then builds (`flutter build apk --debug`), installs, and
launches the app on the connected phone. Prerequisites: MongoDB and Flutter
installed, backend `.env` present (see `.env.example`), phone connected via
USB with USB debugging enabled. Keep the USB cable attached while using the
app on the phone (the connection to the backend goes through it).

### Manual steps

### 1) Backend

```bash
cd backend
npm install
cp .env.example .env   # set MONGO_URI + a long JWT_SECRET
npm run seed           # categories, suppliers, sample products, WELCOME10, admin
npm run dev            # http://localhost:5000  (health: GET /health)
```

Seeded dev admin (development only): `admin@m2shop.local` / `Admin12345!`
— override with `SEED_ADMIN_EMAIL` / `SEED_ADMIN_PASSWORD`, and change it immediately.

### 2) Flutter app

```bash
flutter pub get
flutter run
```

Default API base is `http://localhost:5000/api`. Override per platform:

```bash
# Android emulator
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
# Physical phone on the same Wi-Fi (use your machine's LAN IP)
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000/api \
            --dart-define=IMAGE_BASE_URL=http://192.168.1.10:5000/uploads
# Physical phone via USB
adb reverse tcp:5000 tcp:5000   # then the defaults work as-is
```

`./build_m2.sh [emulator|device|localhost]` builds a debug APK with the right defines baked in.

### 3) Verify everything

```bash
flutter analyze && flutter test     # frontend
cd backend && npm test              # backend (in-memory MongoDB, no setup needed)
```

CI (`.github/workflows/ci.yml`) runs both suites on every push/PR.

---

## 🔧 Configuration

### Backend (`backend/.env`, see `.env.example`)

| Variable | Purpose |
|---|---|
| `MONGO_URI`, `JWT_SECRET` (≥16 chars), `JWT_EXPIRES_IN` | Database + auth (server refuses to start without them) |
| `HOST`, `PORT`, `NODE_ENV` | Listener |
| `CORS_ORIGIN` | Comma-separated browser origins |
| `UPLOAD_DIR` | Product-image upload folder (default `backend/uploads`, served at `/uploads`) |
| `STRIPE_SECRET_KEY`, `STRIPE_PUBLISHABLE_KEY`, `STRIPE_WEBHOOK_SECRET`, `PAYMENT_CURRENCY` | **Leave blank for Cash-on-Delivery only.** See “Payments” below |
| `SMTP_HOST/PORT/USER/PASS`, `MAIL_FROM` | Password-reset email. Blank = dev console logging only |
| `SEED_ADMIN_EMAIL/PASSWORD` | Admin created by `npm run seed` |

### Flutter (`--dart-define`)

| Define | Purpose |
|---|---|
| `API_BASE_URL` | e.g. `https://api.your-domain.com/api` |
| `IMAGE_BASE_URL` | e.g. `https://api.your-domain.com/uploads` |
| `STRIPE_PUBLISHABLE_KEY` | `pk_test_…`/`pk_live_…` to enable the in-app card sheet |

---

## 🖥️ Web dashboards

Open `http://localhost:5000/dashboard` (after `./run.sh`) and sign in with a
seller or admin account (the app's customers use the mobile/web app).
Seller accounts are created by registering in the app with the **Sell**
option; admins approve their store from **Admin → Stores**. Delivery
couriers are users whose role an admin sets to **Delivery** (Users page);
assign them from **Admin → Deliveries**.

## 💳 Payments

- **Cash on Delivery** works end-to-end with zero configuration: order → tracking → seller advances status.
- **Mobile money (EcoCash / OneMoney / InnBucks)** runs through **Paynow** when `PAYNOW_INTEGRATION_ID` + `PAYNOW_INTEGRATION_KEY` are set on the backend: the server initiates the transaction, the customer approves it (browser/prompt), and the server polls Paynow to confirm before marking the order paid. Until keys are configured those channels are honestly disabled in the UI. Verify against a Paynow merchant test account before going live.
- **Bank transfer** is always offered when instructions are configured in Admin → Store settings; the order records as pending until an admin confirms receipt (refunds are processed from Admin → Commissions & Payouts / the refund endpoint).
- **Card (Stripe)** activates when the server has keys and the app is built with a publishable key:
  1. Create the order (`paymentMethod: "card"`) — the server creates a PaymentIntent for the exact order total.
  2. The app presents the Stripe payment sheet with the client secret.
  3. The server confirms via webhook (`payment_intent.succeeded` → `paymentStatus: paid`); a `/payments/confirm` fallback re-verifies with Stripe for local dev without a tunnel.
  4. Configure the webhook endpoint `https://<your-domain>/api/payments/webhook` in the Stripe dashboard with event `payment_intent.succeeded` / `payment_intent.payment_failed`.
  5. Test cards: `4242 4242 4242 4242`, any future date/CVC.
- Until keys exist, the API honestly reports card as unavailable (`503`) and the UI disables it — orders are never marked paid without provider confirmation.

## 📱 Release notes

- **Android**: `applicationId` is `com.m2shop.app`, INTERNET permission is in the main manifest, app label is “M2 Shop”. Release signing reads `android/key.properties` (template: `key.properties.example`) and falls back to the debug key for local builds only — **create a real keystore before publishing**.
- **Cleartext**: Android currently permits `http://` so LAN/emulator development works. Before production, deploy the API over **HTTPS**, point `API_BASE_URL` at it, and remove `android:usesCleartextTraffic="true"` from the manifest. iOS likewise requires HTTPS (ATS) in production.
- **Web**: build with `flutter build web --release --dart-define=API_BASE_URL=https://…`.

## 🗂️ Project structure

```text
m2/
├── lib/                      # Flutter app
│   ├── theme/                # design system (colors, gradients, Poppins theme)
│   ├── models/               # Product, User/Address, ShopOrder, Review
│   ├── services/             # ApiService (injectable, typed errors)
│   ├── providers/            # Auth (secure storage), Cart (persisted), ShoppingBehavior
│   ├── widgets/              # ProductCard, M2Logo, GradientButton, steppers…
│   └── screens/              # Splash, Home, Categories, Detail, Cart, Checkout,
│                             # Orders, Profile, Addresses, Auth…
├── backend/
│   ├── config/               # env validation, database
│   ├── models/               # User, Product, Order, Review, Category, Coupon, …
│   ├── controllers/          # auth, users, products, orders, reviews, payments…
│   ├── routes/ middleware/ utils/
│   ├── tests/                # integration tests (in-memory MongoDB)
│   ├── seed.js  server.js
├── test/                     # Flutter tests
└── .github/workflows/ci.yml
```

## 🔌 API overview (base `/api`)

| Area | Endpoints |
|---|---|
| Auth | `POST /auth/register|login|forgot-password|reset-password`, `POST /auth/logout` |
| User | `GET/PUT /user`, `PUT /user/password`, `POST/DELETE /user/addresses[/:id]` |
| Catalogue | `GET /categories`, `GET/POST/PUT/DELETE /products[/:id]` (seller/admin create), `GET/POST/DELETE /products/:id/reviews[/:reviewId]` |
| Commerce | `POST /coupons/quote`, `GET /coupons/active`, `POST/GET /orders`, `GET /orders/:id`, `PATCH /orders/:id/status` |
| Payments | `GET /payments/methods`, `POST /payments/create-intent|confirm|webhook` |
| Marketplace | `GET/POST /suppliers`, `POST/GET /rfqs`, `POST/GET /messages`, `POST /contact` |
| Stores & sellers | `GET /stores`, `GET /stores/:slug`, `GET/POST/PUT /stores/mine`, `POST /stores/mine/logo`, `GET /seller/stats|orders|wallet|payouts`, `PATCH /seller/orders/:id/status`, `POST /seller/payouts` |
| Delivery & support | `GET /deliveries`, `PATCH /deliveries/:id/assign|status`, `POST/GET /support`, `GET /support/:id`, `POST /support/:id/replies` |
| Admin | `GET /admin/stats|users|stores|commissions|payouts|reviews|audit`, `PATCH /admin/users/:id/role`, `PATCH /admin/stores/:id`, `PATCH /admin/payouts/:id` |
| Health | `GET /health` → `{status, database, uptimeSeconds}` |

Products support `?category=&search=&sort=&featured=&dailyDeals=&page=&limit=`.
Errors are `{ "error": "…" }` with proper status codes (400 validation, 401/403 auth, 404, 409 duplicates).
