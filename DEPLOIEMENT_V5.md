# ✅ CHECKLIST DÉPLOIEMENT OVH — Tojjar v5 New Features
> Mise à jour : 30/05/2026 | Cible : OVH Mutualisé / VPS SSD

---

## PRÉ-REQUIS : Lire avant toute opération

> ⚠️ **RÈGLE D'OR** : Toujours faire un backup complet DB + fichiers avant chaque étape.
> Sur OVH mutualisé : Manager > Bases de données > Export.

---

## PHASE 1 — FICHIERS À DÉPLOYER

### Backend (`/home/tojjar/backend/`)

| Fichier | Action | Risque |
|---------|--------|--------|
| `database/migrations/2026_05_30_000001_tojjar_v5_new_features.php` | Copier | Aucun — ajouts seulement |
| `app/Models/Commission.php` | Créer | Aucun |
| `app/Models/PlatformFeedback.php` | Créer | Aucun |
| `app/Models/OrderModificationLog.php` | Créer | Aucun |
| `app/Models/OrderItem.php` | Créer | Aucun |
| `app/Models/Order.php` | **Remplacer** | Vérifier fillable avant |
| `app/Services/CommissionService.php` | Créer | Aucun |
| `app/Services/BonusPointsService.php` | Créer | Aucun |
| `app/Services/StatisticsEmailService.php` | Créer | Aucun |
| `app/Jobs/NotifyCommissionExpiry.php` | Créer | Aucun |
| `app/Jobs/NotifyOrderModification.php` | Créer | Aucun |
| `app/Jobs/AutoDeliverOrders.php` | Créer | Aucun |
| `app/Http/Controllers/Api/CommissionController.php` | Créer | Aucun |
| `app/Http/Controllers/Api/PlatformFeedbackController.php` | Créer | Aucun |
| `app/Http/Controllers/Api/ProductController.php` | **Remplacer** | Tester après |
| `app/Http/Controllers/Api/SellerController.php` | **Remplacer** | Tester après |
| `app/Http/Middleware/SupplierPriceIsolation.php` | Créer | Aucun |
| `app/Console/Kernel.php` | **Remplacer** | Vérifier cron après |
| `app/Console/Commands/CheckCommissionExpiryCommand.php` | Créer | Aucun |
| `app/Console/Commands/SendWeeklyStatsCommand.php` | Créer | Aucun |
| `app/Observers/OrderObserver.php` | **Remplacer** | Critique — tester en staging |
| `app/Providers/AppServiceProvider.php` | **Modifier** | Ajouter 3 singletons |
| `bootstrap/app.php` | **Modifier** | Ajouter alias middleware |
| `routes/api.php` | **Modifier** | Ajouter 1 ligne include à la fin |
| `routes/api_v5_additions.php` | Créer | Aucun |
| `resources/views/pdf/base.blade.php` | Créer | Créer dossier pdf/ avant |
| `resources/views/pdf/invoice.blade.php` | Créer | Aucun |

### Frontend (`/home/tojjar/frontend/src/services/`)

| Fichier | Action |
|---------|--------|
| `api.js` | **Remplacer** par le fichier `12_frontend_api_js.js` |

---

## PHASE 2 — COMMANDES À EXÉCUTER

### Sur le serveur (SSH ou terminal OVH)

```bash
# 1. Entrer dans le répertoire backend
cd /home/tojjar/backend

# 2. BACKUP BASE DE DONNÉES (OBLIGATOIRE)
mysqldump -u tojjar_user -p tojjar_db > backup_before_v5_$(date +%Y%m%d_%H%M).sql

# 3. Vider le cache de config (AVANT migration)
php artisan config:clear
php artisan cache:clear
php artisan route:clear

# 4. Passer en mode maintenance
php artisan down --message="Mise à jour en cours" --retry=60

# 5. Déployer les fichiers (via FTP ou git pull)
git pull origin main   # ou upload via FTP

# 6. Installer les dépendances si composer.json modifié
composer install --no-dev --optimize-autoloader

# 7. MIGRATION — vérifier d'abord
php artisan migrate:status
php artisan migrate --pretend   # Dry-run → vérifier les requêtes SQL

# 8. Exécuter la migration
php artisan migrate --force

# 9. Vérifier que les tables ont été créées
php artisan tinker --execute="
  \$tables = ['commissions', 'platform_feedbacks', 'order_modification_logs', 'order_items'];
  foreach(\$tables as \$t) { echo \$t . ': ' . (Schema::hasTable(\$t) ? 'OK' : 'MANQUANTE') . PHP_EOL; }
"

# 10. Reconstruire le cache optimisé
php artisan config:cache
php artisan route:cache
php artisan view:cache

# 11. Rebuild frontend
cd /home/tojjar/frontend
npm run build

# 12. Sortir du mode maintenance
php artisan up
```

