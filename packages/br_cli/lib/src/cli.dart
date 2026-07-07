import 'dart:convert';
import 'dart:io';

import 'package:sg_cli/sg_cli.dart';

import 'api_client.dart';

/// Contexte d'exécution du CLI Broccers : le client HTTP vers br_server.
class BrCliContext {
  final BrApiClient api;
  BrCliContext(this.api);
}

const _jsonPretty = JsonEncoder.withIndent('  ');

/// Rend une réponse `/api/command` du serveur en [SgCommandResult].
SgCommandResult _renderCommandResponse(Map<String, dynamic> resp) {
  final type = resp['type'];
  final body = resp.containsKey('result') ? resp['result'] : resp;
  final pretty = _jsonPretty.convert(body);
  if (type == 'success') return SgCommandResult.success(pretty, resp);
  final msg = (resp['message'] ?? resp['error'] ?? pretty).toString();
  return SgCommandResult.error(msg, data: resp);
}

/// Commande passthrough : reconstruit `<group> <args…>` et la dispatche au
/// serveur via `/api/command`. Le serveur reste la source unique de vérité des
/// sémantiques métier (command-first) — zéro duplication de logique dans le CLI.
class BrPassthroughCommand extends SgCliCommand<BrCliContext> {
  @override
  final String name;
  @override
  final String description;
  @override
  final String category;
  final String _usageHint;

  BrPassthroughCommand(
    this.name,
    this.description, {
    required this.category,
    String usageHint = '<sous-commande> [options]',
  }) : _usageHint = usageHint;

  @override
  String get usage => '$name $_usageHint';

  @override
  Future<SgCommandResult> execute(BrCliContext ctx, List<String> args) async {
    final cmdStr = ([name, ...args]).join(' ');
    final r = await ctx.api.command(cmdStr);
    return r.when(
      success: _renderCommandResponse,
      failure: (e) => SgCommandResult.error(e.message),
    );
  }
}

/// `health` — ping serveur, joliment formaté.
class BrHealthCommand extends SgCliCommand<BrCliContext> {
  @override
  String get name => 'health';
  @override
  String get description => 'Ping le serveur et affiche version + heure';
  @override
  String get category => 'Système';
  @override
  String get usage => 'health';

  @override
  Future<SgCommandResult> execute(BrCliContext ctx, List<String> args) async {
    final r = await ctx.api.health();
    return r.when(
      success: (b) => SgCommandResult.success(
        '${b['service']} v${b['version']} — ${b['now']}',
        b,
      ),
      failure: (e) => SgCommandResult.error(e.message),
    );
  }
}

/// `auth <pin>` — authentifie via PIN, cache le JWT.
class BrAuthCommand extends SgCliCommand<BrCliContext> {
  @override
  String get name => 'auth';
  @override
  String get description => 'Authentifie via PIN (cache le JWT dans ~/.broccers)';
  @override
  String get category => 'Système';
  @override
  String get usage => 'auth <pin>';

  @override
  Future<SgCommandResult> execute(BrCliContext ctx, List<String> args) async {
    if (args.isEmpty) return SgCommandResult.invalidArgs(usage);
    final r = await ctx.api.authenticate(args.first);
    return r.when(
      success: (_) => SgCommandResult.success('Authentifié — JWT en cache.'),
      failure: (e) => SgCommandResult.error(e.message),
    );
  }
}

/// `pdf <card-id> [--out chemin]` — télécharge le PDF d'une carte.
class BrPdfCommand extends SgCliCommand<BrCliContext> {
  @override
  String get name => 'pdf';
  @override
  String get description => 'Télécharge le PDF d\'une carte';
  @override
  String get category => 'Carte';
  @override
  String get usage => 'pdf <card-id> [--out ./menu.pdf]';

  @override
  Future<SgCommandResult> execute(BrCliContext ctx, List<String> args) async {
    if (args.isEmpty) return SgCommandResult.invalidArgs(usage);
    final cardId = args.first;
    var out = './menu.pdf';
    for (var i = 0; i < args.length - 1; i++) {
      if (args[i] == '--out') out = args[i + 1];
    }
    final r = await ctx.api.downloadPdf(cardId);
    return r.when(
      success: (bytes) {
        File(out).writeAsBytesSync(bytes);
        final kb = (bytes.length / 1024).toStringAsFixed(1);
        return SgCommandResult.success('PDF enregistré : $out ($kb KB)');
      },
      failure: (e) => SgCommandResult.error(e.message),
    );
  }
}

/// Construit l'arbre de commandes complet du CLI Broccers.
List<SgCliCommand<BrCliContext>> buildBrCommands() => [
      BrHealthCommand(),
      BrAuthCommand(),
      BrPdfCommand(),
      // Personnel
      BrPassthroughCommand('employee', 'Employés : list/create/get/set-roles…',
          category: 'Personnel'),
      BrPassthroughCommand('shift', 'Shifts : clock-in/clock-out/list…',
          category: 'Personnel'),
      BrPassthroughCommand('break', 'Pauses : start/end/list…',
          category: 'Personnel'),
      BrPassthroughCommand('rate', 'Taux horaires : set/get…',
          category: 'Personnel'),
      BrPassthroughCommand('consumption', 'Consommations staff : record/list…',
          category: 'Personnel'),
      BrPassthroughCommand('cost', 'Coût d\'un shift : compute…',
          category: 'Personnel'),
      BrPassthroughCommand('tip', 'Pourboires : record…', category: 'Personnel'),
      BrPassthroughCommand('onboarding', 'Onboarding : generate/check…',
          category: 'Personnel'),
      // Carte
      BrPassthroughCommand('menu', 'Cartes : create-sample/publish/list…',
          category: 'Carte'),
      BrPassthroughCommand('recipe', 'Recettes : create/list…', category: 'Carte'),
      // Cuisine
      BrPassthroughCommand('ticket', 'Tickets cuisine : send/list…',
          category: 'Cuisine'),
      BrPassthroughCommand('cooking', 'Tâches de cuisson : start/complete…',
          category: 'Cuisine'),
      // Courses
      BrPassthroughCommand('shopping', 'Courses : add/check/list…',
          category: 'Courses'),
      BrPassthroughCommand('supplier', 'Fournisseurs : create/list…',
          category: 'Courses'),
      // IA & pilotage
      BrPassthroughCommand('question', 'Pose une question à Claude (contexte Broc)',
          category: 'IA & pilotage', usageHint: 'ask "..."'),
      BrPassthroughCommand('briefing', 'Briefing du matin (IA)',
          category: 'IA & pilotage', usageHint: 'generate'),
      // Système
      BrPassthroughCommand('audit', 'Audit global de l\'état', category: 'Système',
          usageHint: ''),
      BrPassthroughCommand('events', 'Journal d\'événements : list…',
          category: 'Système'),
    ];

/// Exécuteur configuré (avec historique en session REPL).
SgCommandExecutor<BrCliContext> buildBrExecutor({SgCommandHistory? history}) {
  return SgCommandExecutor<BrCliContext>(buildBrCommands(), history: history);
}
