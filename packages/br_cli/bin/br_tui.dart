import 'dart:async';
import 'dart:io';

import 'package:br_cli/br_cli.dart';

const _altScreenOn = '\x1b[?1049h';
const _altScreenOff = '\x1b[?1049l';
const _cursorHide = '\x1b[?25l';
const _cursorShow = '\x1b[?25h';
const _home = '\x1b[H';
const _clearDown = '\x1b[0J';

/// Monitoring terminal live de Broccers (pure Dart ANSI, zéro dépendance native).
/// La lecture d'état (`brTuiFetch`) et le rendu (`brTuiRender`) vivent dans
/// `lib/src/tui.dart` — testables et capturés par le cahier de test.
Future<void> main(List<String> args) async {
  final baseUrl = Uri.parse(
    Platform.environment['BR_SERVER_URL'] ?? 'http://127.0.0.1:8444',
  );
  final api = BrApiClient(baseUrl: baseUrl);
  var running = true;
  DateTime lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> draw() async {
    final data = await brTuiFetch(api);
    lastRefresh = DateTime.now();
    final cols = stdout.hasTerminal ? stdout.terminalColumns : 100;
    stdout.write('$_home$_clearDown'
        '${brTuiRender(data, cols: cols, baseUrl: baseUrl, lastRefresh: lastRefresh)}');
  }

  void quit() {
    if (!running) return;
    running = false;
    if (stdin.hasTerminal) {
      try {
        stdin.echoMode = true;
        stdin.lineMode = true;
      } catch (_) {}
    }
    stdout.write('$_cursorShow$_altScreenOff');
    exit(0);
  }

  stdout.write('$_altScreenOn$_cursorHide');
  ProcessSignal.sigint.watch().listen((_) => quit());
  ProcessSignal.sigterm.watch().listen((_) => quit());
  if (stdin.hasTerminal) {
    try {
      stdin.echoMode = false;
      stdin.lineMode = false;
    } catch (_) {}
  }
  stdin.listen((bytes) {
    for (final b in bytes) {
      final c = String.fromCharCode(b).toLowerCase();
      if (c == 'q' || b == 3) {
        quit();
      } else if (c == 'r') {
        draw();
      }
    }
  });

  await draw();
  final timer = Timer.periodic(const Duration(seconds: 2), (_) => draw());
  while (running) {
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  timer.cancel();
}
