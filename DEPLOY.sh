#!/bin/bash
# ============================================================
# Script de déploiement production — Tojjar V5
# Référence : Artifact 08 — Rapport Migration Serveur
# Usage : ./DEPLOY.sh [--first-time]
# ============================================================

set -e
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

log()  { echo -e "${GREEN}[DEPLOY]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
err()  { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

FIRST_TIME=false
[[ "$1" == "--first-time" ]] && FIRST_TIME=true

log "=== Tojjar V5 — Déploiement Production ==="

# ── Vérifications préalables ─────────────────────────────────────────────
[ ! -f "backend/.env" ] && err "backend/.env manquant. Copier .env.example et configurer."
grep -q "CHANGE_ME\|CHANGE_TO_STRONG" backend/.env && err "Des variables .env ne sont pas configurées (CHANGE_ME détecté)."
grep -q "APP_DEBUG=true" backend/.env && warn "APP_DEBUG=true détecté — recommandé: false en production"

# ── Build frontend ────────────────────────────────────────────────────────
log "Build frontend..."
cd frontend
npm ci
npm install -D tailwindcss @tailwindcss/vite 2>/dev/null || true
npm install laravel-echo pusher-js 2>/dev/null || true
npm run build
cd ..
log "Frontend buildé → frontend/dist/"

# ── Docker ────────────────────────────────────────────────────────────────
log "Démarrage des services Docker..."
cd backend
docker compose up -d --build
sleep 5

# ── Laravel ───────────────────────────────────────────────────────────────
log "Migrations Laravel..."
docker compose exec app php artisan migrate --force

if [ "$FIRST_TIME" = true ]; then
    log "Seeders (premier déploiement uniquement)..."
    docker compose exec app php artisan db:seed --force
    docker compose exec app php artisan tojjar:seed-shipping
fi

log "Optimisation Laravel (cache config/routes/views)..."
docker compose exec app php artisan optimize
docker compose exec app php artisan storage:link
docker compose exec app php artisan queue:restart

cd ..

# ── Healthcheck ───────────────────────────────────────────────────────────
sleep 3
HEALTH=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8000/api/health)
if [ "$HEALTH" = "200" ]; then
    log "✅ Health check OK — Application démarrée avec succès"
else
    warn "Health check retourné $HEALTH — vérifier les logs: docker compose logs app"
fi

log "=== Déploiement terminé ==="
log "Frontend : frontend/dist/ (à servir via Nginx)"
log "API      : http://localhost:8000/api"
log "Health   : http://localhost:8000/api/health"
