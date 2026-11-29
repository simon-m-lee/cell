// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_flutter_persistence regression budgets.
//
// Run from packages/cell_flutter_persistence:
//
//   dart run benchmark/run.dart
//
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
// A null ceiling in benchmark/regression-budgets.json means this run
// measures, writes the number, and exits 0. Every measurement uses only
// the public API surface with the in-memory adapter (no platform channel).
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_flutter_persistence/cell_flutter_persistence.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  for (final entry in {
    'persisted_save_load': measurePersistedSaveLoad,
    'adapter_crud': measureAdapterCrud,
  }.entries) {
    final sampleUs = await medianOf9(entry.value);
    final budget = budgets[entry.key] ??
        <String, Object?>{'ceilingMicros': null, 'allowance': 1.0};
    final ceiling = budget['ceilingMicros'] as int?;
    final allowance = (budget['allowance'] as num?)?.toDouble() ??
        (sampleUs < 1000 ? 2.5 : 1.15); // scheduler slack policy
    if (ceiling == null) {
      budgets[entry.key] = {
        'ceilingMicros': sampleUs,
        'allowance': allowance,
      };
      print('${entry.key}: measured ${sampleUs}us (recorded)');
    } else if (sampleUs > ceiling * allowance) {
      print('${entry.key}: ${sampleUs}us > ${ceiling}us * $allowance');
      failed = true;
    } else {
      print('${entry.key}: ${sampleUs}us <= ${ceiling}us');
    }
  }

  file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(budgets)}\n');
  if (failed) {
    exitCode = 1;
  }
}

Future<int> measurePersistedSaveLoad() async {
  final adapter = InMemoryAdapter<String>();
  final persisted = persistedState<String>(
    restorationId: 'bench.counter',
    initial: '0',
    adapter: adapter,
  );
  final stopwatch = Stopwatch()..start();
  persisted.cell.value = '1';
  await persisted.persistNow();
  await persisted.load();
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

Future<int> measureAdapterCrud() async {
  final adapter = InMemoryAdapter<String>();
  final stopwatch = Stopwatch()..start();
  await adapter.write('bench.key', 'value');
  await adapter.read('bench.key');
  await adapter.delete('bench.key');
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

Future<int> medianOf9(Future<int> Function() measure) async {
  for (var i = 0; i < 5; i++) {
    await measure();
  }
  final samples = <int>[];
  for (var i = 0; i < 9; i++) {
    samples.add(await measure());
  }
  samples.sort();
  return samples[4];
}
