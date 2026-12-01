// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_memory_sqlite regression budgets.
//
// Run under the Flutter test harness (this package's barrel imports
// Flutter):
//
//   flutter test benchmark/run_test.dart
//
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
// A null ceiling in benchmark/regression-budgets.json means this run
// measures, writes the number, and exits 0. A number means exit 1 when
// the sample is greater than ceiling * allowance. Nobody edits a number
// by hand after that.
//
// Every measurement uses only the public API surface: one write + one
// read round trip through an open SqliteMemoryStore on an in-memory
// database.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  final store = await SqliteMemoryStore.open(path: inMemoryDatabasePath);

  var failed = false;
  for (final entry in <String, Future<int> Function()>{
    'write_read_round_trip': () => measureWriteReadRoundTrip(store),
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
  await store.close();
  file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(budgets),
  );
  if (failed) {
    exitCode = 1;
  }
}

int _sample = 0;

Future<int> measureWriteReadRoundTrip(SqliteMemoryStore store) async {
  final id = 'bench-${_sample++}';
  final stopwatch = Stopwatch()..start();
  await store.write(MemoryDraft(
    id: id,
    payload: 'payload-$id',
    codec: 'json',
    codecVersion: 1,
  ));
  await store.read(id);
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
