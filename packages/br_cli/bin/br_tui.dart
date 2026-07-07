import 'dart:async';
import 'dart:io';

import 'package:br_cli/br_cli.dart';

// ── ANSI ──────────────────────────────────────────────────────────────────
const _esc = '\x1b';
const _reset = '$_esc[0m';
const _bold = '$_esc[1m';
const _dim = '$_esc[2m';
const _red = '$_esc[31m';
const _green = '$_esc[32m';
const _yellow = '$_esc[33m';
const _cyan = '$_esc[36m';
const _white = '$_esc[97m';
const _bgBlue = '$_esc[44m';
const _altScreenOn = '$_esc[?1049h';
const _altScreenOff = '$_esc[?1049l';
const _cursorHide = '$_esc[?25l';
const _cursorShow = '$_esc[?25h';
const _home = '$_esc[H';
const _clearDown = '$_esc[0J';

int get _cols => stdout.hasTerminal ? stdout.terminalColumns : 100;

/// Monitoring terminal live de Broccers (pure Dart ANSI, zéro dépendance native).
///
/// Poll périodique du serveur : KPIs (audit) + équipe + journal d'événements
/// (« observability bienveillante »). Se dockerise sans friction.
Future<void> main(List<String> args) async {
  final baseUrl = Uri.parse(
    Platform.environment['BR_SERVER_URL'] ?? 'http://127.0.0.1:8444',
  );
  final api = BrApiClient(baseUrl: baseUrl);
  final tui = _Tui(api, baseUrl);
  await tui.run();
}

class _Tui {
  final BrApiClient api;
  final Uri baseUrl;
  Timer? _timer;
  bool _running = true;

  Map<String, dynamic>? _audit;
  List<dynamic> _employees = const [];
  List<dynamic> _events = const [];
  String? _error;
  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  _Tui(this.api, this.baseUrl);

  Future<void> run() async {
    _setupTerminal();
    _setupInput();
    await _refresh();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    // Garde le process vivant tant que _running.
    while (_running) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    _teardown();
  }

  void _setupTerminal() {
    stdout.write('$_altScreenOn$_cursorHide');
    ProcessSignal.sigint.watch().listen((_) => _quit());
    ProcessSignal.sigterm.watch().listen((_) => _quit());
  }

  void _setupInput() {
    if (stdin.hasTerminal) {
      try {
        stdin.echoMode = false;
        stdin.lineMode = false;
      } catch (_) {/* non-tty */}
    }
    stdin.listen((data) {
      for (final b in data) {
        final c = String.fromCharCode(b).toLowerCase();
        if (c == 'q' || b == 3 /* Ctrl-C */) {
          _quit();
        } else if (c == 'r') {
          _refresh();
        }
      }
    });
  }

  void _quit() {
    if (!_running) return;
    _running = false;
    _timer?.cancel();
    _teardown();
    exit(0);
  }

  void _teardown() {
    if (stdin.hasTerminal) {
      try {
        stdin.echoMode = true;
        stdin.lineMode = true;
      } catch (_) {}
    }
    stdout.write('$_cursorShow$_altScreenOff');
  }

  Future<void> _refresh() async {
    final auditR = await api.command('audit');
    await auditR.when(
      success: (resp) async {
        _error = null;
        _audit = (resp['result'] as Map?)?.cast<String, dynamic>();
        final empR = await api.command('employee list');
        empR.when(
          success: (r) =>
              _employees = ((r['result'] as Map?)?['employees'] as List?) ?? const [],
          failure: (_) {},
        );
        final evR = await api.command('events list --limit 12');
        evR.when(
          success: (r) =>
              _events = ((r['result'] as Map?)?['events'] as List?) ?? const [],
          failure: (_) {},
        );
      },
      failure: (e) async => _error = e.message,
    );
    _lastRefresh = DateTime.now();
    _render();
  }

