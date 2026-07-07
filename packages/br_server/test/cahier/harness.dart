// Harnais du cahier de test SG — helpers réutilisables (transport HTTP,
// runner PASS/SKIP/FAIL). Le RAPPORT est produit par le **canon SG**
// `sg_test_report` (builder → générateurs HTML/JSON/JUnit) — pas de HTML maison,
// pour une consistance inter-projets (Brox / Atelier / sg-ts / Cocorico).

import 'dart:convert';
import 'dart:io';

import 'package:sg_test_report/sg_test_report.dart';
import 'package:test/test.dart';

String baseUrl = 'http://127.0.0.1:8444';
final String outDir = Platform.environment['CAHIER_OUT'] ?? 'docs';

final HttpClient client = HttpClient()
  ..connectionTimeout = const Duration(seconds: 10);
String? token;
final Map<String, String> state = {};
final List<Map<String, dynamic>> results = [];
/// Groupes de commandes réellement exercés (pour le coverage guard).
final Set<String> exercisedGroups = {};

/// Screenshots (preuves visuelles) rattachés à un cas, par id de cas.
final Map<String, List<SgScreenshotSpec>> shots = {};

/// Rattache une preuve visuelle (fichier écrit dans docs/cahier-shots/) à un cas.
void attachShot(String caseId, String fileName, {String? description}) {
  (shots[caseId] ??= []).add(SgScreenshotSpec(
    fileName: fileName,
    description: description,
    byteSize: null,
  ));
}
DateTime? runStartedAt;
String? _detail;

final RegExp uuidV7 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

class _Fail implements Exception {
  final String msg;
  _Fail(this.msg);
}

class _Skip implements Exception {
  final String reason;
  _Skip(this.reason);
}

void check(bool cond, String msg) {
  if (!cond) throw _Fail(msg);
}

void skip(String reason) => throw _Skip(reason);
void detail(String d) => _detail = d;

// ── HTTP ─────────────────────────────────────────────────────────────────────
Future<Map<String, dynamic>> req(String method, String path,
    {Object? body, bool auth = false}) async {
  final r = await client.openUrl(method, Uri.parse('$baseUrl$path'));
  r.headers.contentType = ContentType.json;
  if (auth && token != null) r.headers.set('authorization', 'Bearer $token');
  if (body != null) r.add(utf8.encode(jsonEncode(body)));
  final resp = await r.close();
  final text = await resp.transform(utf8.decoder).join();
  dynamic j;
  try {
    j = jsonDecode(text);
  } catch (_) {}
  return {'status': resp.statusCode, 'body': text, 'json': j};
}

Future<Map<String, dynamic>> reqBytes(String method, String path,
    {bool auth = false}) async {
  final r = await client.openUrl(method, Uri.parse('$baseUrl$path'));
  if (auth && token != null) r.headers.set('authorization', 'Bearer $token');
  final resp = await r.close();
  final bytes = <int>[];
  await for (final chunk in resp) {
    bytes.addAll(chunk);
  }
  return {'status': resp.statusCode, 'bytes': bytes};
}

/// POST /api/command.
Future<Map<String, dynamic>> cmd(String c) async {
  final g = c.trim().split(RegExp(r'\s+')).first;
  if (g.isNotEmpty) exercisedGroups.add(g);
  final r = await req('POST', '/api/command', body: {'cmd': c}, auth: true);
  final j = r['json'];
  if (j is Map) return j.cast<String, dynamic>();
  return {'type': 'error', 'message': 'réponse non-JSON: ${r['body']}'};
}

Map<String, dynamic> expectSuccess(Map<String, dynamic> r) {
  check(r['type'] == 'success',
      'type attendu success, reçu ${r['type']} (${r['message'] ?? ''})');
  final res = r['result'];
  check(res != null, 'result manquant');
  if (res is Map) return res.cast<String, dynamic>();
  return {'value': res};
}

