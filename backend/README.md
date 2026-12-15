# 🚀 M2 Shop Backend API

Production-minded Node.js/Express backend for **M2 Shop**, built for secure authentication, product management, and resilient API delivery.

---

## ✨ Highlights

- 🔐 JWT authentication and protected routes
- 🛡️ Security hardening (Helmet, CORS, rate limiting)
- 🗂️ MongoDB models for users, products, comments, and complaints
- 📦 File upload support + optional S3 utility integration
- ⚙️ Environment-driven configuration for local and production

---

## 🧰 Prerequisites

- Node.js **16+**
- npm or yarn
- MongoDB **5+**

---

## ⚡ Quick Start

1. Install dependencies

   `npm install`

2. Create `backend/.env` and add:

   ```env
   HOST=localhost
   PORT=5000
   NODE_ENV=development
   MONGO_URI=mongodb://127.0.0.1:27017/m2_shop
   JWT_SECRET=replace_with_a_long_secure_secret
   JWT_EXPIRES_IN=7d
   CORS_ORIGIN=http://localhost:3000,http://localhost:8080,http://localhost:5000
   UPLOAD_LIMIT=10mb
   UPLOAD_DIR=./uploads
   ```

3. Start the API

   `npm run dev`

4. Verify health

   `http://localhost:5000/health`

---

## 🏃 Run Modes

- Development (hot reload): `npm run dev`
- Production: `npm start`

Default API base: `http://localhost:5000/api`

---

## 📁 Structure

```text
backend/
├── controllers/            # Route handlers
├── middleware/             # Auth + upload middleware
├── models/                 # MongoDB models
├── routes/                 # API routes
├── uploads/                # Uploaded files
├── utils/                  # Utilities (S3 helper, etc.)
├── server.js               # App entry
└── package.json
```

---

## 🔐 Auth Pattern

Protected endpoints require:

`Authorization: Bearer <token>`

Token is returned on successful register/login.

---

## 📡 Core Endpoints

### Authentication

- `POST /api/auth/register`
- `POST /api/auth/login`

### Products

- `GET /api/products`
- `POST /api/products` (protected)
- `PUT /api/products/:id` (protected)
- `DELETE /api/products/:id` (protected)

### Others

- `GET/POST /api/comments`
- `GET/POST /api/complaints`
- `GET/PUT /api/user`
- `GET /health`

---

## 🧪 Testing

`npm test`

---

## 🚢 Deployment Notes

For production set:

- `NODE_ENV=production`
- strong `JWT_SECRET`
- production `MONGO_URI`
- strict `CORS_ORIGIN`

Optional PM2:

`pm2 start server.js --name m2-shop-api`

---

## 🛠️ Troubleshooting

### MongoDB connection fails

- Confirm MongoDB is running
- Recheck `MONGO_URI`
- Validate local firewall/network

### Port 5000 already in use

- Change `PORT` in `.env`
- Or stop conflicting process

### CORS errors

- Ensure frontend origin is listed in `CORS_ORIGIN`
- Include exact protocol + host + port

---

## 📎 Related

For Flutter frontend and full-stack setup, see root `README.md`.
