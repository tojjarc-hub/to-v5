# 🔍 RAPPORT D'AUDIT — Tojjar v5 FINAL PRODUCTION FIXED
> Généré le 30/05/2026 | Ingénieur : Audit complet avant modifications

---

## 1. STRUCTURE DU PROJET

```
tojjar-fixed/
├── backend/          Laravel 11 (API REST · Sanctum · UUID)
│   ├── app/
│   │   ├── Models/        46 modèles ✅
│   │   ├── Services/      19 services ✅
│   │   ├── Http/Controllers/Api/   27 controllers ✅
│   │   ├── Http/Middleware/        3 middlewares ⚠️
│   │   └── Console/Commands/       7 commandes
│   ├── database/migrations/        19 migrations
│   ├── routes/api.php              ~320 lignes
│   └── bootstrap/app.php           Laravel 11 style ✅
├── frontend/         React + Vite
│   ├── src/pages/    buyer/ seller/ admin/ public/ auth/
│   └── src/services/api.js         9700 octets
└── n8n-workflows/    15 workflows JSON
```

---

## 2. MODULES EXISTANTS — ÉTAT

| Module | État | Notes |
|--------|------|-------|
| Auth (register/login/logout) | ✅ COMPLET | Sanctum + rôles BUYER/SELLER/ADMIN |
| Gamification (points, badges, missions) | ✅ COMPLET | LoyaltyService, BadgeService |
| Lucky Wheel | ✅ COMPLET | WheelEligibility + rate-limit |
| Leaderboard | ✅ COMPLET | Scheduler quotidien |
| Référral | ✅ COMPLET | ReferralService |
| Chat (AI + P2P) | ✅ COMPLET | ClaudeAIService intégré |
| Produits / Catégories | ✅ COMPLET | price_tiers, variants, softDelete |
| Devis (Quotes) | ✅ COMPLET | |
| Tickets SAV | ✅ COMPLET | |
| Livraison | ✅ PARTIEL | DeliveryController existe, pas de scheduler auto-48h |
| Avis produits (Reviews) | ⚠️ PARTIEL | ReviewService/Controller OK, **table `reviews` manque `product_id` seller_rating, `auto_deliver_at`** |
| Paiements Konnect | ✅ COMPLET | Webhook sans auth ✅ |
| Wallet / Escrow | ✅ COMPLET | WalletService |
| Anti-fraude | ✅ COMPLET | AntiFraudService + FraudLog |
| Marketing Intelligence | ✅ COMPLET | MarketIntelligenceService |
| Marketing Email (Digest) | ✅ COMPLET | MarketingEmailService |
| Anniversaires | ✅ COMPLET | BirthdayService |
| **Commission vendeur** | ❌ MANQUANT | Aucun modèle, service, migration |
| **Bonus points (>400DT / paiement en ligne)** | ❌ MANQUANT | Aucun service ni hook |
| **Modification commande par vendeur** | ❌ MANQUANT | Pas de log, pas d'endpoint |
| **Feedback plateforme** | ❌ MANQUANT | Pas de modèle ni controller |
| **Livraison automatique 48h** | ❌ MANQUANT | Pas de scheduler, pas de colonne `auto_deliver_at` |
| **Isolation prix fournisseur** | ⚠️ PARTIEL | `HidePricesFromGuests` masque guests, **pas de middleware SELLER→SELLER** |
| **Email stats hebdomadaire** | ⚠️ PARTIEL | MarketingEmailService existe mais sans logique région/recommandation |
| **PDF mobile-responsive** | ❌ MANQUANT | Aucune vue Blade PDF dans le projet |

---

## 3. APIs FONCTIONNELLES / NON FONCTIONNELLES

### ✅ Fonctionnelles
- `POST /api/auth/register|login|logout`
- `GET|POST /api/seller/products`
- `GET /api/products`, `GET /api/products/{id}`
- `GET /api/categories`
- `GET|PUT /api/seller/orders`, `PUT /api/seller/orders/{id}/status`
- `GET /api/buyer/orders`
- `GET|POST /api/gamification/*`
- `POST /api/payments/initiate`, `POST /api/payments/webhook`
- `GET|POST /api/chat/*`
- `GET|POST /api/quotes`
- `GET|POST /api/products/{id}/reviews`

### ❌ Non fonctionnelles / Manquantes
- `POST /api/seller/orders/{id}/modify` → **N'existe pas**
- `GET|POST /api/commissions` → **N'existe pas**
- `POST /api/platform-feedback` → **N'existe pas**
- `GET /api/admin/commissions` → **N'existe pas**
- `GET /api/seller/products` → **Expose `price` des autres vendeurs via `GET /api/products`** (isolation manquante)

---

## 4. RELATIONS BASE DE DONNÉES MANQUANTES / INCORRECTES

| Problème | Impact |
|----------|--------|
| Table `reviews` : pas de colonne `product_id` dans la migration `000010` | Le `ReviewController` référence `ProductReview` qui utilise `product_id` → **erreur SQL si migration pas re-jouée** |
| Table `orders` : pas de `auto_deliver_at`, `modified_by`, `modification_log` | Livraison 48h impossible, logs manquants |
| Aucune table `commissions` | Système de commission impossible |
| Aucune table `platform_feedbacks` | Feedback impossible |
| Aucune table `order_items` dans la migration initiale | `Order` n'a pas de relation `items()` dans le modèle |
| `PLATFORM_COMMISSION_RATE=0.0007` dans `.env.example` au lieu de `0.07` | **Bug de valeur : 0.07% au lieu de 7%** |

