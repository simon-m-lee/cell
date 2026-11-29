// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_memory_firebase regression budgets.
//
// Run from packages/cell_memory_firebase:
//
//   dart run benchmark/run.dart
//
// The store runs against the scripted in-memory Firestore double in
// benchmark/scripted_firestore.dart (the same double the unit tests use),
// so no emulator or network is involved. Methodology and budgets follow
// the cell_skin pattern: 5 warmups, median of 9, null ceiling records.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';

import 'scripted_firestore.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  for (final entry in {
    'store_write_read_round_trip': measureWriteReadRoundTrip,
    'store_remove_round_trip': measureRemoveRoundTrip,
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

Future<FirebaseMemoryStore> _openStore() async {
  final store = FirebaseMemoryStore(
    firestore: ScriptedFirestore(),
    uid: 'bench-user',
  );
  return store;
}

Future<int> measureWriteReadRoundTrip() async {
  final store = await _openStore();
  final stopwatch = Stopwatch()..start();
  final envelope = MemoryEnvelope(
    id: 'bench.wr',
    revision: 1,
    generation: '0' * 32,
    payload: jsonDecode('{"value": 1}'),
  );
  await store.write(envelope, expectedRevision: 0);
  await store.read('bench.wr');
  await store.close();
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

Future<int> measureRemoveRoundTrip() async {
  final store = await _openStore();
  final stopwatch = Stopwatch()..start();
  final envelope = MemoryEnvelope(
    id: 'bench.rm',
    revision: 1,
    generation: '0' * 32,
    payload: jsonDecode('{"value": 1}'),
  );
  await store.write(envelope, expectedRevision: 0);
  await store.remove('bench.rm');
  await store.close();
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