---

## PHASE 3 — CONFIGURATION CRON OVH

> Sur OVH mutualisé : **Manager > Hébergements > Tâches planifiées (CRON)**

Ajouter ou vérifier cette tâche unique :

| Champ | Valeur |
|-------|--------|
| Commande | `php /home/tojjar/backend/artisan schedule:run` |
| Fréquence | Chaque minute (`* * * * *`) |
| Email rapport | admin@tojjar.tn |

> ⚠️ Sur OVH mutualisé, la fréquence minimale est souvent **1 heure**.
> Dans ce cas, configurer manuellement les tâches individuelles :

```
# Livraison automatique 48h (toutes les heures)
0 * * * *   php /home/tojjar/backend/artisan queue:work --stop-when-empty

# Commission expiry check (quotidien 07h)
0 7 * * *   php /home/tojjar/backend/artisan tojjar:check-commission-expiry

# Stats email hebdo (lundi 09h)
0 9 * * 1   php /home/tojjar/backend/artisan tojjar:send-weekly-stats

# Leaderboard (quotidien 02h — existant)
0 2 * * *   php /home/tojjar/backend/artisan leaderboard:generate
```

---

## PHASE 4 — VARIABLES D'ENVIRONNEMENT

Ajouter/vérifier dans `.env` :

```env
# FIX B2 : Corriger le taux de commission (0.07 = 7%, PAS 0.0007)
PLATFORM_COMMISSION_RATE=0.0700

# Admin email pour notifications commission expirée
ADMIN_EMAIL=admin@tojjar.tn

# DomPDF pour les PDFs
DOMPDF_ENABLED=true
```

---

## PHASE 5 — INSTALLATION DOMPDF (si non installé)

```bash
cd /home/tojjar/backend
composer require barryvdh/laravel-dompdf --no-dev

# Publier la config
php artisan vendor:publish --provider="Barryvdh\DomPDF\ServiceProvider"
```

Configurer `config/dompdf.php` :

```php
'options' => [
    'font_dir'              => storage_path('fonts/'),
    'font_cache'            => storage_path('fonts/'),
    'chroot'                => realpath(base_path()),
    'enable_remote'         => false,
    'default_font'          => 'dejavu sans',
    'dpi'                   => 120,
    'enable_font_subsetting'=> false,
    'pdf_backend'           => 'CPDF',
    'default_media_type'    => 'screen',
    'default_paper_size'    => 'a4',
    'default_paper_orientation' => 'portrait',
    'enable_php'            => false,
    'enable_javascript'     => false,
    'enable_html5parser'    => true,
    'enable_css_float'      => true,
],
```

---

## PHASE 6 — TESTS POST-DÉPLOIEMENT

### Tests fonctionnels prioritaires

```bash
# 1. Vérifier que les routes v5 sont enregistrées
php artisan route:list | grep -E "commission|feedback|modify|v5"

# 2. Test isolation prix vendeur
curl -X GET https://tojjar.tn/api/products \
  -H "Authorization: Bearer {SELLER_TOKEN}" \
  | jq '.data[0].price'   # Doit être null si produit d'un concurrent

# 3. Test commission API
curl -X GET https://tojjar.tn/api/seller/commission \
  -H "Authorization: Bearer {SELLER_TOKEN}"

# 4. Test feedback soumission
curl -X POST https://tojjar.tn/api/feedback \
  -H "Content-Type: application/json" \
  -d '{"rating":5,"comment":"Super plateforme","category":"UX"}'

# 5. Test scheduler (dry-run)
php artisan schedule:list
```

### Tests manuels UI

