# Tojjar Marketing Intelligence — Guide Complet

Module IA integre au backend Laravel permettant la generation de rapports marche,
l'analyse CRM, le tracking UX, et l'envoi automatique de digests marketing aux acheteurs.

---

## Architecture du module

```
Marketing Intelligence
├── Backend (Laravel)
│   ├── Services/
│   │   ├── MarketIntelligenceService.php  — Coeur : IA (Claude), CRM, UX
│   │   └── MarketingEmailService.php      — Emails HTML automatiques (Brevo)
│   ├── Jobs/
│   │   ├── GenerateMarketReportJob.php    — Generation rapport via Claude AI
│   │   ├── BuildCrmSnapshotJob.php        — Snapshot CRM periodique
│   │   ├── BuildUxSnapshotJob.php         — Snapshot UX periodique
│   │   └── SendMarketingDigestJob.php     — Envoi digest email
│   ├── Commands/
│   │   ├── SendMarketingDigestCommand.php
│   │   ├── GenerateMarketReportsCommand.php
│   │   └── BuildAnalyticsSnapshotsCommand.php
│   ├── Controllers/
│   │   ├── MarketIntelligenceController.php  — Endpoints buyer
│   │   └── AdminMarketingController.php      — Endpoints admin
│   └── Models/
│       ├── MarketReport, CompetitorAnalysis, AiStrategy
│       ├── MarketingEmail, MarketingConfig, WorkflowLog
│       └── CrmSnapshot, UxEvent, UxSnapshot
├── Frontend (React)
│   ├── pages/buyer/Intelligence.jsx    — Dashboard Intelligence buyer
│   ├── pages/admin/Marketing.jsx       — Dashboard Marketing admin
│   └── services/uxTracker.js           — Tracking automatique des evenements UX
└── n8n Workflows (voir n8n-workflows/)
    ├── 12_market_report_generated.json  — Notification rapport genere
    ├── 13_marketing_weekly_digest.json  — Digest hebdomadaire
    ├── 14_competitor_alert.json         — Alerte prix concurrent
    └── 15_crm_analytics_report.json     — Rapport CRM mensuel
```

---

## Installation

### 1. Migrations et seeder

```bash
php artisan migrate
php artisan db:seed --class=MarketingConfigSeeder
```

### 2. Variables d'environnement (.env)

```env
# Claude AI — generation des rapports et strategies
ANTHROPIC_API_KEY=sk-ant-...

# Brevo — envoi des emails marketing
BREVO_API_KEY=xkeysib-...

# n8n — webhooks automation
N8N_WEBHOOK_URL=https://n8n.tojjar.tn
N8N_API_KEY=your-n8n-api-key
N8N_TOJJAR_ADMIN_TOKEN=token-secret-pour-n8n

# URL frontend (inclus dans les liens emails)
APP_FRONTEND_URL=https://tojjar.tn

# Queues (obligatoire)
QUEUE_CONNECTION=redis
REDIS_HOST=127.0.0.1
REDIS_PORT=6379
```

### 3. Demarrer les workers queue

```bash
# Worker marketing — generation rapports + envoi emails
php artisan queue:work redis --queue=marketing --tries=3 --sleep=3

# Worker analytics — snapshots CRM/UX
php artisan queue:work redis --queue=analytics --tries=2 --sleep=5

# Ou les deux dans un seul worker (production)
php artisan queue:work redis --queue=marketing,analytics,default --tries=3 --max-jobs=500
```

### 4. Activer le scheduler

```bash
# Ajouter au crontab du VPS :
* * * * * cd /var/www/tojjar/backend && php artisan schedule:run >> /dev/null 2>&1
```

### 5. Configurer n8n

- Importer les workflows 11 a 15 depuis le dossier `n8n-workflows/`
- Configurer les credentials Brevo et WhatsApp dans n8n
- Definir `TOJJAR_API_URL` et `TOJJAR_ADMIN_TOKEN` dans les variables n8n

---

## Frequence automatique des emails

Par defaut : **3 fois par semaine** (lundi, mercredi, vendredi a 08h00)

Modifiable depuis l'interface admin :
- Dashboard Admin → Marketing Intelligence → Automatisation → Frequence emails
- Ou via Tinker : `App\Models\MarketingConfig::set('email_frequency', 'daily')`

Valeurs acceptees : `daily`, `3_per_week` (defaut), `weekly`

---

## API — Endpoints disponibles

### Buyer (token requis, role BUYER)

| Methode | Endpoint                              | Description                      |
|---------|---------------------------------------|----------------------------------|
| GET     | `/api/intelligence/reports`           | Liste de mes rapports            |
| POST    | `/api/intelligence/reports/generate`  | Generer un rapport IA            |
| GET     | `/api/intelligence/reports/{id}`      | Detail d'un rapport              |
| GET     | `/api/intelligence/strategies`        | Strategies IA personnalisees     |
| GET     | `/api/intelligence/crm`               | Dashboard CRM (period=MONTHLY)   |
| GET     | `/api/intelligence/ux`                | Dashboard UX (period=WEEKLY)     |
| POST    | `/api/intelligence/ux/track`          | Enregistrer un evenement UX      |
| POST    | `/api/intelligence/digest/send`       | Recevoir le digest maintenant    |

### Admin (role ADMIN)

| Methode   | Endpoint                                | Description                      |
|-----------|-----------------------------------------|----------------------------------|
| GET       | `/api/admin/marketing/dashboard`        | Vue globale marketing            |
| GET       | `/api/admin/marketing/emails`           | Historique emails envoyes        |
| GET       | `/api/admin/marketing/reports`          | Historique rapports generes      |
| GET       | `/api/admin/marketing/workflows`        | Logs workflows n8n               |
| GET / PUT | `/api/admin/marketing/config`           | Lire / modifier la configuration |
| POST      | `/api/admin/marketing/trigger/digest`   | Declencher le digest maintenant  |
| POST      | `/api/admin/marketing/trigger/reports`  | Declencher la generation rapports|
| GET       | `/api/admin/marketing/crm`              | Vue CRM globale (tous buyers)    |
| GET       | `/api/admin/marketing/ux`               | Vue UX globale (tous buyers)     |

---

## Commandes Artisan

```bash
# Envoyer le digest maintenant (tous les buyers actifs)
php artisan marketing:send-digest

# Generer des rapports pour tous les buyers
php artisan marketing:generate-reports

# Generer un rapport pour un buyer specifique
php artisan marketing:generate-reports --buyer=UUID --sector="Commerce Tunisie"

# Construire les snapshots CRM/UX
php artisan marketing:build-snapshots --type=DAILY
php artisan marketing:build-snapshots --type=WEEKLY
php artisan marketing:build-snapshots --type=MONTHLY
```

---

## Exclusion de la categorie Telephonie

La categorie Telephonie est exclue du programme de fidelite (points, bonus, roue, parrainage).
Configurable dans `config/gamification.php` → cle `excluded_categories`.

---

## Systeme de fidelite VIP — Rappel

| Tier     | Points requis       | Avantage principal           |
|----------|---------------------|------------------------------|
| Bronze   | 0 – 10 000          | Acces plateforme standard    |
| Silver   | 10 001 – 30 000     | Livraison gratuite incluse   |
| Gold     | 30 001 – 70 000     | Prix negocies + priorite SAV |
| Platinum | 70 001+             | Gestionnaire dedie + offres exclusives |

1 point = 0,500 millime TND
