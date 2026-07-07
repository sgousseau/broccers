import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';

/// Rend le chargement de SQLite robuste sous Linux.
///
/// Le binding Dart `sqlite3` charge par défaut `libsqlite3.so` (fourni par le
/// paquet `-dev`). Les runtimes minimalistes (Debian slim, machines de dev)
/// n'installent souvent que `libsqlite3.so.0`. On enregistre un override qui
/// tente le nom non versionné puis retombe sur `.so.0` — supprime le besoin de
/// symlink Docker / `LD_LIBRARY_PATH`.
///
/// Idempotent et sans effet hors Linux (macOS/Windows gardent leur résolution).
void applySqliteLinuxFallback() {
  if (!Platform.isLinux) return;
  open.overrideFor(OperatingSystem.linux, () {
    for (final name in const ['libsqlite3.so', 'libsqlite3.so.0']) {
      try {
        return DynamicLibrary.open(name);
      } catch (_) {
        // essaie le suivant
      }
    }
    // Laisse remonter l'erreur d'origine (nom canonique).
    return DynamicLibrary.open('libsqlite3.so');
  });
}
