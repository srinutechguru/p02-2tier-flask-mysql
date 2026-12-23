#### Note: Automates every troubleshooting check from your local Docker Compose debugging session (missing .env, missing cryptography, port 5000/5001 hijacks, and MySQL health).
#### Note: ./scripts/autofix.sh



#!/usr/bin/env bash
# ==============================================================================
# p02-2tier-flask-mysql | Local Troubleshooting & Auto-Fix Script
# Usage:
#   ./scripts/autofix.sh
# ==============================================================================
set -euo pipefail

echo "========================================================"
echo " p02-2tier-flask-mysql | Auto-Fix & Diagnostics"
echo "========================================================"

# 1. Ensure .env exists
if [ ! -f ".env" ]; then
  if [ -f ".env.example" ]; then
    cp .env.example .env
    echo "[FIXED] Created .env from .env.example (review passwords before prod use)."
  else
    echo "[FAIL] Neither .env nor .env.example found!"
    exit 1
  fi
else
  echo "[OK] .env file exists."
fi

# 2. Ensure cryptography is in requirements.txt (MySQL 8.0 caching_sha2_password)
if ! grep -qi "^cryptography" requirements.txt; then
  echo "cryptography==42.0.5" >> requirements.txt
  echo "[FIXED] Added cryptography==42.0.5 to requirements.txt."
else
  echo "[OK] cryptography is present in requirements.txt."
fi

# 3. Check APP_PORT in .env and warn on macOS AirPlay (5000) or occupied ports
APP_PORT=$(grep -E '^APP_PORT=' .env | cut -d'=' -f2 | tr -d '[:space:]' || echo "5005")
echo "[INFO] Configured APP_PORT=${APP_PORT}"

if [ "${APP_PORT}" = "5000" ] && lsof -i :5000 2>/dev/null | grep -q "ControlCe"; then
  echo "[WARN] macOS ControlCenter (AirPlay) is listening on port 5000."
  sed -i.bak 's/^APP_PORT=5000/APP_PORT=5005/' .env && rm -f .env.bak
  APP_PORT="5005"
  echo "[FIXED] Switched APP_PORT to 5005 in .env."
fi

if lsof -i ":${APP_PORT}" >/dev/null 2>&1; then
  echo "[INFO] Port ${APP_PORT} is currently in use:"
  lsof -i ":${APP_PORT}" | head -n 5 || true
else
  echo "[OK] Port ${APP_PORT} is free."
fi

# 4. Check Docker Compose /health endpoint if running
if docker ps --filter "name=p02-flask-app" --format "{{.Names}}" | grep -q "p02-flask-app"; then
  RESP=$(curl -s -w "\nHTTP_CODE:%{http_code}" "http://localhost:${APP_PORT}/health" || true)
  echo "[INFO] /health response on port ${APP_PORT}:"
  echo "${RESP}"
  if echo "${RESP}" | grep -q "cryptography"; then
    echo "[ACTION] Rebuilding container to include cryptography..."
    docker compose up -d --build
  fi
else
  echo "[INFO] p02-flask-app is not running. Start it with: docker compose up -d --build"
fi

echo "========================================================"
echo " Auto-fix check complete."
echo "========================================================"
