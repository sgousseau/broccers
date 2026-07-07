# Changelog — br_web

## [0.9.0] — 2026-07-07 — Intégration sg_ui
### Added
- **Golden widget tests GUI** (`test/cahier_gui_golden_test.dart`, headless via
  `flutter test`) : rendent les vrais widgets (SgListCard/SgEmptyState + thème
  BrocBrand) à partir de données domaine `SgEmployee`, **vérifient la lecture des
  composants** (`find.text('Marie Cook')`, `'Cuisinier, Serveur'`) et capturent
  une preuve visuelle (`matchesGoldenFile` → `test/goldens/*.png`). `loadAppFonts`
  (golden_toolkit) pour des goldens lisibles en CI. Surface GUI du cahier.
### Changed
- **sg_ui / sg_responsive / flutter_riverpod câblés** dans br_web (les blocages
  historiques sont levés : `sg_core` est pure-Dart et les membres du workspace
  `sg-packages` sont consommables via git dep + override symlink).
- **Racine de l'app sur Riverpod** : `ProviderScope` + `SgProviderLogger`
  (observability sg_ui des providers).
- **`SgToast` délègue au vrai `sg_ui.SgToast`** (toast overlay stylé) ; l'API
  publique du wrapper (`kind`) est conservée — aucun changement de call site.
### Notes
- Le shim `br_sg.dart` (widgets brandés Material) reste en place ; la conversion
  écran par écran des primitives Material → widgets sg_ui et le passage des
  écrans à `Result`/`SgAsyncResultBuilder` sont la suite planifiée.

## [0.6.0] — 2026-06-01 — Phase F
### Added
- 3 nouveaux onglets dans la NavigationBar : 🗑️ Pertes, 📱 Tables, ⚙️ Paramètres (manager-only).
- `SettingsScreen` : édition typée par catégorie (margins, breaksLegal, costs, voice), badges « défaut » vs valeur modifiée, dialogs adaptés (int/double/enum/bool), toute modif audit-loggée.
- `WasteScreen` : récap 7j (total €, breakdown par raison + par jour), historique 50 dernières pertes, dialog `_DeclareWasteDialog` avec auto-estimation valeur.
- `TablesScreen` : CRUD tables avec QR code (via `api.qrserver.com` pour rendu, fallback texte si offline), bouton Régénérer (invalide ancien QR), Désactiver.
- Mode 86 inline dans onglet Carte : bouton `🚫 Rupture` sur cartes publiées → bottom sheet avec switch par item + dialog raison obligatoire si désactivation.
- API client : ajout `put()` et `delete()` HTTP methods.

## [0.1.0] — 2026-05-30
### Added
- Flutter Web app entry `lib/main.dart`.
- Login PIN + écrans : Personnel (employés + shifts + clock-in/out + pauses), Carte (liste + sample + publish + PDF), Courses (lists + items + check), Question (chat Claude).
- API client HTTP + PDF download.
- PWA manifest + index.html iPhone home screen ready.

### MIGRATE LATER (v0.2)
- Migrer Material → `sg_ui` (SgApp, SgSplitView, SgPanelHeader, etc.).
- Mode kiosk (tablette cuisine) avec sélecteur staff + PIN court.
- Riverpod pour state management.
- Drag-drop édition carte.
