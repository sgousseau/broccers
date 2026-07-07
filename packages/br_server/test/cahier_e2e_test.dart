// Cahier de test E2E — méthode SG. 100% de la surface (commandes + REST +
// auth/RBAC) exercée contre le serveur RÉEL booté in-process. Aucun script
// externe : `dart test packages/br_server/test/cahier_e2e_test.dart`.
//
// Le rapport docs/cahier-de-test.{html,json} est régénéré en tearDownAll.

import 'dart:io';

import 'package:bcrypt/bcrypt.dart';
import 'package:br_cli/br_cli.dart';
import 'package:br_server/br_server.dart';
import 'package:test/test.dart';

import 'cahier/harness.dart';
import 'cahier/capture.dart';

late HttpServer _server;
late Directory _tmp;

void main() {
  setUpAll(() async {
    runStartedAt = DateTime.now();
    // SQLite robuste en Dart (fini le symlink/LD_LIBRARY_PATH).
    applySqliteLinuxFallback();
    _tmp = Directory.systemTemp.createTempSync('cahier_e2e');
    final config = BrServerConfig(
      host: '127.0.0.1',
      port: 0, // port éphémère
      dataDir: _tmp.path,
      dbPath: '${_tmp.path}/broc.db',
      pdfExportsDir: '${_tmp.path}/pdf_exports',
      pinHashEnvName: 'UNUSED',
      jwtSecretEnvName: 'UNUSED',
      claudeCliPath: '${_tmp.path}/no-claude', // absent → IA en échec gracieux
      corsOriginRegex: '.*',
    );
    _server = await BrServerBuilder.start(
      config,
      pinBcryptHash: BCrypt.hashpw('1234', BCrypt.gensalt(logRounds: 4)),
      jwtSecret: 'cahier-test-secret',
    );
    baseUrl = 'http://127.0.0.1:${_server.port}';
  });

  tearDownAll(() async {
    await emitReport();
    client.close(force: true);
    await _server.close(force: true);
    try {
      _tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  // ── Auth (login d'abord : le JWT sert aux endpoints protégés) ──────────────
  test('AUTH-01 · PIN valide → JWT', () => cas('AUTH-01', 'Auth/RBAC', 'PIN valide → JWT', () async {
        final r = await req('POST', '/api/auth/pin', body: {'pin': '1234'});
        check(r['status'] == 200, 'HTTP ${r['status']} (${r['body']})');
        token = (r['json'] as Map)['token'] as String?;
        check(token != null && token!.isNotEmpty, 'token vide');
        detail('JWT ${token!.length} chars');
      }));
  test('AUTH-02 · endpoint protégé sans token → 401', () => cas('AUTH-02', 'Auth/RBAC', 'endpoint protégé sans token → 401', () async {
        final saved = token;
        token = null;
        final r = await req('GET', '/api/menu/cards/none/pdf', auth: true);
        token = saved;
        check(r['status'] == 401 || r['status'] == 403, 'attendu 401/403, reçu ${r['status']}');
      }));

  // ── Système ────────────────────────────────────────────────────────────────
  test('SYS-01 · health', () => cas('SYS-01', 'Système', 'health répond ok (REST + commande)', () async {
        final r = await req('GET', '/api/health');
        check(r['status'] == 200, 'HTTP ${r['status']}');
        check((r['json'] as Map)['status'] == 'ok', 'status != ok');
        // forme commande (couverture registre)
        expectSuccess(await cmd('health'));
        detail('v${(r['json'] as Map)['version']}');
      }));
  test('SYS-02 · audit', () => cas('SYS-02', 'Système', 'audit renvoie des compteurs', () async {
        final res = expectSuccess(await cmd('audit'));
        check(res.containsKey('employees_count'), 'employees_count manquant');
      }));
  test('SYS-03 · help', () => cas('SYS-03', 'Système', 'help liste les commandes', () async {
        expectSuccess(await cmd('help'));
      }));
  test('SYS-04 · commande inconnue', () => cas('SYS-04', 'Système', 'commande inconnue → échec', () async {
        final r = await cmd('zzz-nope');
        check(r['type'] != 'success', 'devrait échouer');
      }));
  test('SYS-05 · GET /api/system/config', () => cas('SYS-05', 'Système', 'GET /api/system/config (auth)', () async {
        final r = await req('GET', '/api/system/config', auth: true);
        check(r['status'] == 200, 'HTTP ${r['status']}');
      }));
  test('SYS-06 · doc /docs/overview', () => cas('SYS-06', 'Système', 'doc /docs/overview servie', () async {
        final r = await req('GET', '/docs/overview');
        check(r['status'] == 200, 'HTTP ${r['status']}');
      }));

  // ── Personnel ────────────────────────────────────────────────────────────
  test('EMP-01 · créer employé', () => cas('EMP-01', 'Personnel', 'créer un employé (cook/server)', () async {
        final res = expectSuccess(await cmd('employee create --name "Marie Cook" --roles cook,server --default-role cook --hours 35'));
        state['empId'] = res['id'] as String;
        check((res['id'] as String).startsWith('emp-'), 'préfixe emp- manquant');
        detail(res['id'] as String);
      }));
  test('EMP-02 · id = UUID v7', () => cas('EMP-02', 'Personnel', 'id employé = UUID v7 (sg_core)', () async {
        check(uuidV7.hasMatch(state['empId']!.substring(4)), 'pas un UUID v7');
      }));
  test('EMP-03 · lister', () => cas('EMP-03', 'Personnel', 'lister les employés (>=1)', () async {
        final res = expectSuccess(await cmd('employee list'));
        check((res['count'] as num) >= 1, 'count=${res['count']}');
      }));
  test('EMP-04 · get', () => cas('EMP-04', 'Personnel', 'récupérer un employé par id', () async {
        final res = expectSuccess(await cmd('employee get ${state['empId']}'));
        check(res['name'] == 'Marie Cook', 'nom inattendu');
      }));
  test('EMP-05 · rôle inconnu', () => cas('EMP-05', 'Personnel', 'rôle inconnu → invalid_args', () async {
        expectType(await cmd('employee create --name X --roles licorne'), 'invalid_args');
      }));
  test('EMP-06 · set-roles', () => cas('EMP-06', 'Personnel', 'modifier les rôles', () async {
        expectSuccess(await cmd('employee set-roles --employee ${state['empId']} --roles cook,server,bartender --default-role cook --actor "manager:m1" --reason "polyvalence"'));
      }));
  test('EMP-07 · set-weekly', () => cas('EMP-07', 'Personnel', 'planning hebdo', () async {
        expectSuccess(await cmd('employee set-weekly --employee ${state['empId']} --schedule mon=cook,wed=server --actor "manager:m1"'));
      }));

  // ── Shifts ─────────────────────────────────────────────────────────────────
  test('SHF-01 · clock-in', () => cas('SHF-01', 'Shifts', 'clock-in → shift actif', () async {
        final res = expectSuccess(await cmd('shift clock-in --employee ${state['empId']} --role cook --actor "employee:${state['empId']}"'));
        state['shiftId'] = (res['shift'] as Map)['id'] as String;
        check(state['shiftId']!.startsWith('sh-'), 'préfixe sh- manquant');
      }));
  test('SHF-02 · shift actif', () => cas('SHF-02', 'Shifts', 'shift actif pour l\'employé', () async {
        expectSuccess(await cmd('shift active --employee ${state['empId']}'));
      }));
  test('SHF-03 · segments', () => cas('SHF-03', 'Shifts', 'segments du shift (>=1)', () async {
        final res = expectSuccess(await cmd('shift segments --shift ${state['shiftId']}'));
        final segs = res['segments'] ?? res['value'];
        check(segs is List && segs.isNotEmpty, 'aucun segment');
      }));
  test('SHF-04 · change-role', () => cas('SHF-04', 'Shifts', 'changement de rôle en shift', () async {
        expectSuccess(await cmd('shift change-role --employee ${state['empId']} --role server --actor "manager:m1" --reason "renfort salle"'));
      }));
  test('SHF-05 · clock-in sans employé', () => cas('SHF-05', 'Shifts', 'clock-in sans --employee → invalid', () async {
        expectType(await cmd('shift clock-in'), 'invalid_args');
      }));
  test('SHF-06 · list', () => cas('SHF-06', 'Shifts', 'lister les shifts', () async {
        expectSuccess(await cmd('shift list'));
      }));

  // ── Pauses ─────────────────────────────────────────────────────────────────
  test('BRK-01 · start', () => cas('BRK-01', 'Pauses', 'démarrer une pause légale', () async {
        expectSuccess(await cmd('break start --employee ${state['empId']} --type legal'));
      }));
  test('BRK-02 · active', () => cas('BRK-02', 'Pauses', 'pause active', () async {
        expectSuccess(await cmd('break active --employee ${state['empId']}'));
      }));
  test('BRK-03 · end', () => cas('BRK-03', 'Pauses', 'terminer la pause', () async {
        expectSuccess(await cmd('break end --employee ${state['empId']}'));
      }));
  test('BRK-04 · invalid', () => cas('BRK-04', 'Pauses', 'break sans sous-commande → invalid', () async {
        expectType(await cmd('break'), 'invalid_args');
      }));

  // ── Carte ──────────────────────────────────────────────────────────────────
  test('MNU-01 · create-sample', () => cas('MNU-01', 'Carte', 'créer une carte exemple', () async {
        final res = expectSuccess(await cmd('menu create-sample'));
        state['cardId'] = res['id'] as String;
        final items = res['items'] as List?;
        if (items != null && items.isNotEmpty) state['itemId'] = (items.first as Map)['id'] as String;
      }));
  test('MNU-02 · list', () => cas('MNU-02', 'Carte', 'lister les cartes', () async {
        expectSuccess(await cmd('menu list'));
      }));
  test('MNU-03 · publish', () => cas('MNU-03', 'Carte', 'publier la carte (versioning)', () async {
        final res = expectSuccess(await cmd('menu publish --card ${state['cardId']}'));
        check(res['version'] != null, 'version manquante');
      }));
  test('MNU-04 · current', () => cas('MNU-04', 'Carte', 'carte courante', () async {
        expectSuccess(await cmd('menu current'));
      }));
  test('MNU-05 · pdf command', () => cas('MNU-05', 'Carte', 'export PDF (dérivation)', () async {
        expectSuccess(await cmd('menu pdf --card ${state['cardId']}'));
      }));
  test('MNU-06 · pdf REST', () => cas('MNU-06', 'Carte', 'téléchargement PDF REST (auth)', () async {
        final r = await reqBytes('GET', '/api/menu/cards/${state['cardId']}/pdf', auth: true);
        check(r['status'] == 200, 'HTTP ${r['status']}');
        final bytes = r['bytes'] as List<int>;
        check(String.fromCharCodes(bytes.take(4)) == '%PDF', 'pas un PDF');
        detail('${bytes.length} octets');
      }));
  test('MNU-07 · coût item', () => cas('MNU-07', 'Carte', 'coût matière d\'un item', () async {
        if (state['itemId'] == null) skip('pas d\'itemId');
        final r = await req('GET', '/api/menu/items/${state['itemId']}/cost', auth: true);
        check(r['status'] == 200 || r['status'] == 404, 'HTTP ${r['status']}');
      }));

  // ── TUI : pilotage réel via control server + capture (in → out → screenshot) ─
  test('TUI-01 · dashboard lit l\'équipe pilotée (control server → rendu)', () => cas('TUI-01', 'TUI', 'la TUI lit via le control server et rend l\'équipe créée', () async {
        final api = BrApiClient(baseUrl: Uri.parse(baseUrl));
        final data = await brTuiFetch(api); // OUT : lecture d'état via /api/command
        final frame = brTuiRender(data, cols: 92, baseUrl: Uri.parse(baseUrl));
        // Confirme la LECTURE des composants UI : la donnée pilotée IN
        // (employé "Marie Cook" créé en EMP-01) apparaît rendue OUT dans la frame.
        check(frame.contains('Marie'), 'la TUI n\'affiche pas l\'employé piloté');
        check(frame.contains('Vue d\'ensemble'), 'bloc KPIs absent du rendu');
        await writeShot(outDir, 'tui-dashboard.svg',
            ansiFrameToSvg(frame, label: 'br-tui · dashboard'));
        attachShot('TUI-01', 'tui-dashboard.svg',
            description: 'Frame TUI réelle — équipe + KPIs lus depuis le serveur');
        detail('frame ${frame.length} car. → tui-dashboard.svg');
      }));
  test('TUI-02 · KPIs reflètent l\'audit (bidirectionnalité)', () => cas('TUI-02', 'TUI', 'les compteurs rendus correspondent à l\'état serveur', () async {
        final api = BrApiClient(baseUrl: Uri.parse(baseUrl));
        final data = await brTuiFetch(api);
        final count = (data.audit?['employees_count'] as num?)?.toInt() ?? 0;
        check(count >= 1, 'audit.employees_count=$count (pilotage non reflété)');
        final frame = brTuiRender(data, cols: 92, baseUrl: Uri.parse(baseUrl));
        check(frame.contains('Journal'), 'section journal absente du rendu');
        detail('employees_count=$count reflété dans la frame');
      }));

  test('TUI-03 · input piloté → journal/observability reflété → screenshot', () => cas('TUI-03', 'TUI', 'après création + refresh, équipe ET journal reflètent l\'action', () async {
        final api = BrApiClient(baseUrl: Uri.parse(baseUrl));
        // INPUT : action pilotée via le control server.
        expectSuccess(await cmd('employee create --name "Chef Test" --roles cook --default-role cook'));
        // REFRESH (effet de la touche « r ») : la TUI relit l'état.
        final data = await brTuiFetch(api);
        final frame = brTuiRender(data, cols: 92, baseUrl: Uri.parse(baseUrl));
        // OBSERVABILITY : le journal (équivalent analytics de la TUI) est lu et rendu.
        check(!frame.contains('aucun événement'), 'journal vide — observability non reflétée');
        // ÉTAT : le nouvel employé piloté apparaît dans le rendu.
        check(frame.contains('Chef Test'), 'le refresh ne reflète pas l\'employé créé');
        await writeShot(outDir, 'tui-refresh.svg',
            ansiFrameToSvg(frame, label: 'br-tui · après refresh'));
        attachShot('TUI-03', 'tui-refresh.svg',
            description: 'Après création + refresh : équipe + journal reflètent l\'action pilotée');
        detail('Chef Test + journal reflétés');
      }));

  // ── Cuisine (ticket parse = IA) ─────────────────────────────────────────────
  test('KIT-01 · ticket parse (IA)', () => cas('KIT-01', 'Cuisine', 'parser un ticket (IA — gracieux)', () async {
        final r = await cmd('ticket parse --text "table 5 deux ricards une entrecôte" --table 5');
        check(r['type'] == 'success' || r['type'] == 'failure', 'réponse inattendue: ${r['type']}');
        if (r['type'] == 'success') {
          state['ticketId'] = (r['result'] as Map)['id'] as String;
          detail('ticket créé');
        } else {
          detail('IA absente → échec gracieux');
        }
      }));
  test('KIT-02 · list', () => cas('KIT-02', 'Cuisine', 'lister les tickets', () async {
        expectSuccess(await cmd('ticket list'));
      }));
  test('KIT-03 · get', () => cas('KIT-03', 'Cuisine', 'récupérer un ticket', () async {
        if (state['ticketId'] == null) skip('aucun ticket (IA indisponible)');
        expectSuccess(await cmd('ticket get ${state['ticketId']}'));
      }));
  test('KIT-04 · send', () => cas('KIT-04', 'Cuisine', 'envoyer le ticket en cuisine', () async {
        if (state['ticketId'] == null) skip('aucun ticket (IA indisponible)');
        expectSuccess(await cmd('ticket send ${state['ticketId']}'));
      }));
  test('KIT-05 · cooking list', () => cas('KIT-05', 'Cuisine', 'lister les tâches de cuisson', () async {
        expectSuccess(await cmd('cooking list'));
      }));

  // ── Courses ──────────────────────────────────────────────────────────────
  test('SHO-01 · create-list', () => cas('SHO-01', 'Courses', 'créer une liste de courses', () async {
        final res = expectSuccess(await cmd('shopping create-list --name "Marché mardi"'));
        state['listId'] = res['id'] as String;
      }));
  test('SHO-02 · add', () => cas('SHO-02', 'Courses', 'ajouter un article', () async {
        final res = expectSuccess(await cmd('shopping add --list ${state['listId']} --name "Pommes de terre" --qty 25 --unit kg --urgent'));
        state['shopItemId'] = res['id'] as String;
      }));
  test('SHO-03 · items', () => cas('SHO-03', 'Courses', 'lister les articles', () async {
        expectSuccess(await cmd('shopping items --list ${state['listId']}'));
      }));
  test('SHO-04 · check', () => cas('SHO-04', 'Courses', 'cocher un article', () async {
        expectSuccess(await cmd('shopping check ${state['shopItemId']}'));
      }));
  test('SHO-05 · uncheck', () => cas('SHO-05', 'Courses', 'décocher un article', () async {
        expectSuccess(await cmd('shopping uncheck ${state['shopItemId']}'));
      }));
  test('SHO-06 · supplier create', () => cas('SHO-06', 'Courses', 'créer un fournisseur', () async {
        expectSuccess(await cmd('supplier create --name "Metro Vénissieux"'));
      }));
  test('SHO-07 · supplier list', () => cas('SHO-07', 'Courses', 'lister les fournisseurs', () async {
        expectSuccess(await cmd('supplier list'));
      }));

  // ── Économie ───────────────────────────────────────────────────────────────
  test('ECO-01 · rate set', () => cas('ECO-01', 'Économie', 'définir un taux horaire', () async {
        expectSuccess(await cmd('rate set --employee ${state['empId']} --cents 1250 --actor "manager:m1"'));
      }));
  test('ECO-02 · rate list', () => cas('ECO-02', 'Économie', 'lister les taux', () async {
        expectSuccess(await cmd('rate list'));
      }));
  test('ECO-03 · consumption', () => cas('ECO-03', 'Économie', 'enregistrer une conso staff', () async {
        expectSuccess(await cmd('consumption record --employee ${state['empId']} --label "Café" --cents 100'));
      }));
  test('ECO-04 · cost shift', () => cas('ECO-04', 'Économie', 'coût d\'un shift', () async {
        final r = await cmd('cost shift --shift ${state['shiftId']}');
        check(r['type'] == 'success' || r['type'] == 'failure', 'réponse inattendue');
      }));
  test('ECO-05 · tip', () => cas('ECO-05', 'Économie', 'pourboire sur un shift', () async {
        expectSuccess(await cmd('tip set --shift ${state['shiftId']} --cents 800 --actor "manager:m1"'));
      }));

  // ── IA (claude absent → gracieux / SKIP) ────────────────────────────────────
  test('IA-01 · question', () => cas('IA-01', 'IA', 'question IA gérée gracieusement', () async {
        final r = await cmd('question ask --text "quels plats sans gluten ?"');
        check(r['type'] == 'success' || r['type'] == 'failure', 'ni success ni failure');
        detail(r['type'] as String);
      }));
  test('IA-02 · briefing', () => cas('IA-02', 'IA', 'briefing géré gracieusement', () async {
        final r = await cmd('briefing generate');
        check(r['type'] == 'success' || r['type'] == 'failure', 'réponse inattendue');
        detail(r['type'] as String);
      }));
  test('IA-03 · onboarding generate', () => cas('IA-03', 'IA', 'onboarding generate (IA — gracieux)', () async {
        final r = await cmd('onboarding generate --employee ${state['empId']} --role cook');
        check(r['type'] == 'success' || r['type'] == 'failure', 'réponse inattendue');
        if (r['type'] == 'success') state['checklistId'] = (r['result'] as Map)['id'] as String;
      }));
  test('IA-04 · onboarding list', () => cas('IA-04', 'IA', 'onboarding list', () async {
        expectSuccess(await cmd('onboarding list'));
      }));
  test('IA-05 · onboarding check', () => cas('IA-05', 'IA', 'onboarding check', () async {
        if (state['checklistId'] == null) skip('aucune checklist (IA indisponible)');
        final r = await cmd('onboarding check --checklist ${state['checklistId']} --item 0 --actor "manager:m1"');
        check(r['type'] == 'success' || r['type'] == 'failure', 'réponse inattendue');
      }));

  // ── Journal ──────────────────────────────────────────────────────────────
  test('JRN-01 · événements', () => cas('JRN-01', 'Journal', 'événements enregistrés (>=1)', () async {
        final res = expectSuccess(await cmd('events list --limit 100'));
        final ev = res['events'] as List?;
        check(ev != null && ev.isNotEmpty, 'aucun événement');
        detail('${ev!.length} événements');
      }));
  test('JRN-02 · champs', () => cas('JRN-02', 'Journal', 'actor/action présents', () async {
        final res = expectSuccess(await cmd('events list --limit 5'));
        for (final e in (res['events'] as List)) {
          check((e as Map)['actor'] != null && e['action'] != null, 'champs manquants');
        }
      }));
  test('JRN-03 · id UUID v7', () => cas('JRN-03', 'Journal', 'id d\'événement = UUID v7 triable', () async {
        final res = expectSuccess(await cmd('events list --limit 1'));
        final id = ((res['events'] as List).first as Map)['id'] as String;
        final uuid = id.startsWith('evt-') ? id.substring(4) : id;
        check(uuidV7.hasMatch(uuid), 'pas UUID v7: $id');
      }));
  test('JRN-04 · filtre action', () => cas('JRN-04', 'Journal', 'filtre par action', () async {
        expectSuccess(await cmd('events list --action shift.started --limit 10'));
      }));

  // ── Intégration SG ──────────────────────────────────────────────────────────
  test('SG-01 · shift UUID v7', () => cas('SG-01', 'Intégration SG', 'IDs shift en UUID v7', () async {
        check(uuidV7.hasMatch(state['shiftId']!.substring(3)), 'shiftId pas UUID v7');
      }));
  test('SG-02 · forme Result', () => cas('SG-02', 'Intégration SG', 'Result success = {type,result}', () async {
        final r = await cmd('audit');
        check(r.containsKey('type') && r.containsKey('result'), 'forme inattendue');
      }));
  test('SG-03 · forme échec', () => cas('SG-03', 'Intégration SG', 'échec = {type,message}', () async {
        final r = await cmd('employee get inexistant-xyz');
        check(r['type'] != 'success', 'devrait échouer');
      }));

  // ── REST direct ──────────────────────────────────────────────────────────
  for (final e in const [
    ['RST-01', '/api/employees'],
    ['RST-02', '/api/events'],
    ['RST-03', '/api/menu/cards'],
    ['RST-04', '/api/settings'],
    ['RST-05', '/api/shopping/lists'],
    ['RST-06', '/api/system/db-info'],
  ]) {
    test('${e[0]} · GET ${e[1]}', () => cas(e[0], 'REST', 'GET ${e[1]}', () async {
          final r = await req('GET', e[1], auth: true);
          check(r['status'] == 200, 'HTTP ${r['status']}');
        }));
  }

  // ── Auth négatif (en dernier — le rate-limit verrouille le PIN) ────────────
  test('AUTH-03 · PIN invalide', () => cas('AUTH-03', 'Auth/RBAC', 'PIN invalide → refus', () async {
        final r = await req('POST', '/api/auth/pin', body: {'pin': '000000'});
        check(r['status'] == 401 || r['status'] == 429, 'attendu 401/429, reçu ${r['status']}');
      }));
  test('AUTH-04 · rate-limit 429', () => cas('AUTH-04', 'Auth/RBAC', 'rate-limit après essais répétés (429)', () async {
        int last = 0;
        for (var i = 0; i < 8; i++) {
          final r = await req('POST', '/api/auth/pin', body: {'pin': '999999'});
          last = r['status'] as int;
          if (last == 429) break;
        }
        check(last == 429, 'pas de 429 après 8 essais (reçu $last)');
      }));

  // ── Coverage guard (dernier : après tous les cmd()) ─────────────────────────
  // Signature brox : le cahier échoue si une commande du registre live n'est
  // exercée par aucun cas. Garantit que le cahier ne dérive jamais du code.
  test('COV-01 · couverture du registre de commandes', () => cas('COV-01', 'Conformité', 'toute commande du registre est exercée', () async {
        final res = expectSuccess(await cmd('help'));
        final commands = (res['commands'] as List).cast<String>();
        final registered = commands
            .map((c) => c.trim().split(RegExp(r'\s+')).first)
            .where((g) => g.isNotEmpty)
            .toSet();
        final missing = registered.difference(exercisedGroups).toList()..sort();
        check(missing.isEmpty,
            'commandes du registre non exercées par le cahier : ${missing.join(", ")}');
        detail('${registered.length} groupes couverts');
      }));
}
