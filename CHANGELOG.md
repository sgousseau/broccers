# Changelog — Broccers

## [0.9.0] — 2026-07-07 — Migration frameworks SG + CLI/TUI + cahier canon

### sg-packages (framework)
- **`sg_core` rendu pure-Dart** : retrait de la dép `flutter` inutile (0 import
  flutter dans `lib/`) → consommable par les binaires natifs et CLI/TUI. Ajout
  `path`. Portage depuis sg-ts des ports **horloge** (`SgClockPort`/`SgSystemClock`/
  `SgFixedClock`) et **identifiant** (`SgIdPort`/`SgUuidV7` UUID v7 triable/
  `SgFixedIdPort`). *(La comparaison sg-ts ↔ sg-packages a montré que le Dart est
  à parité ou en avance partout ailleurs.)*

### Câblage
- **sg-packages câblé en git dep + `pubspec_overrides.yaml` (symlink local dev)**.
  `dart pub get` vert sur tout le workspace, y compris br_web avec le vrai sg_ui.

### br_core
- **Result/SgFailure migrés vers `sg_core`** (Result partagé avec sg_ui ;
  `SgFailure` base étend `sg_core.SgFailure`, `cause` conservé). Horloge unifiée
  sur sg_core. Journal via **`sg_event_journal`** (entry + port + InMemory).

### br_server
- IDs en **UUID v7** (`SgUuidV7`) au lieu de `uuid.v4()`. Dép `uuid` retirée.
  Compile natif + boot + health vérifiés.

### br_cli — reconstruit sur **sg_cli**
- CLI command-first complet (façade passthrough `/api/command`) + **mode REPL** +
  help catégorisé. Nouvelle **TUI `br-tui`** (dashboard live pur Dart ANSI).

### br_web — intégration **sg_ui**
- sg_ui / sg_responsive / flutter_riverpod câblés (blocages historiques levés).
  Racine sur `ProviderScope` + `SgProviderLogger` ; `SgToast` délègue au vrai
  sg_ui. Conversion écran-par-écran des primitives → sg_ui : en cours.

### Docker & déploiement
- **Build hermétique** : `tools/docker-prep.sh` vendore la closure SG pure-Dart
  dans `.sgvendor/` (aucun git/SSH). Image `dart:stable` légère
  (`pubspec.docker.yaml` sans br_web) produisant **server + CLI + TUI**. Fix
  `libsqlite3.so` + perms `/app/data`. **Conteneur vérifié `healthy`**. Doc
  Tailscale Serve (norme sg-deploy) ajoutée.

### Cahier de test — sur le canon SG `sg_test_report` (consistance inter-projets)
- **Rapport produit par le canon** `sg_test_report` (builder → générateurs) au
  lieu du HTML maison : émet `docs/cahier-de-test.{html,json,xml}` (JUnit CI-ready),
  verdict via `summarizeReport`. Servi via `/docs/cahier`.
- **Coverage guard** (`COV-01`) : échoue si une commande du registre `help` n'est
  exercée par aucun cas — le cahier ne peut pas dériver du code.
- Canon complété côté sg-packages (producer `SgTestReportBuilder` + `renderJson`/
  `renderJUnit`/`summarizeReport` + statut `skipped`, portés de sg-ts).
- **Handoff inter-projets** : `sg-packages/packages/sg_test_report/HANDOFF.md`
  (standard Brox/Atelier/sg-ts/Cocorico) — un seul format de rapport partout.

### Cahier de test (méthode SG) — 100% en `dart test`, zéro script shell
- **Cahier E2E « 100% du monde » en `dart test`** :
  `packages/br_server/test/cahier_e2e_test.dart` boote le serveur **in-process**
  et exerce **toutes** les commandes command-first + routes REST + auth/RBAC, en
  chaînant l'état (jour type brasserie). **66 PASS / 3 SKIP (IA absente) / 0 KO.**
  Rapport `docs/cahier-de-test.{html,json}` servi via `/docs/cahier`.
- Harnais réutilisable `test/cahier/harness.dart` (transport + runner PASS/SKIP/
  FAIL + émetteur HTML/JSON).
- Quirk SQLite résolu **en Dart** (`applySqliteLinuxFallback`) — plus de
  `LD_LIBRARY_PATH` ni de symlink Docker (Dockerfile simplifié).
- +10 tests unitaires règles métier (`domain_rules_test.dart` : pauses légales FR,
  UUID v7 triable, hiérarchie failures).
- **Spec de méthode réutilisable** : `docs/specs/sg_cahier_de_test.md` (portable
  accopilot).
- Finding corrigé grâce au cahier : rate-limit d'auth → HTTP 429.

## [0.1.0-alpha] — 2026-05-30