void expectType(Map<String, dynamic> r, String type) =>
    check(r['type'] == type, 'type attendu $type, reçu ${r['type']}');

// ── Runner : un cas = un `test()` qui appelle `cas()` ────────────────────────
Future<void> cas(
    String id, String cat, String obj, Future<void> Function() fn) async {
  _detail = null;
  final sw = Stopwatch()..start();
  try {
    await fn();
    sw.stop();
    _record(id, cat, obj, 'PASS', _detail ?? '', sw.elapsedMilliseconds);
  } on _Skip catch (e) {
    sw.stop();
    _record(id, cat, obj, 'SKIP', e.reason, sw.elapsedMilliseconds);
    markTestSkipped(e.reason);
  } on _Fail catch (e) {
    sw.stop();
    _record(id, cat, obj, 'FAIL', e.msg, sw.elapsedMilliseconds);
    fail('$id — ${e.msg}');
  } catch (e) {
    sw.stop();
    _record(id, cat, obj, 'ERROR', '$e', sw.elapsedMilliseconds);
    fail('$id — $e');
  }
}

void _record(
    String id, String cat, String obj, String status, String det, int ms) {
  results.add({
    'id': id,
    'cat': cat,
    'obj': obj,
    'status': status,
    'detail': det,
    'ms': ms,
  });
}

// ── Émission du rapport via le CANON sg_test_report ──────────────────────────
Future<void> emitReport() async {
  final started = runStartedAt ?? DateTime.now();
  final builder = SgTestReportBuilder(
    app: 'broccers',
    runId: 'cahier-${started.millisecondsSinceEpoch}',
    startedAt: started,
    gitSha: await _git(['rev-parse', '--short', 'HEAD']),
    gitBranch: await _git(['rev-parse', '--abbrev-ref', 'HEAD']),
    notes: 'Cahier E2E — méthode SG (dart test, serveur in-process).',
  );

  final suites = <String, SgSuiteDraft>{};
  for (final r in results) {
    final cat = r['cat'] as String;
    final suite = suites.putIfAbsent(
        cat, () => builder.suite(name: cat, cahier: _cahier(cat), tier: 'A'));
    final st = r['status'] as String;
    suite.addCase(
      name: '${r['id']} · ${r['obj']}',
      passed: st == 'PASS',
      skipped: st == 'SKIP',
      failReason: st == 'PASS' ? null : (r['detail'] as String),
      specRefs: [SgSpecRefSpec('cahier', r['id'] as String)],
      screenshots: shots[r['id'] as String] ?? const [],
    );
  }

  final snap = builder.build(completedAt: DateTime.now());
  await Directory(outDir).create(recursive: true);
  await File('$outDir/cahier-de-test.html').writeAsString(
      SgTestReportHtmlGenerator(
        title: 'Broccers — Cahier de test',
        screenshotPathBuilder: (app, fileName) => 'cahier-shots/$fileName',
      ).render(snap));
  await File('$outDir/cahier-de-test.json')
      .writeAsString(const SgTestReportJsonGenerator().render(snap));
  await File('$outDir/cahier-de-test.xml')
      .writeAsString(const SgTestReportJUnitGenerator().render(snap));

  final s = summarizeReport(snap);
  stdout.writeln('\n→ $outDir/cahier-de-test.{html,json,xml}  '
      '(${s.verdict} · ${s.passed}/${s.total - s.skipped} · ${s.skipped} skip)');
}

/// Code cahier court par catégorie (traçabilité).
String _cahier(String cat) => cat
    .toUpperCase()
    .replaceAll(RegExp(r'[^A-Z]'), '')
    .padRight(3, 'X')
    .substring(0, 3);

Future<String?> _git(List<String> args) async {
  try {
    final r = await Process.run('git', args);
    if (r.exitCode != 0) return null;
    return (r.stdout as String).trim();
  } catch (_) {
    return null;
  }
}
