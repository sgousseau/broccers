// Cahier de test — surface GUI (Flutter), golden widgets HEADLESS.
//
// Vérifiable sans chromedriver : `flutter test` pcompose les vrais widgets
// br_web/sg_ui avec des données domaine (le « in »), l'UI rend (le « out »), on
// vérifie que la donnée pilotée est LUE (find.text) et on capture une preuve
// visuelle (matchesGoldenFile → PNG). Complète la surface TUI du cahier.
//
// (Re)générer les goldens : flutter test --update-goldens packages/br_web

import 'package:br_core/br_core.dart';
import 'package:br_web/main.dart' show BrocBrand;
import 'package:br_web/src/br_sg.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:sg_analytics/sg_analytics.dart';

SgEmployee _emp(String id, String name, Set<SgEmployeeRole> roles,
        SgEmployeeRole def, double hours) =>
    SgEmployee(
      id: id,
      name: name,
      roles: roles,
      defaultRole: def,
      contractedHours: hours,
      kioskName: name.split(' ').first,
    );

Widget _rosterApp(List<SgEmployee> employees) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: SgApp.defaultBrocTheme(),
      home: Scaffold(
        appBar: AppBar(title: const Text('Équipe — Broccers')),
        body: employees.isEmpty
            ? const SgEmptyState(
                icon: Icons.people_outline,
                title: 'Aucun employé',
                subtitle: 'Ajoute un membre via `br employee create …`',
              )
            : ListView(
                children: [
                  for (final e in employees)
                    SgListCard(
                      leading: CircleAvatar(
                        backgroundColor: BrocBrand.brocRed,
                        child: Text(e.name.isNotEmpty ? e.name[0] : '?'),
                      ),
                      title: Text(e.name),
                      subtitle: Text(e.roles.map((r) => r.label).join(', ')),
                      trailing: e.defaultRole != null
                          ? Chip(label: Text(e.defaultRole!.label))
                          : null,
                    ),
                ],
              ),
      ),
    );

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Formulaire « créer un employé » avec les vrais composants (SgTextField +
/// SgButton) et **tracking analytics réel** : au clic, on `track()` l'événement.
class _CreateForm extends StatefulWidget {
  final SgAnalyticsCollector analytics; // injecté (pas de singleton)
  const _CreateForm({required this.analytics});
  @override
  State<_CreateForm> createState() => _CreateFormState();
}

class _CreateFormState extends State<_CreateForm> {
  final _ctrl = TextEditingController();
  String? _created;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nouvel employé')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SgTextField(controller: _ctrl, label: 'Nom de l\'employé'),
              const SizedBox(height: 12),
              SgButton(
                label: 'Créer',
                icon: Icons.person_add,
                onPressed: () {
                  final name = _ctrl.text.trim();
                  // ANALYTICS : via le collector INJECTÉ (isolé, testable).
                  widget.analytics.track(
                    'broccers:employee:create:click',
                    data: {'name': name},
                  );
                  setState(() => _created = name);
                },
              ),
              if (_created != null) ...[
                const SizedBox(height: 16),
                Text('Créé : $_created',
                    style: const TextStyle(
                        color: BrocBrand.brocYellow,
                        fontWeight: FontWeight.bold)),
              ],
            ],
          ),
        ),
      );
}

Widget _formApp(SgAnalyticsCollector analytics) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: SgApp.defaultBrocTheme(),
      home: _CreateForm(analytics: analytics),
    );

void main() {
  setUpAll(() async {
    // Charge les vraies polices → texte lisible dans les goldens (preuve visuelle).
    await loadAppFonts();
  });

  testWidgets('GUI-01 · roster : la carte employé lit et affiche la donnée', (tester) async {
    _size(tester);
    final employees = [
      _emp('emp-1', 'Marie Cook', {SgEmployeeRole.cook, SgEmployeeRole.server},
          SgEmployeeRole.cook, 35),
      _emp('emp-2', 'Paul Serveur', {SgEmployeeRole.server},
          SgEmployeeRole.server, 20),
    ];
    await tester.pumpWidget(_rosterApp(employees));
    await tester.pumpAndSettle();

    // Preuve de LECTURE des composants UI (bidirectionnalité in→out) :
    // la donnée injectée apparaît rendue dans les widgets.
    expect(find.text('Marie Cook'), findsOneWidget);
    expect(find.text('Paul Serveur'), findsOneWidget);
    expect(find.text('Cuisinier, Serveur'), findsOneWidget);
    expect(find.byType(SgListCard), findsNWidgets(2));

    // Preuve visuelle (screenshot golden).
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/gui-employee-roster.png'),
    );
  });

  testWidgets('GUI-02 · état vide : SgEmptyState rendu', (tester) async {
    _size(tester);
    await tester.pumpWidget(_rosterApp(const []));
    await tester.pumpAndSettle();

    expect(find.text('Aucun employé'), findsOneWidget);
    expect(find.byType(SgEmptyState), findsOneWidget);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/gui-empty-roster.png'),
    );
  });

  testWidgets('GUI-03 · clic bouton → analytics répond → screenshot (in→out)', (tester) async {
    _size(tester);
    // Collector INJECTÉ (instance isolée — pas de singleton, pas de reset global).
    final collector = SgAnalyticsCollector();
    await tester.pumpWidget(_formApp(collector));
    await tester.pumpAndSettle();

    // INPUT : l'utilisateur saisit puis clique le vrai bouton.
    await tester.enterText(find.byType(TextField), 'Marie Cook');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    // L'ANALYTICS a répondu correctement (le sink injecté a enregistré l'interaction).
    final events = collector.recentEvents
        .where((e) => e.uri == 'broccers:employee:create:click')
        .toList();
    expect(events, isNotEmpty, reason: 'analytics n\'a pas enregistré le clic');
    expect(events.last.data['name'], 'Marie Cook');

    // OUT visuel (l'UI a réagi) + preuve screenshot.
    expect(find.text('Créé : Marie Cook'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/gui-create-analytics.png'),
    );
  });
}