---

## 5. PROBLÈMES DE SÉCURITÉ

| Sévérité | Problème | Localisation |
|----------|----------|--------------|
| 🔴 CRITIQUE | **Un vendeur peut voir le prix des autres vendeurs** via `GET /api/products` — `priceTiers` inclus dans la réponse publique sans filtrage fournisseur | `ProductController::index()` |
| 🔴 CRITIQUE | `GET /api/products/{id}` renvoie `seller` complet (avec `tax_id` via eager load sans restriction) | `ProductController::show()` |
| 🟡 MOYEN | `HidePricesFromGuests` masque les prix guests mais **aucun middleware SELLER ne cache les prix des concurrents** | `bootstrap/app.php` |
| 🟡 MOYEN | `sellerIndex` filtre par `seller_profile_id` ✅ mais `sellerProfile` peut être null → risque NullPointerException non protégé | `ProductController::sellerIndex()` |
| 🟡 MOYEN | `PLATFORM_COMMISSION_RATE=0.0007` → taux de commission à 0.07% au lieu de 7% | `.env.example` |
| 🟢 FAIBLE | Pas de validation du format UUID sur `product_id` dans `ReviewController::store()` | `ReviewController` |

---

## 6. BUGS DÉTECTÉS ET LEUR IMPACT

| # | Bug | Fichier | Impact |
|---|-----|---------|--------|
| B1 | Table `reviews` sans `product_id` dans migration `000010` — le modèle `ProductReview` l'utilise | migration 000010 | **FATAL** : `SQLSTATE[42S22] Column not found` |
| B2 | `PLATFORM_COMMISSION_RATE=0.0007` → mauvais taux | `.env.example` | Commission calculée à 0.07% |
| B3 | `Order::fillable` ne contient pas `reference`, `channel`, `shipping_cost` etc. ajoutés dans migration v5 | `Order.php` | Mass assignment silently ignored |
| B4 | `SellerProfile::$fillable` ne contient pas `phone`, `bank_rib`, `commission_rate` | `SellerProfile.php` | Données commission non persistables |
| B5 | `sellerProfile` peut être `null` dans `ProductController::sellerIndex()` — pas de guard | `ProductController.php` | NullPointerException non catchée |
| B6 | `GamificationControllers.php` (avec 's') existe en doublon de `GamificationController.php` | Controllers/ | Confusion namespace, dead code |
| B7 | `Order` n'a pas de relation `items()` déclarée dans le modèle | `Order.php` | Impossible de récupérer les lignes de commande |

---

## 7. RÉSUMÉ PRIORITÉS D'INTERVENTION

```
PRIORITÉ 1 (Bloquant production)
  → B1 : Fix migration reviews (ajouter product_id)
  → B3/B4 : Fix fillable Order + SellerProfile
  → B5 : Guard null sellerProfile

PRIORITÉ 2 (Sécurité)
  → Isolation prix vendeur (middleware SupplierPriceIsolation)

PRIORITÉ 3 (Fonctionnalités manquantes)
  → Commission (migration + modèle + service + controller)
  → Bonus points (BonusPointsService + hook OrderObserver)
  → Livraison automatique 48h (colonne + scheduler)
  → Modification commande vendeur (OrderModificationLog + endpoint)
  → Feedback plateforme (modèle + controller + routes)
  → PDF mobile (vues Blade DomPDF)
  → Email stats hebdomadaire (StatisticsEmailService)
```

---

## 8. FICHIERS À CRÉER (nouveaux)

1. `database/migrations/2026_05_30_000001_tojjar_v5_new_features.php`
2. `app/Models/Commission.php`
3. `app/Models/PlatformFeedback.php`
4. `app/Models/OrderModificationLog.php`
5. `app/Services/CommissionService.php`
6. `app/Services/BonusPointsService.php`
7. `app/Services/StatisticsEmailService.php`
8. `app/Jobs/NotifyOrderModification.php`
9. `app/Jobs/NotifyCommissionExpiry.php`
10. `app/Jobs/AutoDeliverOrders.php`
11. `app/Http/Controllers/Api/CommissionController.php`
12. `app/Http/Controllers/Api/PlatformFeedbackController.php`
13. `app/Http/Middleware/SupplierPriceIsolation.php`
14. `routes/api_v5_additions.php`
15. `resources/views/pdf/base.blade.php`
16. `resources/views/pdf/invoice.blade.php`

## 9. FICHIERS À MODIFIER

1. `app/Models/Order.php` → ajouter fillable + relations
2. `app/Models/SellerProfile.php` → ajouter fillable commission
3. `app/Http/Controllers/Api/ProductController.php` → isolation prix
4. `app/Http/Controllers/Api/SellerController.php` → modify order endpoint
5. `app/Console/Kernel.php` → ajouter schedulers
6. `bootstrap/app.php` → enregistrer nouveau middleware
7. `routes/api.php` → inclure api_v5_additions.php
8. `frontend/src/services/api.js` → nouveaux endpoints
