import 'api_client.dart';

// ── ANSI ──────────────────────────────────────────────────────────────────
const esc = '\x1b';
const reset = '$esc[0m';
const bold = '$esc[1m';
const dim = '$esc[2m';
const red = '$esc[31m';
const green = '$esc[32m';
const yellow = '$esc[33m';
const cyan = '$esc[36m';
const white = '$esc[97m';
const bgBlue = '$esc[44m';

/// Données lues par la TUI depuis le serveur (le « out » de la boucle : l'UI
/// reflète l'état piloté via le control server). Produite par [brTuiFetch].
class BrTuiData {
  final Map<String, dynamic>? audit;
  final List<dynamic> employees;
  final List<dynamic> events;
  final String? error;
  const BrTuiData({
    this.audit,
    this.employees = const [],
    this.events = const [],
    this.error,
  });
}

/// Lit l'état courant via le control server (`/api/command`) — audit + équipe +
/// journal. C'est la moitié « lecture » de la bidirectionnalité UI.
Future<BrTuiData> brTuiFetch(BrApiClient api) async {
  final auditR = await api.command('audit');
  return auditR.when(
    success: (resp) async {
      final audit = (resp['result'] as Map?)?.cast<String, dynamic>();
      final empR = await api.command('employee list');
      final employees = empR.when(
        success: (r) => ((r['result'] as Map?)?['employees'] as List?) ?? const [],
        failure: (_) => const [],
      );
      final evR = await api.command('events list --limit 12');
      final events = evR.when(
        success: (r) => ((r['result'] as Map?)?['events'] as List?) ?? const [],
        failure: (_) => const [],
      );
      return BrTuiData(audit: audit, employees: employees, events: events);
    },
    failure: (e) async => BrTuiData(error: e.message),
  );
}

/// Rendu **pur** d'une frame TUI (aucun I/O, aucun terminal) → chaîne ANSI.
/// Testable : le cahier capture cette frame pour prouver la lecture des
/// composants UI.
String brTuiRender(
  BrTuiData data, {
  int cols = 100,
  required Uri baseUrl,
  DateTime? now,
  DateTime? lastRefresh,
}) {
  final b = StringBuffer();
  final w = cols.clamp(60, 160);
  final t = now ?? DateTime.now();
  final hhmmss = '${_2(t.hour)}:${_2(t.minute)}:${_2(t.second)}';

  final title = ' 🍺 BROCCERS • Monitoring live ';
  final rightTxt = ' $hhmmss • $baseUrl ';
  final pad = (w - title.length - rightTxt.length).clamp(0, w);
  b.writeln('$bgBlue$white$bold$title${' ' * pad}$rightTxt$reset');
  b.writeln('');

  if (data.error != null) {
    b.writeln('  $red⚠  Serveur injoignable : ${data.error}$reset');
    b.writeln('  $dim($baseUrl) — nouvelle tentative dans 2 s…$reset');
  } else {
    _kpis(b, data.audit ?? const {});
    b.writeln('');
    _team(b, data.employees, w);
    b.writeln('');
    _journal(b, data.events, w);
  }

  b.writeln('');
  final age =
      lastRefresh == null ? 0 : DateTime.now().difference(lastRefresh).inSeconds;
  b.write('$dim  [q] quitter   [r] rafraîchir   • maj auto 2 s (il y a ${age}s)$reset');
  return b.toString();
}

void _kpis(StringBuffer b, Map<String, dynamic> a) {
  int n(String k) => (a[k] as num?)?.toInt() ?? 0;
  final active = n('active_shifts');
  final shifts = n('shifts_count');
  final ac = active > 0 ? green : dim;
  b.writeln('  $bold📊 Vue d\'ensemble$reset');
  b.writeln('    👥 Employés $bold${n('employees_count')}$reset'
      '     $ac🟢 Shifts actifs $bold$active$reset$ac/$shifts$reset'
      '     🍽️  Cartes $bold${n('menu_cards_count')}$reset '
      '$dim(${n('published_cards')} publiée·s)$reset');
  b.writeln('    🛒 Listes courses $bold${n('shopping_lists_count')}$reset'
      '     ❓ Questions IA $bold${n('questions_count')}$reset'
      '     $dim⚙ PDF:${a['pdf_engine'] ?? '?'} • IA:${a['question_engine'] ?? '?'}$reset');
}

void _team(StringBuffer b, List<dynamic> employees, int w) {
  b.writeln('  ${_rule('Équipe', w)}');
  if (employees.isEmpty) {
    b.writeln('    $dim(aucun employé — `br employee create …`)$reset');
    return;
  }
  for (final e in employees.take(8)) {
    final m = (e as Map).cast<String, dynamic>();
    final name = (m['name'] ?? '?').toString().padRight(16);
    final roles = ((m['roles'] as List?) ?? const []).join(', ');
    final def = m['default_role'] ?? m['defaultRole'];
    b.writeln('    $cyan• $name$reset $roles'
        '${def != null ? ' $dim(défaut: $def)$reset' : ''}');
  }
  if (employees.length > 8) {
    b.writeln('    $dim… +${employees.length - 8} autres$reset');
  }
}

void _journal(StringBuffer b, List<dynamic> events, int w) {
  b.writeln('  ${_rule('Journal — observability bienveillante', w)}');
  if (events.isEmpty) {
    b.writeln('    $dim(aucun événement récent)$reset');
    return;
  }
  for (final e in events.take(12)) {
    final m = (e as Map).cast<String, dynamic>();
    final at = DateTime.tryParse((m['at'] ?? '').toString());
    final tt = at != null ? '${_2(at.toLocal().hour)}:${_2(at.toLocal().minute)}' : '--:--';
    final actor = (m['actor'] ?? '?').toString().padRight(16);
    final action = (m['action'] ?? '?').toString().padRight(22);
    final target = m['target'] != null ? '$dim→ ${m['target']}$reset' : '';
    b.writeln('    $dim$tt$reset  $yellow$actor$reset $action $target');
  }
}

String _rule(String label, int w) {
  final line = '── $label ';
  final fill = (w - line.length - 2).clamp(0, w);
  return '$bold$label$reset $dim${'─' * fill}$reset';
}

String _2(int n) => n.toString().padLeft(2, '0');
