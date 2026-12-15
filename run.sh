#!/usr/bin/env bash
# M2 Shop — one-command runner.
#
#   ./run.sh            MongoDB + backend (+ seed if empty) + install & launch app on a connected phone
#   ./run.sh --no-app   MongoDB + backend only (no phone build/install)
#   ./run.sh stop       Stop the backend and MongoDB started by this script
#
# The phone talks to the backend at http://localhost:5000 (its default),
# forwarded to this machine with `adb reverse` over USB.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="$ROOT/backend"
DBPATH="$HOME/.local/share/m2-mongo"
LOG_DIR="$ROOT/logs"
RUN_DIR="$ROOT/.run"
BACKEND_LOG="$LOG_DIR/backend.log"
PID_FILE="$RUN_DIR/backend.pid"
APK="$ROOT/build/app/outputs/flutter-apk/app-debug.apk"
PACKAGE="com.m2shop.app"
ACTIVITY="$PACKAGE/$PACKAGE.MainActivity"
mkdir -p "$LOG_DIR" "$RUN_DIR" "$DBPATH"

log() { printf '\n==> %s\n' "$*"; }
warn() { printf '!!  %s\n' "$*" >&2; }

backend_up() {
  curl -fsS -m 2 "http://127.0.0.1:5000/health" >/dev/null 2>&1
}

mongo_up() {
  (ss -ltn 2>/dev/null || netstat -ltn 2>/dev/null) | grep -q ':27017'
}

start_mongo() {
  if mongo_up; then
    log "MongoDB already listening on 27017 — skipping"
    return
  fi
  log "Starting MongoDB (data: $DBPATH)"
  mongod --dbpath "$DBPATH" --bind_ip 127.0.0.1 --port 27017 \
    --fork --logpath "$DBPATH/mongod.log" >/dev/null
}

start_backend() {
  if backend_up; then
    log "Backend already healthy on http://0.0.0.0:5000 — skipping"
    return
  fi
  log "Starting backend (HOST=0.0.0.0, log: $BACKEND_LOG)"
  # Detach fully: new session, all stdio redirected, removed from this
  # shell's job table — otherwise bash would wait on the server at exit.
  pushd "$BACKEND_DIR" >/dev/null
  HOST=0.0.0.0 setsid node server.js >"$BACKEND_LOG" 2>&1 </dev/null &
  echo $! >"$PID_FILE"
  disown 2>/dev/null || true
  popd >/dev/null
  for _ in $(seq 1 30); do
    if backend_up; then
      log "Backend healthy: $(curl -fsS -m 2 http://127.0.0.1:5000/health)"
      return
    fi
    sleep 1
  done
  warn "Backend did not become healthy. Last log lines:"
  tail -20 "$BACKEND_LOG" >&2 || true
  exit 1
}

seed_if_empty() {
  local total
  total="$(curl -fsS -m 5 'http://127.0.0.1:5000/api/products?limit=1' \
    | python3 -c 'import json,sys; print(json.load(sys.stdin).get("total", 0))' 2>/dev/null || echo 0)"
  if [ "$total" = "0" ]; then
    log "Catalogue is empty — seeding demo data (products, coupon WELCOME10, admin)"
    (cd "$BACKEND_DIR" && node seed.js | tail -8)
  else
    log "Catalogue already seeded ($total products) — skipping seed"
  fi
}

build_dashboard() {
  if [ -f "$ROOT/web-dashboard/dist/index.html" ]; then
    log "Web dashboard already built (web-dashboard/dist) — skipping build"
    return
  fi
  log "Building web dashboard (seller/admin, served at /dashboard)"
  if (cd "$ROOT/web-dashboard" && npm install --silent && npm run build >/dev/null 2>&1); then
    log "Web dashboard built"
  else
    warn "Web dashboard build failed — backend still runs; dashboard at /dashboard will 404 until built manually:"
    warn "  cd web-dashboard && npm install && npm run build"
  fi
}

install_and_launch_app() {
  if ! command -v adb >/dev/null 2>&1; then
    warn "adb not found — skipping phone install. Backend is running; install the app manually."
    return
  fi
  local device
  device="$(adb devices 2>/dev/null | awk '$2 == "device" { print $1; exit }')"
  if [ -z "$device" ]; then
    warn "No Android device connected via USB — skipping phone install."
    warn "Connect your phone (USB debugging on), then run ./run.sh again, or just the install step:"
    warn "  adb reverse tcp:5000 tcp:5000 && flutter run -d <device>"
    return
  fi

  log "Phone detected ($device) — forwarding localhost:5000 to this PC"
  adb reverse tcp:5000 tcp:5000 >/dev/null || warn "adb reverse failed (continuing)"

  log "Building debug APK (incremental, reuses cache)"
  (cd "$ROOT" && flutter build apk --debug 2>&1 | tail -2)

  log "Installing $PACKAGE on the phone"
  adb install -r "$APK" | tail -1

  log "Launching the app"
  adb shell am start -W -n "$ACTIVITY" >/dev/null 2>&1 || true
  sleep 3
  local pid
  pid="$(adb shell pidof "$PACKAGE" 2>/dev/null || true)"
  if [ -n "$pid" ]; then
    log "✅ App running on phone (pid $pid)"
  else
    warn "App process not found after launch — check the phone screen / logcat."
  fi
}

stop_all() {
  log "Stopping M2 Shop"
  if [ -f "$PID_FILE" ]; then
    local pid
    pid="$(cat "$PID_FILE")"
    kill "$pid" 2>/dev/null && log "Backend stopped (pid $pid)" || true
    rm -f "$PID_FILE"
  fi
  # Fallback: free port 5000 if something else is serving there.
  if backend_up; then
    fuser -k 5000/tcp >/dev/null 2>&1 || true
    sleep 1
    backend_up && warn "Port 5000 still responding after stop attempt." || log "Backend stopped (port 5000 freed)"
  fi
  if mongo_up; then
    mongod --dbpath "$DBPATH" --shutdown >/dev/null 2>&1 \
      && log "MongoDB stopped" \
      || warn "Could not shut down MongoDB via dbpath (left running)."
  fi
  log "Done"
}

case "${1:-}" in
  stop|--stop)
    stop_all
    ;;
  --help|-h)
    sed -n '2,10p' "${BASH_SOURCE[0]}"
    ;;
  ""|--no-app)
    start_mongo
    start_backend
    seed_if_empty
    build_dashboard
    if [ "${1:-}" != "--no-app" ]; then
      install_and_launch_app
    fi
    log "M2 Shop is up"
    printf '  Backend : http://localhost:5000/health\n'
    printf '  API     : http://localhost:5000/api\n'
    printf '  Logs    : %s\n' "$BACKEND_LOG"
    printf '  Stop    : ./run.sh stop\n'
    ;;
  *)
    echo "Usage: ./run.sh [--no-app|stop]" >&2
    exit 2
    ;;
esac
