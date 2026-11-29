// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Benchmark runner for the cell_flutter_devtools regression budgets.
//
// Run from packages/cell_flutter_devtools:
//
//   dart run benchmark/run.dart
//
// The measured surface is the extension's serialization contract — the
// same code the DevTools UI exercises on every `ext.cell.getLedger` call.
// Methodology: 5 unmeasured warmups, then the median of 9 runs per key.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell/cell.dart';
import 'package:cell_flutter_devtools/cell_flutter_devtools.dart';

const String budgetsPath = 'benchmark/regression-budgets.json';

Future<void> main() async {
  final file = File(budgetsPath);
  final budgets = file.existsSync()
      ? (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, Map<String, Object?>>()
      : <String, Map<String, Object?>>{};

  final counter = Cell.state<int>(initial: 0);
  final outcome = await counter.cell.apply<Object?>((
    function: () => 1,
    arguments: (
      positionalArguments: const [],
      namedArguments: null,
    ),
    compensation: null,
  ));
  final receipt = (outcome as ApplyAccepted<Object?>).receipt;
  final rejections = [CellDevtoolsRejection(receipt: receipt, reason: 'gate')];

  var failed = false;
  for (final entry in {
    'serialize_receipt': () => measure(() => serializeReceipt(receipt)),
    'serialize_rejection': () =>
        measure(() => serializeRejection(rejections.first)),
    'ledger_response_100': () => measure(() => buildCellLedgerResponse(
          receipts: () => List<ApplyReceipt>.filled(100, receipt),
          rejections: () => rejections,
        )),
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

Future<int> measure(void Function() body) async {
  final stopwatch = Stopwatch()..start();
  body();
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
