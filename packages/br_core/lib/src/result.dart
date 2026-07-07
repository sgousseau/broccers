// br_core — Result : désormais fourni par sg_core (pure-Dart depuis 2026-07-07).
// On ré-exporte le type canonique et on ajoute un alias de compat historique.
//
// sg_core.Result<T, E extends SgFailure> expose : when / fold / map / flatMap /
// recover / tryAsync / trySync / isSuccess / isFailure / valueOrNull /
// failureOrNull. br_core utilisait historiquement `errorOrNull` → alias fourni.

import 'package:sg_core/sg_core.dart';

export 'package:sg_core/sg_core.dart' show Result, Success, Failure;

/// Compat br_core : alias historique de [Result.failureOrNull].
extension BrResultErrorOrNull<T, E extends SgFailure> on Result<T, E> {
  E? get errorOrNull => failureOrNull;
}
