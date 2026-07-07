# Changelog — br_cli

## [0.9.0] — 2026-07-07 — Reconstruit sur sg_cli + TUI capturable
### Changed
- **CLI reconstruit sur le framework `sg_cli`** (`SgCommandExecutor` + `SgCliCommand`)
  au lieu de `package:args`. Sortie propre ✓/✗ + JSON indenté.
### Added
- Arbre de commandes complet **command-first** (parité serveur) via commandes
  passthrough vers `/api/command` : `employee`, `shift`, `break`, `menu`, `recipe`,
  `ticket`, `cooking`, `shopping`, `supplier`, `question`, `briefing`, `rate`,
  `consumption`, `cost`, `tip`, `onboarding`, `events`, `audit` + `health`/`auth`/`pdf`.
- **Mode REPL interactif** (`br` sans argument) + `help` catégorisé et coloré.
- **TUI `br-tui`** (`bin/br_tui.dart`) : dashboard terminal live en **pur Dart ANSI**
  (zéro dépendance native) — KPIs (audit), équipe, journal « observability
  bienveillante », refresh auto 2 s, clavier `q`/`r`, alt-screen. Se dockerise sans friction.
- `command` envoie désormais le JWT (Bearer) quand authentifié.

## [0.1.0] — 2026-05-30
### Added
- CLI `br` (`bin/br.dart`) via args.CommandRunner.
- Commands : `br auth <pin>`, `br health`, `br cmd <command...>` (proxy vers /api/command), `br pdf <card-id> [--out path]` (download PDF).
- HTTP client minimal avec JWT cache `~/.broccers/cli-jwt`.

### MIGRATE LATER
- Passer à sg_cli framework (`SgCliCommand`, `SgCommandResult`, `SgCommandGroup`).
- Sous-commandes typées (employee/shift/break/menu/...) au lieu du proxy générique.
