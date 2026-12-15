# 🛍️ M2 Shop — Full-Stack E-Commerce Platform

A polished full-stack commerce app built with **Flutter** (frontend) and **Node.js/Express + MongoDB** (backend).

---

## ✨ What’s Included

- 🔐 JWT auth (register/login)
- 🧭 Product discovery with search/filter/sort
- 🛒 Cart, wishlist, recently viewed, and compare flows
- 🎯 Personalized rails + daily deals
- 📶 Offline-aware UX with fallback demo data
- 🧱 Secure backend architecture with middleware protections

---

## 🧰 Tech Stack

### Frontend

- Flutter 3.x
- Provider state management
- `http` + `shared_preferences`

### Backend

- Node.js + Express
- MongoDB
- JWT + bcrypt
- Helmet + CORS + rate limiting

---

## ⚡ Fast Start (Recommended)

### 1) Start backend

```bash
cd backend
npm install
npm run dev
```

API base: `http://localhost:5000`

### 2) Start Flutter app

```bash
cd ..
flutter pub get
flutter run
```

---

## 🔧 Environment Setup

Create `backend/.env`:

```env
HOST=localhost
PORT=5000
NODE_ENV=development
MONGO_URI=mongodb://127.0.0.1:27017/m2_shop
JWT_SECRET=replace_with_secure_secret
JWT_EXPIRES_IN=7d
CORS_ORIGIN=http://localhost:3000,http://localhost:8080,http://localhost:5000
```

Flutter API config defaults to localhost and can be overridden with:

- `--dart-define=API_BASE_URL=http://your-host:5000/api`
- `--dart-define=IMAGE_BASE_URL=http://your-host:5000/uploads`

---

## 📱 UX Features

- Attractive dark UI with modern cards/chips
- Global backend-status banners (offline + back-online pulse)
- Resilient image handling with visual fallbacks
- Compare tray + compare screen with value ranking

---

## 🗂️ Project Structure

```text
m2/
├── backend/                # Express API
├── lib/                    # Flutter app source
│   ├── config/
│   ├── models/
│   ├── providers/
│   ├── screens/
│   ├── services/
│   └── widgets/
├── test/
└── pubspec.yaml
```

---

## 🧪 Validation Commands

- Flutter static analysis: `flutter analyze`
- Flutter tests: `flutter test`
- Backend tests: `cd backend && npm test`

---

## 🐛 Common Issues

### “Failed to fetch” in Flutter web

- Ensure backend is running on port 5000
- Confirm API base URL in `lib/config/api_config.dart`
- Verify CORS origin includes your frontend URL

### `flutter run` launched from wrong folder

Run Flutter commands from project root:

`/home/mufutumari/Desktop/projects/m2`

---

## 🚢 Deployment Notes

- Set production env vars in backend
- Point Flutter `API_BASE_URL` to deployed API
- Build release artifacts:
  - `flutter build apk --release`
  - `flutter build web --release`

---

## 🤝 Contributing

1. Create a feature branch
2. Commit focused changes
3. Run analyze/tests
4. Open a PR

---

Built with care for practical commerce workflows and modern UX.