### Added — SG Compliant skeleton v1
- Workspace Dart 3.8+ avec 4 packages : `br_core`, `br_server`, `br_web`, `br_cli`.
- Symlink `sg-packages` pour framework SG.
- Specs analyst : `architecture.md`, `rbac.md`, `menu_card_pdf.md`, `breaks_legal.md`.
- Schéma HTML présentable single-file `docs/schema.html`.
- README, CLAUDE.md (règles SG strictes), .gitignore, LICENSE.
- `br_core` : entities Sg* (Employee, Role, Shift, Break, MenuCard, MenuItem, Category, Allergen, ShoppingList, ShoppingItem, Supplier, Question). Ports (Repo, Pdf, Question, Auth). UseCases (ClockIn/Out, StartBreak/EndBreak, PublishMenuCard, ExportMenuCardPdf, AskQuestion).
- `br_server` : shelf REST + SQLite WAL + PIN auth + JWT + kiosk mode + adapter Claude + adapter PDF (package:pdf) + TestControlServer `/api/command`.
- `br_web` : Flutter Web PWA, Login PIN, écrans Personnel / Carte / Courses / Question (Material + TODO sg_ui MIGRATE v0.2).
- `br_cli` : `br auth|employee|shift|break|menu|shopping|ask|print`.

### Decisions
- Tailscale only par défaut (zéro cloud public).
- Audit pause droit du travail FR (alerte si pause < 20 min toutes les 6h continues).
- Carte versionnée + PDF tracé via Source/Derivation lineage.
- Auth 2 modes : personnel (JWT) + kiosk (PIN court tablette).

### Réutilisations Nono Cook
- `PinAuthService`, `ClaudeCliSynthesis`, `NcCommandRegistry`, `SqliteKitchenRepository`, Login PIN UI, LaunchAgent template.

### TODO v0.2
- Migrer Material → sg_ui (SgApp, SgCard, SgButton, SgSplitView, SgPanelHeader, SgFormDialog).
- Migrer args → sg_cli framework.
- Auto-génération courses depuis carte (deduction stock).
- Photos plats (upload + storage).
- Notifications iPhone PWA (push web).
- Refactor PinAuth en `sg_pin_auth` partagé entre Broccers + Nono Cook.
- Promotion `SgEventJournal` vers sg-packages (concept universel observability bienveillante).

### Phase B backlog (taux horaires + consommation staff)
- `SgHourlyRate` versionné par employé/rôle (changements tracés via journal).
- `SgStaffConsumption` (repas/boissons consommés par staff, lié optionnellement à un SgMenuItem).
- Reporting : « coût main d'œuvre du jour », « conso staff de la semaine ».

### Phase C backlog (caméras manager-only)
- `SgVisionCameraPort` (adapter futur RTSP / ESP32-S3 / SgWindowAgent).
- `SgFaceRecognitionPort` (probablement cluster Titan).
- `SgRoleObservation` (caméra observe X à position Y → comparé au rôle assigné, alerte douce au manager si écart).

### Phase D backlog (suggestions Claude — Seb 2026-05-31)
- **Briefing matinal** : Claude résume planning + tâches du jour au premier clock-in.
- **Pourboires** : champ tip sur SgShift + équilibrage pot/perso + reporting hebdo.
- **Heatmap occupation** : grille jour×heure colorée par rôle → repère pics / creux.
- **Anti-frustration** : alerte bienveillante manager si écart caméra↔rôle assigné.
- **Onboarding par rôle** : checklist auto par Claude pour nouveau staff.

## [0.2.0-alpha] — 2026-05-31 (en cours)

### Phase A — Multi-rôles dynamique + journal d'événements
- BREAKING : `SgEmployee.role` (single) → `SgEmployee.roles: Set<SgEmployeeRole>` + `defaultRole` + `weeklyDefault: Map<int, SgEmployeeRole>`.
- NEW : `SgShiftSegment` (un shift = N segments, chaque segment = rôle + startsAt + endsAt).
- NEW : `SgEventJournalEntry` (audit log universel — concept SG à promouvoir vers sg-packages).
- NEW UseCases : `ChangeRoleInShiftUseCase`, `SetWeeklyDefaultUseCase`, `SetEmployeeRolesUseCase`.
- UPDATED : `ClockInUseCase` résout le rôle (override → weekly[today] → defaultRole → failure) + crée premier segment + log event.
- UPDATED : `ClockOutUseCase` termine le segment actif + log.
- SQL migration : `employees.role` → `employees.roles_json` + `default_role` + `weekly_default_json`. Nouvelles tables `shift_segments` + `event_journal`.
- TestControlServer : `employee set-roles`, `employee set-weekly`, `shift change-role`, `shift segments`, `events list`.
- REST : `POST /api/employees/<id>/roles`, `POST /api/employees/<id>/weekly`, `POST /api/shifts/<id>/segments`, `GET /api/events`.
- UI : multi-Chips rôles + planning hebdo grid + journal manager.
- Philosophie : observability bienveillante (alertes manager only, formulation hypothétique).
