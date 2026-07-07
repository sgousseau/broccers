# Changelog — br_server

## [Unreleased] — 2026-07-07 — Migration SG frameworks
### Changed
- **Génération d'IDs via `SgUuidV7`** (port `SgIdPort` de `sg_core`, réexporté par
  br_core) au lieu de `uuid.v4()`. Les IDs (`sh-`, `seg-`, `evt-`, `card-`, `emp-`…)
  sont désormais des **UUID v7** triables par timestamp — idéaux pour les clés
  d'événements et la pagination du journal. Dépendance `uuid` retirée.
- Aucune dép `sg_*` directe : les types SG transitent par `br_core`.
- Compile natif (`dart compile exe`) et boot vérifiés OK après passage de
  `sg_core` en pure-Dart (aucune régression de la contrainte serveur natif).
### Fixed
- **Rate-limit d'auth → HTTP 429** (au lieu de 401, indiscernable d'un mauvais
  PIN). Via `SgBrocRateLimitFailure`. Finding remonté par le cahier de test.
### Added
- Route `/docs/cahier` servant le rapport du cahier de test E2E.
- **`applySqliteLinuxFallback()`** (`src/sqlite_open.dart`) : le serveur charge
  SQLite via un override Dart (`libsqlite3.so` → `.so.0`). Supprime le besoin de
  symlink Docker / `LD_LIBRARY_PATH`. Appelé au démarrage.
- `BrServerBuilder.start` : paramètres optionnels `pinBcryptHash`/`jwtSecret`
  pour injecter les secrets (tests in-process) sans variables d'environnement.
- **Cahier de test E2E en `dart test`** (`test/cahier_e2e_test.dart` +
  `test/cahier/harness.dart`) : boote le serveur in-process et exerce 100% des
  commandes + REST + auth/RBAC. Aucun script shell. Rapport produit par le canon
  **`sg_test_report`** (HTML/JSON/JUnit) + **coverage guard** contre le registre.

## [0.6.0] — 2026-06-01 — Phase F
### Added
- Migrations SQLite : tables `settings`, `ingredients`, `recipe_ingredients`, `food_waste`, `broc_tables` + colonne `menu_items.unavailable_reason`.
- Repo impl : 18 méthodes pour CRUD settings/ingredients/recipe_ingredients/food_waste/tables.
- 16 nouvelles routes HTTP : `/api/settings`, `/api/ingredients`, `/api/recipes/<id>/ingredients`, `/api/menu/items/<id>/cost`, `/api/waste`, `/api/waste/summary`, `/api/menu/items/<id>/availability`, `/api/tables`, `/api/tables/<id>/rotate-secret`, `/api/tables/<id>/deactivate`.
- 2 routes PUBLIQUES (zéro auth) : `GET /menu/<id>/<secret>` (HTML responsive) + `GET /api/public/menu/<id>/<secret>` (JSON), gardées par `qrSecret` unique.
- HTML public auto-généré aux couleurs Broc (CAFÉ brand) avec items barrés si en rupture.
- Fix : `updateMenuCard` persiste maintenant les modifs sur les items (nom, prix, disponibilité, raison de rupture).

## [0.1.0] — 2026-05-30
### Added
- Dart shelf server `bin/server.dart` (port 8444 par défaut, distinct de Nono Cook 8443).
- SQLite WAL adapter `SqliteBrocRepository` (impl complète de `SgBrocRepositoryPort`).
- PIN auth service (bcrypt + rate-limit + JWT HS256 24h) — copié/adapté de nono-cook.
- PDF renderer `PdfDartMenuRenderer` via package `pdf` (layout A4 imprimable).
- Claude question adapter `ClaudeCliQuestion` via subprocess `claude -p`.
- REST API : auth/pin, employees, shifts (clock-in/out), breaks (start/end), menu/cards (CRUD + publish + PDF download), shopping (lists/items + check), questions (ask + list).
- TestControlServer `/api/command` (réutilise pattern nc).
- CORS Tailscale whitelist.

### TODO v0.2
- Splitter SgBrocRepositoryPort en Query/Command (ISP).
- Refactor PinAuth en package `sg_pin_auth` partagé.
- Cron checkLegalCompliance (alertes pauses droit du travail).
- Sink Apple Reminders / Notion pour push tâches manager.
