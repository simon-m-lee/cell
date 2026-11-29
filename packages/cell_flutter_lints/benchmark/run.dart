// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_flutter_lints regression budgets.
//
// Run from packages/cell_flutter_lints:
//
//   dart run benchmark/run.dart
//
// A lint package's public product is the custom_lint pass itself, so the
// budget measures the real workflow: `dart run custom_lint` over the
// package's example/ fixture corpus. Methodology: 1 unmeasured warmup,
// then the median of 3 runs (CLI startup dominates, so fewer samples).
library;

import 'dart:convert';
import 'dart:io';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  final sampleUs = await medianOf3(lintExamplePass);
  final budget = budgets['lint_example'] ??
      <String, Object?>{'ceilingMicros': null, 'allowance': 1.0};
  final ceiling = budget['ceilingMicros'] as int?;
  final allowance = (budget['allowance'] as num?)?.toDouble() ??
        (sampleUs < 1000 ? 2.5 : 1.15); // scheduler slack policy
  if (ceiling == null) {
    budgets['lint_example'] = {
      'ceilingMicros': sampleUs,
      'allowance': allowance,
    };
    print('lint_example: measured ${sampleUs}us (recorded)');
  } else if (sampleUs > ceiling * allowance) {
    print('lint_example: ${sampleUs}us > ${ceiling}us * $allowance');
    failed = true;
  } else {
    print('lint_example: ${sampleUs}us <= ${ceiling}us');
  }

  file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(budgets)}\n');
  if (failed) {
    exitCode = 1;
  }
}

Future<int> lintExamplePass() async {
  final exampleDir = Directory('${Directory.current.path}${Platform.pathSeparator}example');
  final stopwatch = Stopwatch()..start();
  final result = await Process.run(
    'dart',
    ['run', 'custom_lint', '--no-fatal-infos', '--no-fatal-warnings'],
    workingDirectory: exampleDir.path,
  );
  stopwatch.stop();
  if (result.exitCode != 0) {
    throw StateError(
        'custom_lint failed (exit ${result.exitCode}):\n${result.stdout}\n${result.stderr}');
  }
  return stopwatch.elapsedMicroseconds;
}

Future<int> medianOf3(Future<int> Function() measure) async {
  await measure(); // unmeasured warmup
  final samples = <int>[];
  for (var i = 0; i < 3; i++) {
    samples.add(await measure());
  }
  samples.sort();
  return samples[1];
}