- [ ] Vendeur A ne voit pas le prix du produit du Vendeur B
- [ ] Vendeur peut modifier une commande PENDING → notification buyer reçue
- [ ] Admin peut activer une commission pour un vendeur
- [ ] Admin peut changer le taux d'une commission
- [ ] Feedback soumis apparaît dans le dashboard admin
- [ ] PDF facture s'affiche correctement sur mobile
- [ ] Commande CONFIRMED → auto_deliver_at = now + 48h dans la DB

---

## RISQUES TECHNIQUES ET MITIGATION

| Risque | Probabilité | Impact | Mitigation |
|--------|-------------|--------|------------|
| Migration échoue (contrainte FK) | Faible | Élevé | Backup obligatoire + `migrate --pretend` avant |
| OrderObserver crash → commandes non traitées | Faible | Élevé | try/catch dans chaque handler + Log::error |
| SupplierPriceIsolation masque ses propres prix | Faible | Moyen | Vérification `$ownSellerProfileId` dans middleware |
| Jobs en queue échouent (Redis indisponible) | Moyen | Faible | Fallback `QUEUE_CONNECTION=sync` en env mutualisé |
| DomPDF lent sur grands PDFs | Moyen | Faible | Cache PDFs générés + timeout 60s |
| PLATFORM_COMMISSION_RATE mal configuré | Faible | Élevé | Valider `0.0700` dans `.env` — PAS `0.0007` |
| BonusPoints crédités 2x si observer déclenché 2x | Faible | Moyen | Guard `bonus_points_granted` dans la colonne orders |

### Plan de rollback

```bash
# En cas d'urgence
php artisan migrate:rollback --step=1  # Annule la dernière migration
php artisan cache:clear
php artisan up
```

---

## RECOMMANDATIONS FUTURES

1. **Tests automatisés** : Ajouter des Feature Tests pour Commission, Feedback, OrderModification avant chaque release.
2. **Queue Redis** : Migrer vers un VPS avec Redis pour fiabiliser les Jobs async (notifications, emails).
3. **PDF caching** : Mettre en cache les PDFs factures générés (Storage::disk) pour éviter la génération répétée.
4. **Commission dashboard** : Créer une page React `admin/commissions` utilisant `adminApi.commissions()`.
5. **Feedback widget** : Intégrer un bouton flottant "Donner votre avis" sur toutes les pages frontend appelant `feedbackApi.submit()`.
6. **Téléphonie detection** : Enrichir la détection `isTelephonie()` avec une table `commission_category_rules` pour plus de flexibilité.
7. **Webhooks n8n** : Ajouter un workflow n8n `16_commission_expiry.json` pour notifier sur Slack/WhatsApp admin en temps réel.

---

## RÉCAPITULATIF ARTIFACTS LIVRÉS

| # | Fichier | Type |
|---|---------|------|
| 01 | `01_AUDIT_RAPPORT.md` | Rapport |
| 02 | `02_migration_v5_new_features.php` | Migration SQL |
| 03a | `03a_Commission_model.php` | Model |
| 03b | `03b_PlatformFeedback_OrderModLog_models.php` | Models |
| 04a | `04a_CommissionService.php` | Service |
| 04b | `04b_BonusPointsService_StatisticsEmailService.php` | Services |
| 05 | `05_Jobs_Notify_AutoDeliver.php` | Jobs (3) |
| 06 | `06_CommissionController_FeedbackController.php` | Controllers |
| 07 | `07_SupplierPriceIsolation_ProductController.php` | Middleware + Controller |
| 08 | `08_SellerController_OrderModel.php` | Controller + Model |
| 09 | `09_routes_api_v5_additions.php` | Routes |
| 10 | `10_pdf_base_invoice_blade.php` | Vues Blade PDF |
| 11 | `11_Kernel_scheduler.php` | Scheduler |
| 12 | `12_frontend_api_js.js` | Frontend api.js |
| 13 | `13_bootstrap_app_OrderItem_AppServiceProvider.php` | Config + Model |
| 14 | `14_Commands_CheckCommission_SendStats_OrderObserver.php` | Commands + Observer |
| 15 | `15_CHECKLIST_DEPLOIEMENT_OVH.md` | Checklist |
