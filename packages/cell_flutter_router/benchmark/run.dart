// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_flutter_router regression budgets.
//
// Run from packages/cell_flutter_router:
//
//   dart run benchmark/run.dart
//
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
// The measured surface is the pure-Dart route state codec — the same
// code the widgets and hooks serialize on every navigation.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_flutter_router/cell_flutter_router.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  var failed = false;
  for (final entry in {
    'state_json_round_trip': measureStateJsonRoundTrip,
    'state_from_json': measureStateFromJson,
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

const Map<String, Object?> _json = {
  'location': '/detail/42?tab=info',
  'queryParams': {'tab': 'info'},
};

Future<int> measureStateJsonRoundTrip() async {
  final stopwatch = Stopwatch()..start();
  final state = CellRouterState.fromJson(_json);
  state.toJson();
  stopwatch.stop();
  return stopwatch.elapsedMicroseconds;
}

Future<int> measureStateFromJson() async {
  final stopwatch = Stopwatch()..start();
  CellRouterState.fromJson(_json);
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
