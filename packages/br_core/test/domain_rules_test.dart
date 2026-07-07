// Tests unitaires des règles métier INVIOLABLES de Broccers (droit du travail
// FR sur les pauses + intégration sg_core horloge/UUID v7). Complète
// entities_test.dart (rôles, shifts) et result_test.dart (Result/SgFailure).

import 'dart:typed_data';

import 'package:br_core/br_core.dart';
import 'package:test/test.dart';

void main() {
  group('Pauses — droit du travail FR', () {
    test('pause légale = 20 min par défaut (référence légale)', () {
      expect(SgBreakType.legal.defaultDuration, const Duration(minutes: 20));
    });
    test('déjeuner = 45 min, pause rapide = 10 min', () {
      expect(SgBreakType.lunch.defaultDuration, const Duration(minutes: 45));
      expect(SgBreakType.quick.defaultDuration, const Duration(minutes: 10));
    });

    test('pause légale de 15 min → NON conforme (isShorterThanExpected)', () {
      final start = DateTime.utc(2026, 7, 7, 9);
      final b = SgBreak.start(
        id: 'brk-1',
        employeeId: 'emp-1',
        shiftId: 'sh-1',
        type: SgBreakType.legal,
        startedAt: start,
      ).end(at: start.add(const Duration(minutes: 15)));
      expect(b.isShorterThanExpected, isTrue,
          reason: '15 < 20 min → alerte manager (observability bienveillante)');
      expect(b.duration, const Duration(minutes: 15));
    });

    test('pause légale de 22 min → conforme', () {
      final start = DateTime.utc(2026, 7, 7, 9);
      final b = SgBreak.start(
        id: 'brk-2',
        employeeId: 'emp-1',
        shiftId: 'sh-1',
        type: SgBreakType.legal,
        startedAt: start,
      ).end(at: start.add(const Duration(minutes: 22)));
      expect(b.isShorterThanExpected, isFalse);
    });

    test('pause active (non terminée) n\'est jamais flaggée trop courte', () {
      final b = SgBreak.start(
        id: 'brk-3',
        employeeId: 'emp-1',
        shiftId: 'sh-1',
        type: SgBreakType.legal,
        startedAt: DateTime.utc(2026, 7, 7, 9),
      );
      expect(b.isActive, isTrue);
      expect(b.isShorterThanExpected, isFalse);
    });
  });

  group('Intégration sg_core — horloge & UUID v7', () {
    test('SgFixedClock rend le temps déterministe', () {
      final clock = SgFixedClock(DateTime.utc(2026, 7, 7, 9));
      expect(clock.now(), DateTime.utc(2026, 7, 7, 9));
      clock.advance(const Duration(minutes: 20));
      expect(clock.now(), DateTime.utc(2026, 7, 7, 9, 20));
    });

    test('UUID v7 générés sont ordonnés dans le temps (triables)', () {
      final clock = SgFixedClock(DateTime.utc(2026, 1, 1));
      Uint8List zero(int n) => Uint8List(n);
      final gen = SgUuidV7(clock: clock, randomBytes: zero);
      final a = gen.next();
      clock.advance(const Duration(seconds: 1));
      final b = gen.next();
      expect(a.compareTo(b) < 0, isTrue,
          reason: 'ids d\'événements triables par date de création : $a < $b');
    });

    test('SgFixedIdPort produit des ids déterministes pour les tests', () {
      final ids = SgFixedIdPort('evt');
      expect(ids.next(), 'evt-000001');
      expect(ids.next(), 'evt-000002');
    });
  });

  group('Failures — hiérarchie SG', () {
    test('SgBrocRateLimitFailure est bien un SgBrocFailure/SgFailure', () {
      const f = SgBrocRateLimitFailure('trop de tentatives');
      expect(f, isA<SgBrocFailure>());
      expect(f, isA<SgFailure>());
    });
    test('cause préservée sur les failures génériques', () {
      final f = SgNetworkFailure('timeout', cause: StateError('x'));
      expect(f.cause, isA<StateError>());
    });
  });
}
