# M2 Shop Backend API

Node.js + Express 5 + MongoDB (Mongoose 9) API for the M2 Shop Flutter app.
The full project guide (quick start, configuration, payments, deployment) lives
in the [root README](../README.md). This file is the backend-only summary.

## Run

```bash
npm install
cp .env.example .env   # MONGO_URI + long JWT_SECRET required
npm run seed           # categories, suppliers, products, WELCOME10 coupon, admin
npm run dev            # nodemon, http://localhost:5000
npm test               # integration tests (in-memory MongoDB via mongodb-memory-server)
```

## Structure

```text
server.js            app factory + startServer() (graceful SIGTERM/SIGINT shutdown)
seed.js              idempotent dev seed
config/              env.js (fail-fast validation), database.js
models/              User (+addresses, roles), Product, Order, Review, Category, Coupon,
                     Supplier, RFQ, Message, Contact
controllers/         auth, user (profile/addresses), product, review, order, coupon,
                     payment (COD + Stripe), category, supplier, rfq, message, contact
routes/              one router per resource; auth + role middleware per route table
middleware/          auth (JWT + fresh user load), optionalAuth, roles, upload (hardened)
utils/               validation, tokens, mail (SMTP reset emails), asyncHandler
tests/api.test.js    auth validation, product permissions, server-priced orders,
                     coupons, reviews/rating, payment-method reporting, PII protection
```

## Security posture

- Passwords: bcrypt (10 rounds), minimum 8 characters; login errors are enumeration-safe.
- Password reset: one-time codes stored only as SHA-256 hashes, 30-minute expiry, emailed via SMTP when configured.
- JWT payload carries only the user id; roles are re-read from the DB on every request.
- Rate limits: generous global `/api` limit + strict 20/15 min on credential endpoints.
- Uploads: 5 MB cap, JPG/PNG/WebP/GIF allow-list (mimetype + generated extension), random filenames, path independent of cwd.
- All list endpoints are scoped: buyers see only their own orders/RFQs/messages; contacts are admin-only.
- Orders are priced on the server from Product documents; client-supplied prices are ignored.

## Payments

Cash on Delivery always works. Card payments use Stripe when `STRIPE_SECRET_KEY`
(+ `STRIPE_PUBLISHABLE_KEY`, `STRIPE_WEBHOOK_SECRET`) is set:
`POST /payments/create-intent` creates an intent for an existing card order,
`/payments/confirm` re-verifies status with Stripe, and
`POST /payments/webhook` (raw body, signature-checked) marks orders paid.
Without keys the endpoints return `503` and the app disables the card option.
