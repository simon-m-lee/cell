// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Textual codemods for the 1.2.0 → 2.0.0 migration.
///
/// The transforms are deliberately textual and idempotent: running the
/// pipeline twice produces the same output as running it once, because
/// each transform's preconditions (a missing devtools import; a
/// `.where(...)` filter) stop matching after the first pass.
library;

const _devtoolsSymbols = [
  'CellRegistry',
  'CellRegistryEntry',
  'CellPulseRecord',
  'CellInspectorOverlay',
  'CellFlutterDevTools',
];

const _cellFlutterImport = "import 'package:cell_flutter/cell_flutter.dart';";
const _devtoolsImport = "import 'package:cell_flutter/devtools.dart';";

final _errorFilter = RegExp(
  r"([\w.()]+)\.pulses\s*\.where\s*\(\s*\(\s*(\w+)\s*\)\s*=>\s*\2\.type\s*==\s*[\x27\x22]error[\x27\x22]\s*\)",
);

/// The result of transforming one file.
class TransformResult {
  /// Creates a result carrying the [original] source, the [transformed]
  /// source, and the rules that [appliedRules] changed.
  TransformResult(this.original, this.transformed, this.appliedRules);

  /// The source before any transform ran.
  final String original;

  /// The source after every transform ran.
  final String transformed;

  /// The names of the rules that modified the source.
  final List<String> appliedRules;

  /// Whether any rule changed the source.
  bool get changed => original != transformed;
}

/// Applies every codemod to [source]. Idempotent.
TransformResult transformSource(String source) {
  var output = source;
  final applied = <String>[];

  // devtools_barrel_import: only when the file actually uses the DevTools
  // symbols through the main barrel and lacks the dedicated import.
  if (output.contains(_cellFlutterImport) &&
      !output.contains(_devtoolsImport) &&
      _devtoolsSymbols.any(output.contains)) {
    final newline = output.contains('\r\n') ? '\r\n' : '\n';
    output = output.replaceFirst(
      _cellFlutterImport,
      '$_cellFlutterImport$newline$_devtoolsImport',
    );
    applied.add('devtools_barrel_import');
  }

  // record_error_pulses: the 1.x error-type filter workaround.
  if (_errorFilter.hasMatch(output)) {
    output = output.replaceAllMapped(_errorFilter, (match) {
      return '${match.group(1)}.recordErrorPulses()';
    });
    applied.add('record_error_pulses');
  }

  return TransformResult(source, output, applied);
}

/// A minimal unified-style diff over lines (LCS), for review-before-apply.
String unifiedDiff(String before, String after, {String label = 'file'}) {
  final a = before.split('\n');
  final b = after.split('\n');
  if (identical(before, after)) return '';

  // LCS table.
  final table = List.generate(
    a.length + 1,
    (_) => List.filled(b.length + 1, 0),
  );
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      table[i][j] = a[i] == b[j]
          ? table[i + 1][j + 1] + 1
          : (table[i + 1][j] > table[i][j + 1]
              ? table[i + 1][j]
              : table[i][j + 1]);
    }
  }

  final lines = <String>[];
  var i = 0;
  var j = 0;
  var hunkStart = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] == b[j]) {
      i++;
      j++;
    } else {
      lines.add('--- $label (original)');
      lines.add('+++ $label (transformed)');
      var from = i;
      final removed = <String>[];
      while (i < a.length && (j >= b.length || a[i] != b[j])) {
        removed.add('-${a[i]}');
        i++;
      }
      final added = <String>[];
      while (j < b.length && (i >= a.length || a[i] != b[j])) {
        added.add('+${b[j]}');
        j++;
      }
      lines.add('@@ -$from +${j - added.length} @@');
      lines.addAll(removed);
      lines.addAll(added);
      hunkStart = i;
      if (hunkStart == 0) hunkStart = 1;
    }
  }
  if (lines.isEmpty && before != after) {
    // Degenerate fallback (should not happen with the LCS loop above).
    lines.add('--- $label (original)');
    lines.add('+++ $label (transformed)');
  }
  return lines.join('\n');
}
