#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

CONFIG_FILE="$ROOT_DIR/config/platform.json"

read_config() {
  local service="$1"
  local key="$2"
  local fallback="$3"
  python3 - "$CONFIG_FILE" "$service" "$key" "$fallback" <<'PY'
import json
import sys
from pathlib import Path
path, service, key, fallback = sys.argv[1:5]
try:
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    print(data.get("services", {}).get(service, {}).get(key) or fallback)
except Exception:
    print(fallback)
PY
}

BACKEND_HEALTH_URL="$(read_config backend healthUrl http://localhost:8000/api/health)"
BACKEND_PORT="$(read_config backend port 8000)"
LANDING_URL="$(read_config landing url http://localhost:3456)"
OPTIMIZER_URL="$(read_config optimizer url http://localhost:5173)"
GENERATOR_URL="$(read_config generator url http://localhost:3000)"
JOB_RADAR_URL="$(read_config jobRadar url http://localhost:8010)"
JOB_RADAR_PORT="$(read_config jobRadar port 8010)"

echo "========================================"
echo "  Resume Platform - One-Click Start"
echo "========================================"
echo ""

BACKEND_PID=""
JOB_RADAR_PID=""

cleanup() {
  if [ -n "${BACKEND_PID:-}" ]; then
    kill "$BACKEND_PID" 2>/dev/null || true
  fi
  if [ -n "${JOB_RADAR_PID:-}" ]; then
    kill "$JOB_RADAR_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [ "${1:-}" != "--no-backend" ]; then
  echo "[1/4] Starting Python backend..."

  VENV_DIR="$ROOT_DIR/backend/.venv"
  if [ ! -d "$VENV_DIR" ]; then
    echo "  Creating Python venv..."
    python3 -m venv "$VENV_DIR"
    "$VENV_DIR/bin/pip" install -r "$ROOT_DIR/backend/requirements.txt" > /dev/null 2>&1
  fi

  cd "$ROOT_DIR/backend"
  PYTHONPATH="$ROOT_DIR/backend" "$VENV_DIR/bin/python" -m uvicorn app.main:app --host 0.0.0.0 --port "$BACKEND_PORT" --reload &
  BACKEND_PID=$!
  cd "$ROOT_DIR"

  echo "  Python backend starting: $BACKEND_HEALTH_URL"
  for _ in $(seq 1 20); do
    if curl -fsS "$BACKEND_HEALTH_URL" >/dev/null 2>&1; then
      echo "  Python backend ready: $BACKEND_HEALTH_URL"
      break
    fi
    sleep 1
  done
fi

if [ "${1:-}" != "--no-job-radar" ] && [ -f "$ROOT_DIR/apps/job-radar/boss_app.py" ]; then
  echo "[2/4] Starting Job Radar..."
  cd "$ROOT_DIR/apps/job-radar"
  python3 boss_app.py --host 127.0.0.1 --port "$JOB_RADAR_PORT" &
  JOB_RADAR_PID=$!
  cd "$ROOT_DIR"
  echo "  Job Radar starting: $JOB_RADAR_URL"
fi

echo "[3/4] Installing frontend dependencies..."
npm install --silent 2>/dev/null

echo "[4/4] Starting all frontend services in parallel..."
echo ""
echo "  Landing Page      -> $LANDING_URL"
echo "  Resume Optimizer  -> $OPTIMIZER_URL"
echo "  Resume Generator  -> $GENERATOR_URL"
echo "  Job Radar         -> $JOB_RADAR_URL"
echo ""
echo "Press Ctrl+C to stop all services"
echo ""

npx turbo dev