  // ── Rendu ────────────────────────────────────────────────────────────────
  void _render() {
    final b = StringBuffer()..write('$_home$_clearDown');
    final w = _cols.clamp(60, 160);
    final now = DateTime.now();
    final hhmmss = _clock(now);

    // Header
    final title = ' 🍺 BROCCERS • Monitoring live ';
    final right = ' $hhmmss • $baseUrl ';
    final pad = (w - title.length - right.length).clamp(0, w);
    b.writeln('$_bgBlue$_white$_bold$title${' ' * pad}$right$_reset');
    b.writeln('');

    if (_error != null) {
      b.writeln('  $_red⚠  Serveur injoignable : $_error$_reset');
      b.writeln('  $_dim($baseUrl) — nouvelle tentative dans 2 s…$_reset');
    } else {
      _renderKpis(b);
      b.writeln('');
      _renderTeam(b, w);
      b.writeln('');
      _renderJournal(b, w);
    }

    // Footer
    b.writeln('');
    final age = DateTime.now().difference(_lastRefresh).inSeconds;
    b.write('$_dim  [q] quitter   [r] rafraîchir   • maj auto 2 s '
        '(il y a ${age}s)$_reset');
    stdout.write(b.toString());
  }

  void _renderKpis(StringBuffer b) {
    final a = _audit ?? const {};
    int n(String k) => (a[k] as num?)?.toInt() ?? 0;
    final active = n('active_shifts');
    final shifts = n('shifts_count');
    final activeColor = active > 0 ? _green : _dim;
    b.writeln('  $_bold📊 Vue d\'ensemble$_reset');
    b.writeln(
        '    👥 Employés $_bold${n('employees_count')}$_reset'
        '     $activeColor🟢 Shifts actifs $_bold$active$_reset$activeColor/$shifts$_reset'
        '     🍽️  Cartes $_bold${n('menu_cards_count')}$_reset '
        '$_dim(${n('published_cards')} publiée·s)$_reset');
    b.writeln(
        '    🛒 Listes courses $_bold${n('shopping_lists_count')}$_reset'
        '     ❓ Questions IA $_bold${n('questions_count')}$_reset'
        '     $_dim⚙ PDF:${a['pdf_engine'] ?? '?'} • IA:${a['question_engine'] ?? '?'}$_reset');
  }

  void _renderTeam(StringBuffer b, int w) {
    b.writeln('  ${_sectionRule('Équipe', w)}');
    if (_employees.isEmpty) {
      b.writeln('    $_dim(aucun employé — `br employee create …`)$_reset');
      return;
    }
    for (final e in _employees.take(8)) {
      final m = (e as Map).cast<String, dynamic>();
      final name = (m['name'] ?? '?').toString().padRight(16);
      final roles = ((m['roles'] as List?) ?? const []).join(', ');
      final def = m['default_role'] ?? m['defaultRole'];
      b.writeln('    $_cyan• $name$_reset $roles'
          '${def != null ? ' $_dim(défaut: $def)$_reset' : ''}');
    }
    if (_employees.length > 8) {
      b.writeln('    $_dim… +${_employees.length - 8} autres$_reset');
    }
  }

  void _renderJournal(StringBuffer b, int w) {
    b.writeln('  ${_sectionRule('Journal — observability bienveillante', w)}');
    if (_events.isEmpty) {
      b.writeln('    $_dim(aucun événement récent)$_reset');
      return;
    }
    for (final e in _events.take(12)) {
      final m = (e as Map).cast<String, dynamic>();
      final at = DateTime.tryParse((m['at'] ?? '').toString());
      final t = at != null ? _hhmm(at.toLocal()) : '--:--';
      final actor = (m['actor'] ?? '?').toString().padRight(16);
      final action = (m['action'] ?? '?').toString().padRight(22);
      final target = m['target'] != null ? '$_dim→ ${m['target']}$_reset' : '';
      b.writeln('    $_dim$t$_reset  $_yellow$actor$_reset $action $target');
    }
  }

  String _sectionRule(String label, int w) {
    final line = '── $label ';
    final fill = (w - line.length - 2).clamp(0, w);
    return '$_bold$label$_reset $_dim${'─' * fill}$_reset';
  }

  String _clock(DateTime d) =>
      '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
  String _hhmm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
  String _two(int n) => n.toString().padLeft(2, '0');
}
