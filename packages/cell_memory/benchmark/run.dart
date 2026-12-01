// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_memory regression budgets.
//
// Run from packages/cell_memory (NOT `dart test` — the test runner enables
// debug asserts):
//
//   dart run benchmark/run.dart
//
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
// A null ceiling in benchmark/regression-budgets.json means this run
// measures, writes the number, and exits 0. A number means exit 1 when
// the sample is greater than ceiling * allowance. Nobody edits a number
// by hand after that. Every measurement uses only the public API surface.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  final samples = <String, int>{};
  for (final entry in {
    'open_close_round_trip': measureOpenCloseRoundTrip,
    'store_cas_write': measureStoreCasWrite,
  }.entries) {
    final sampleUs = await medianOf9(entry.value);
    samples[entry.key] = sampleUs;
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

Future<int> measureOpenCloseRoundTrip() async {
  final store = InMemoryMemoryStore();
  final stopwatch = Stopwatch()..start();
  final domain = Cell.state<int>(initial: 0);
  final cell = await MemoryCell.open<int>(
    domain.cell,
    record: MemoryRecord<int>(
      id: 'bench.open',
      store: store,
      codec: JsonMemoryCodec<int>.identity(),
    ),
    lifecycle: MemoryLifecycle<int>(hydrate: (value) => true),
  );
  await cell.close();
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

Future<int> measureStoreCasWrite() async {
  final store = InMemoryMemoryStore();
  final stopwatch = Stopwatch()..start();
  final draft = MemoryDraft(
    id: 'bench.cas',
    generation: '0' * 32,
    codec: 'json',
    codecVersion: 1,
    payload: jsonDecode('{"value": 1}'),
  );
  await store.write(draft);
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
