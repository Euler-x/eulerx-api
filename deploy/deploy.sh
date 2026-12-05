#!/usr/bin/env bash
set -euo pipefail

# ═══════════════════════════════════════════════════════════
# StackAlpha Deploy Script
# Called by CI/CD after SSH into the server
# ═══════════════════════════════════════════════════════════

APP_DIR="/home/stackalpha/stackalpha-api"
BACKEND_DIR="${APP_DIR}/backend"
DEPLOY_DIR="${APP_DIR}/deploy"
PYTHON_VERSION="3.11"

echo "═══════════════════════════════════════════"
echo "  StackAlpha Deployment"
echo "═══════════════════════════════════════════"

# ── 1. Pull latest code ────────────────────────────────────
echo "[1/6] Pulling latest code..."
cd "${APP_DIR}"
git fetch origin main
git reset --hard origin/main

# ── 2. Install/update dependencies ────────────────────────
echo "[2/6] Installing dependencies..."
cd "${BACKEND_DIR}"
export PATH="$HOME/.local/bin:$PATH"
uv sync --no-dev

# ── 3. Run database migrations ─────────────────────────────
echo "[3/6] Running database migrations..."
cd "${BACKEND_DIR}"
source .venv/bin/activate
alembic upgrade head
deactivate

# ── 4. Copy service files ──────────────────────────────────
echo "[4/6] Updating service files..."
sudo cp "${DEPLOY_DIR}/stackalpha-api.service" /etc/systemd/system/
sudo cp "${DEPLOY_DIR}/stackalpha-celery.service" /etc/systemd/system/
sudo cp "${DEPLOY_DIR}/stackalpha-beat.service" /etc/systemd/system/
sudo cp "${DEPLOY_DIR}/nginx-stackalpha.conf" /etc/nginx/sites-available/stackalpha
sudo ln -sf /etc/nginx/sites-available/stackalpha /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl daemon-reload

# ── 5. Restart services ───────────────────────────────────
echo "[5/6] Restarting services..."
sudo systemctl restart stackalpha-api
sudo systemctl restart stackalpha-celery
sudo systemctl restart stackalpha-beat
sudo nginx -t && sudo systemctl restart nginx

# ── 6. Verify services are running ─────────────────────────
echo "[6/6] Verifying services..."
sleep 3

SERVICES=("stackalpha-api" "stackalpha-celery" "stackalpha-beat" "nginx" "redis-server")
ALL_OK=true

for svc in "${SERVICES[@]}"; do
    if systemctl is-active --quiet "$svc"; then
        echo "  ✓ $svc is running"
    else
        echo "  ✗ $svc is NOT running"
        ALL_OK=false
    fi
done

if [ "$ALL_OK" = true ]; then
    echo ""
    echo "═══════════════════════════════════════════"
    echo "  Deployment successful!"
    echo "═══════════════════════════════════════════"
else
    echo ""
    echo "WARNING: Some services failed to start. Check logs:"
    echo "  sudo journalctl -u stackalpha-api -n 50"
    echo "  sudo journalctl -u stackalpha-celery -n 50"
    echo "  sudo journalctl -u stackalpha-beat -n 50"
    exit 1
fi
