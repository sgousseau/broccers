import 'dart:io';

import 'package:br_cli/br_cli.dart';
import 'package:sg_cli/sg_cli.dart';

const _reset = '\x1b[0m';
const _bold = '\x1b[1m';
const _dim = '\x1b[2m';
const _green = '\x1b[32m';
const _red = '\x1b[31m';
const _cyan = '\x1b[36m';

Future<void> main(List<String> args) async {
  // Note : le logger debug interne de sg_cli n'apparaît qu'en `dart run` (JIT) ;
  // le binaire AOT (livré/Docker) est silencieux (mode product). Le CLI affiche
  // son propre rendu ✓/✗ via _printResult.
  final baseUrl = Uri.parse(
    Platform.environment['BR_SERVER_URL'] ?? 'http://127.0.0.1:8444',
  );
  final ctx = BrCliContext(BrApiClient(baseUrl: baseUrl));
  final commands = buildBrCommands();
  // Sortie bufferisée → on supprime le log verbeux de sg_cli ; le CLI affiche
  // lui-même un rendu propre (✓/✗ + JSON) via _printResult.
  final executor = SgCommandExecutor<BrCliContext>(
    commands,
    outputPort: SgBufferOutput(),
  );

  // Mode REPL si aucun argument.
  if (args.isEmpty) {
    await _repl(ctx, executor, commands, baseUrl);
    return;
  }

  final input = args.join(' ');
  if (_isHelp(input)) {
    _printHelp(commands, baseUrl);
    return;
  }
  final result = await executor.execute(ctx, input);
  _printResult(result);
  exit(result.success ? 0 : 1);
}

bool _isHelp(String s) =>
    s == 'help' || s == '--help' || s == '-h' || s == '?';

Future<void> _repl(
  BrCliContext ctx,
  SgCommandExecutor<BrCliContext> executor,
  List<SgCliCommand<BrCliContext>> commands,
  Uri baseUrl,
) async {
  stdout.writeln('${_bold}Broccers CLI$_reset ${_dim}— $baseUrl$_reset');
  stdout.writeln('${_dim}Tape `help` pour la liste, `quit` pour sortir.$_reset');
  while (true) {
    stdout.write('${_cyan}br>$_reset ');
    final line = stdin.readLineSync();
    if (line == null) break; // EOF (Ctrl-D)
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (trimmed == 'quit' || trimmed == 'exit' || trimmed == 'q') break;
    if (_isHelp(trimmed)) {
      _printHelp(commands, baseUrl);
      continue;
    }
    final result = await executor.execute(ctx, trimmed);
    _printResult(result);
  }
  stdout.writeln('${_dim}À bientôt.$_reset');
}

void _printResult(SgCommandResult result) {
  if (result.success) {
    stdout.writeln('$_green✓$_reset ${result.message}');
  } else {
    stderr.writeln('$_red✗$_reset ${result.message}');
  }
}

void _printHelp(List<SgCliCommand<BrCliContext>> commands, Uri baseUrl) {
  stdout.writeln('${_bold}Broccers CLI$_reset — gestion brasserie Broc');
  stdout.writeln('${_dim}Serveur : $baseUrl (\$BR_SERVER_URL)$_reset\n');
  stdout.writeln('Usage : ${_bold}br <commande> [sous-commande] [options]$_reset');
  stdout.writeln('        ${_bold}br$_reset  ${_dim}(sans argument → mode interactif REPL)$_reset\n');
  final byCategory = <String, List<SgCliCommand<BrCliContext>>>{};
  for (final c in commands) {
    byCategory.putIfAbsent(c.category, () => []).add(c);
  }
  for (final entry in byCategory.entries) {
    stdout.writeln('$_bold${entry.key}$_reset');
    for (final c in entry.value) {
      final pad = c.name.padRight(12);
      stdout.writeln('  $_cyan$pad$_reset ${c.description}');
    }
    stdout.writeln('');
  }
  stdout.writeln('${_dim}Astuce : `br <groupe>` sans sous-commande affiche son usage détaillé (renvoyé par le serveur).$_reset');
}
