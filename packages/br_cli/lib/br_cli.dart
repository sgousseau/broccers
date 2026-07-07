/// br_cli — CLI Broccers, construit sur le framework **sg_cli** (pure Dart).
///
/// Façade command-first du serveur : commandes passthrough vers `/api/command`
/// (le serveur reste la source unique de vérité) + commandes riches
/// (auth/pdf/health) + mode REPL interactif. Voir aussi la TUI `br-tui`.
library br_cli;

export 'src/api_client.dart';
export 'src/cli.dart';
export 'src/tui.dart';
