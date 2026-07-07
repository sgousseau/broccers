// br_core — Horloge : fournie par sg_core (pure-Dart) depuis 2026-07-07.
// On ré-exporte le contrat canonique + adapters, et on garde `SystemClockPort`
// comme alias de compat pour le code existant.
//
// Gain : `SgFixedClock` (sg_core) devient disponible pour des tests à temps
// déterministe, conformément à la convention SG (une seule source du temps).

export 'package:sg_core/sg_core.dart'
    show
        SgClockPort,
        SgSystemClock,
        SgFixedClock,
        SgIdPort,
        SgUuidV7,
        SgFixedIdPort;

import 'package:sg_core/sg_core.dart';

/// Compat br_core : ancien nom de [SgSystemClock] (horloge système réelle).
typedef SystemClockPort = SgSystemClock;
