// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_tissue_memory regression budgets.
//
// Run from packages/cell_tissue_memory (NOT `dart test` — the test
// runner enables debug asserts):
//
//   dart run benchmark/run.dart
//
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
// A null ceiling in benchmark/regression-budgets.json means this run
// measures, writes the number, and exits 0. A number means exit 1 when
// the sample is greater than ceiling * allowance. Nobody edits a number
// by hand after that.
//
// Every measurement uses only the public API surface: the headline
// operation is hydrating a governed TissueList from a MemoryRecord.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_tissue_memory/cell_tissue_memory.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  for (final entry in <String, Future<int> Function()>{
    'open_restore_round_trip': measureOpenRestoreRoundTrip,
  }.entries) {
    final sampleUs = await medianOf9(entry.value);
    final budget = budgets[entry.key] ??
        <String, Object?>{'ceilingMicros': null, 'allowance': 2.5};
    final ceiling = budget['ceilingMicros'] as int?;
    final allowance =
        (budget['allowance'] as num?)?.toDouble() ?? 2.5;
    stdout.writeln('${entry.key}: $sampleUs us');
    if (ceiling == null) {
      budget['ceilingMicros'] = sampleUs;
    } else if (sampleUs > (ceiling * allowance).ceil()) {
      stderr.writeln(
        '${entry.key}: $sampleUs us exceeds the budget '
        '$ceiling us * $allowance',
      );
      failed = true;
    }
  }
  file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(budgets),
  );
  if (failed) {
    exitCode = 1;
  }
}

/// Hydrates a governed list from a seeded store, then closes it.
Future<int> measureOpenRestoreRoundTrip() async {
  final stopwatch = Stopwatch()..start();
  final store = InMemoryMemoryStore();
  final codec = JsonListMemoryCodec<int>();
  await store.write(MemoryDraft(
    id: 'tasks',
    payload: <int>[for (var i = 0; i < 32; i++) i],
    codec: codec.name,
    codecVersion: codec.version,
  ));
  final source = TissueList.of(<int>[0]);
  final tissue = await MemoryTissue.openList<int>(
    source,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: store,
      codec: codec,
    ),
  );
  await tissue.close();
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

/// Median of 9 samples after 5 unmeasured warmups.
Future<int> medianOf9(Future<int> Function() sample) async {
  for (var i = 0; i < 5; i++) {
    await sample();
  }
  final samples = <int>[];
  for (var i = 0; i < 9; i++) {
    samples.add(await sample());
  }
  samples.sort();
  return samples[4];
}
