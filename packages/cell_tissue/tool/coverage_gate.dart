// Coverage gate — reads `build/coverage/lcov.info` and asserts
// per-file line coverage thresholds. Run after:
//
//     dart test --coverage=build/coverage --tags codec
//     dart run coverage:format_coverage --lcov \
//         --in=build/coverage --out=build/coverage/lcov.info \
//         --packages=.dart_tool/package_config.json --report-on=lib
//
// Threshold policy: stable floors for the three codec files.
// Never regress.

import 'dart:io';

const thresholds = <String, double>{
  // Stable floors.
  // Raise them deliberately when coverage improves.
  'lib/src/codec/tissue_codec.dart': 0.70,
  'lib/src/codec/tissue_resolvers.dart': 0.84,
  'lib/src/codec/tissue_sentinels.dart': 0.25,
};

void main() {
  final lcov = File('build/coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln('coverage_gate: build/coverage/lcov.info not found — run '
        '`dart test --coverage=build/coverage --tags codec` first.');
    exitCode = 2;
    return;
  }

  final coverage = parseLcov(lcov.readAsLinesSync());
  var failed = false;
  for (final entry in thresholds.entries) {
    final stats = coverage[entry.key];
    final ratio = stats == null || stats.$1 == 0 ? 0.0 : stats.$2 / stats.$1;
    final status = ratio >= entry.value ? 'ok ' : 'LOW';
    if (ratio < entry.value) failed = true;
    stdout.writeln('[$status] ${entry.key}: '
        '${(ratio * 100).toStringAsFixed(1)}% (threshold '
        '${(entry.value * 100).toStringAsFixed(0)}%)');
  }
  exitCode = failed ? 1 : 0;
}

/// Parses lcov into `Map<file, (foundLines, hitLines)>`.
Map<String, (int, int)> parseLcov(List<String> lines) {
  final out = <String, (int, int)>{};
  var current = '';
  for (final line in lines) {
    if (line.startsWith('SF:')) {
      current = _normalize(line.substring(3));
      out[current] = (0, 0);
    } else if (line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      final hits = int.parse(parts[1]);
      final (found, hit) = out[current] ?? (0, 0);
      out[current] = (found + 1, hit + (hits > 0 ? 1 : 0));
    }
  }
  return out;
}

/// Normalizes an lcov source path to the package-relative `lib/...` form
/// (Windows backslashes → forward slashes, absolute prefix stripped).
String _normalize(String path) {
  var normalized = path.replaceAll('\\', '/');
  final libIndex = normalized.indexOf('/lib/');
  if (libIndex >= 0) normalized = normalized.substring(libIndex + 1);
  return normalized;
}
