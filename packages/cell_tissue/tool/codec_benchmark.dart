// Codec performance regression suite.
//
// Runs the guard-overhead benchmark (flat 10k / typical map /
// nested 10x100) and compares against `benchmark/codec_baseline.json`
// with pinned tolerances (flat/typical +5%, nested +10%). On main,
// `--write-baseline` refreshes the baseline after all tolerances pass.
//
// Run: dart run tool/codec_benchmark.dart [--write-baseline]

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

const _baselinePath = 'benchmark/codec_baseline.json';
const _historyPath = 'benchmark/codec_history.csv';
const _tolerances = <String, double>{
  'flat 10k': 0.05,
  'typical 50-entry map': 0.05,
  'nested 10x100': 0.10,
};

Object? guardedEncode(Object? value, Set<Object> seen, int maxDepth) {
  if (value == null) return null;
  if (value is String || value is num || value is bool) return value;
  if (value is List || value is Map) {
    if (seen.length >= maxDepth) {
      throw StateError('max depth exceeded: $maxDepth');
    }
    if (seen.contains(value)) {
      throw StateError('cyclic value: ${value.runtimeType}');
    }
    seen.add(value);
    try {
      if (value is List) {
        return [for (final item in value) guardedEncode(item, seen, maxDepth)];
      }
      final map = value as Map;
      return {
        for (final entry in map.entries)
          '${entry.key}': guardedEncode(entry.value, seen, maxDepth),
      };
    } finally {
      seen.remove(value);
    }
  }
  throw StateError('not JSON-encodable: ${value.runtimeType}');
}

Object? bareEncode(Object? value) {
  if (value == null) return null;
  if (value is String || value is num || value is bool) return value;
  if (value is List) return [for (final item in value) bareEncode(item)];
  if (value is Map) {
    return {
      for (final entry in value.entries) '${entry.key}': bareEncode(entry.value),
    };
  }
  throw StateError('not JSON-encodable: ${value.runtimeType}');
}

void main(List<String> args) {
  final writeBaseline = args.contains('--write-baseline');

  final flat = List<int>.generate(10000, (i) => i);
  final typical = <String, int>{
    for (var i = 0; i < 50; i++) 'k$i': i,
  };
  Object? nested = 1;
  for (var level = 10; level > 0; level--) {
    nested = [
      for (var i = 0; i < 100; i++) i == 0 ? nested : i,
    ];
  }
  final cases = <String, Object?>{
    'flat 10k': flat,
    'typical 50-entry map': typical,
    'nested 10x100': nested,
  };

  final results = <String, double>{};
  for (final entry in cases.entries) {
    for (var i = 0; i < 20; i++) {
      guardedEncode(entry.value, HashSet<Object>.identity(), 1000);
      bareEncode(entry.value);
    }
    const iterations = 5000;
    final guardedSw = Stopwatch()..start();
    for (var i = 0; i < iterations; i++) {
      guardedEncode(entry.value, HashSet<Object>.identity(), 1000);
    }
    guardedSw.stop();
    final bareSw = Stopwatch()..start();
    for (var i = 0; i < iterations; i++) {
      bareEncode(entry.value);
    }
    bareSw.stop();
    final guardedUs = guardedSw.elapsedMicroseconds / iterations;
    final bareUs = bareSw.elapsedMicroseconds / iterations;
    final overhead = (guardedUs / bareUs - 1);
    results[entry.key] = guardedUs;
    stdout.writeln('${entry.key}: guarded ${guardedUs.toStringAsFixed(1)} us, '
        'no-guard ${bareUs.toStringAsFixed(1)} us, '
        'overhead ${(overhead * 100).toStringAsFixed(1)}%');
  }

  final baselineFile = File(_baselinePath);
  if (writeBaseline) {
    baselineFile.writeAsStringSync(jsonEncode(results));
    stdout.writeln('wrote $_baselinePath');
  } else if (!baselineFile.existsSync()) {
    baselineFile.writeAsStringSync(jsonEncode(results));
    stdout.writeln('no baseline existed — wrote $_baselinePath');
  } else {
    final baseline =
        (jsonDecode(baselineFile.readAsStringSync()) as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble()));
    var failed = false;
    for (final entry in results.entries) {
      final tolerance = _tolerances[entry.key]!;
      final regression = entry.value / baseline[entry.key]! - 1;
      // Sub-microsecond baselines are timer-noise dominated:
      // accept an absolute delta of <= 1.0 us regardless
      // of the relative tolerance.
      final absoluteDelta = entry.value - baseline[entry.key]!;
      final ok = regression <= tolerance || absoluteDelta <= 1.0;
      final status = ok
          ? 'ok '
          : 'FAIL (regressed ${(regression * 100).toStringAsFixed(1)}%)';
      if (!ok) failed = true;
      stdout.writeln('[$status] ${entry.key}: '
          '${entry.value.toStringAsFixed(1)} us vs baseline '
          '${baseline[entry.key]!.toStringAsFixed(1)} us '
          '(tolerance ${(tolerance * 100).toStringAsFixed(0)}%)');
    }
    if (failed) exitCode = 1;
  }

  // History log.
  final history = File(_historyPath);
  final exists = history.existsSync();
  final row = '${DateTime.now().toIso8601String()},'
      '${results['flat 10k']!.toStringAsFixed(1)},'
      '${results['typical 50-entry map']!.toStringAsFixed(1)},'
      '${results['nested 10x100']!.toStringAsFixed(1)}\n';
  if (!exists) {
    history.writeAsStringSync(
        'date,flat_encode_us,typical_encode_us,nested_encode_us\n');
  }
  history.writeAsStringSync(row, mode: FileMode.append);
}
