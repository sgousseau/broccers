import 'dart:io';

/// Capture visuelle des surfaces terminal (CLI/TUI) : convertit une frame ANSI
/// réelle en **SVG** « fenêtre terminal » — un vrai screenshot, pur Dart, sans
/// dépendance (pas de puppeteer/navigateur). Référencé par le canon comme
/// screenshot du cas → preuve que l'UI a bien lu/rendu les composants.

final RegExp _ansi = RegExp(r'\x1B\[[0-9;?]*[A-Za-z]');

String _xml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// Rend une frame ANSI en SVG (fond charbon, barre à 3 pastilles, monospace).
String ansiFrameToSvg(String frame, {String label = 'br-tui'}) {
  final lines = frame.replaceAll(_ansi, '').split('\n');
  const cw = 8.4, lh = 17.0, padX = 14.0, padTop = 40.0, padBottom = 14.0;
  final cols =
      lines.fold<int>(20, (m, l) => l.length > m ? l.length : m).clamp(20, 200);
  final w = (cols * cw + padX * 2).ceil();
  final h = (lines.length * lh + padTop + padBottom).ceil();
  final b = StringBuffer()
    ..writeln('<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" '
        'viewBox="0 0 $w $h" font-family="ui-monospace,Menlo,Consolas,monospace" font-size="12">')
    ..writeln('<rect width="$w" height="$h" rx="8" fill="#14100f"/>')
    ..writeln('<rect width="$w" height="28" rx="8" fill="#241b1b"/>')
    ..writeln('<circle cx="16" cy="14" r="5" fill="#ff5f56"/>'
        '<circle cx="34" cy="14" r="5" fill="#ffbd2e"/>'
        '<circle cx="52" cy="14" r="5" fill="#27c93f"/>')
    ..writeln('<text x="${w / 2}" y="18" text-anchor="middle" fill="#8a7f7f">'
        '${_xml(label)}</text>');
  var y = padTop;
  for (final line in lines) {
    if (line.isNotEmpty) {
      b.writeln('<text x="$padX" y="${y.toStringAsFixed(0)}" '
          'fill="#f5ebd6" xml:space="preserve">${_xml(line)}</text>');
    }
    y += lh;
  }
  b.writeln('</svg>');
  return b.toString();
}

/// Écrit un screenshot dans `<outDir>/cahier-shots/<fileName>`.
Future<void> writeShot(String outDir, String fileName, String content) async {
  final dir = Directory('$outDir/cahier-shots');
  await dir.create(recursive: true);
  await File('${dir.path}/$fileName').writeAsString(content);
}
