// br_core — Failures. La base étend désormais `sg_core.SgFailure` (pure-Dart),
// tout en conservant le paramètre `cause` historique de br_core. Ainsi
// `Result<T, SgFailure>` (br) satisfait la contrainte `E extends SgFailure` de
// sg_core, et toutes les sous-classes Sg*Failure/SgBroc*Failure restent inchangées.

import 'package:meta/meta.dart';
import 'package:sg_core/sg_core.dart' as sg;

/// Base des échecs Broccers — sous-type de [sg.SgFailure].
///
/// Conserve `cause` (objet source de l'erreur) en plus des champs sg_core
/// (`code`, `stackTrace`, `metadata`). Reste `Sg`-préfixée (règle SG br_core).
@immutable
abstract class SgFailure extends sg.SgFailure {
  final Object? cause;
  const SgFailure(super.message, {this.cause});

  @override
  String toString() =>
      '$runtimeType: $message${cause != null ? ' (cause: $cause)' : ''}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other.runtimeType == runtimeType &&
          other is SgFailure &&
          other.message == message);

  @override
  int get hashCode => Object.hash(runtimeType, message);
}

// === Generic (alignés sg_core) ===

final class SgValidationFailure extends SgFailure {
  const SgValidationFailure(super.message, {super.cause});
}
final class SgDatabaseFailure extends SgFailure {
  const SgDatabaseFailure(super.message, {super.cause});
}
final class SgNetworkFailure extends SgFailure {
  const SgNetworkFailure(super.message, {super.cause});
}
final class SgNotFoundFailure extends SgFailure {
  const SgNotFoundFailure(super.message, {super.cause});
}
final class SgPermissionFailure extends SgFailure {
  const SgPermissionFailure(super.message, {super.cause});
}
final class SgFileSystemFailure extends SgFailure {
  const SgFileSystemFailure(super.message, {super.cause});
}
final class SgParseFailure extends SgFailure {
  const SgParseFailure(super.message, {super.cause});
}
final class SgUnexpectedFailure extends SgFailure {
  const SgUnexpectedFailure(super.message, {super.cause});
}

// === Broccers-specific ===

abstract base class SgBrocFailure extends SgFailure {
  const SgBrocFailure(super.message, {super.cause});
}

final class SgBrocAuthFailure extends SgBrocFailure {
  const SgBrocAuthFailure(super.message, {super.cause});
}

final class SgBrocPdfFailure extends SgBrocFailure {
  const SgBrocPdfFailure(super.message, {super.cause});
}

final class SgBrocQuestionFailure extends SgBrocFailure {
  const SgBrocQuestionFailure(super.message, {super.cause});
}

final class SgBrocComplianceFailure extends SgBrocFailure {
  const SgBrocComplianceFailure(super.message, {super.cause});
}

final class SgBrocKioskFailure extends SgBrocFailure {
  const SgBrocKioskFailure(super.message, {super.cause});
}

final class SgBrocStateFailure extends SgBrocFailure {
  const SgBrocStateFailure(super.message, {super.cause});
}

final class SgBrocHourlyRateFailure extends SgBrocFailure {
  const SgBrocHourlyRateFailure(super.message, {super.cause});
}

final class SgBrocConsumptionFailure extends SgBrocFailure {
  const SgBrocConsumptionFailure(super.message, {super.cause});
}

/// Trop de tentatives (rate-limit). Distinct de l'échec d'auth simple pour
/// exposer un HTTP 429 (Too Many Requests) plutôt qu'un 401.
final class SgBrocRateLimitFailure extends SgBrocFailure {
  const SgBrocRateLimitFailure(super.message, {super.cause});
}
