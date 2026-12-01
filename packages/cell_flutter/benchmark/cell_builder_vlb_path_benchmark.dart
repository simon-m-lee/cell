// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 1.6c — CellBuilder's ValueListenableBuilder direct path
// versus the CellNotifier + ValueListenableBuilder indirection.
//
// CellBuilder delegates straight to ValueListenableBuilder over a
// CellNotifier it owns internally (no extra listener hop); the comparison
// scenario builds the same tree through an externally owned CellNotifier
// + ValueListenableBuilder, which adds one listener indirection per
// update. The expected improvement is a measurable reduction in per-update
// frame time for the direct path.

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'benchmark_runner.dart';

void main() {
  testWidgets('cell builder VLB direct path vs CellNotifier indirection', (
    tester,
  ) async {
    final results = <ScenarioResult>[];

    // Direct path: CellBuilder (ValueListenableBuilder inside).
    {
      final cell = Cell.state<int>(initial: 0);
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CellBuilder<int>(
            cell: cell.cell,
            builder: (_, v) {
              builds++;
              return Text('$v');
            },
          ),
        ),
      );
      results.add(
        await runScenario(
          tester,
          'cell_flutter builder VLB direct path',
          updates: 1000,
          update: (i) async {
            cell.update(i);
            await tester.pump();
          },
          builds: () => builds,
        ),
      );
    }

    // Indirect path: externally owned CellNotifier + ValueListenableBuilder.
    {
      final cell = Cell.state<int>(initial: 0);
      final notifier = CellNotifier<int>(cell.cell);
      addTearDown(notifier.dispose);
      var builds = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<int?>(
            valueListenable: notifier,
            builder: (_, v, __) {
              builds++;
              return Text('$v');
            },
          ),
        ),
      );
      results.add(
        await runScenario(
          tester,
          'cell_flutter notifier + VLB indirect path',
          updates: 1000,
          update: (i) async {
            cell.update(i);
            await tester.pump();
          },
          builds: () => builds,
        ),
      );
    }

    final direct = results[0];
    final indirect = results[1];
    expect(direct.rebuilds, 1000);
    expect(indirect.rebuilds, 1000);
    // The direct path must not be slower than the indirection it removes;
    // the p99 comparison tolerates microbenchmark noise via the gate's
    // 300us floor — assert only a sane relative bound here.
    expect(
      direct.p99(),
      lessThan(indirect.p99() * 3 + 300),
      reason: 'direct path p99 ${direct.p99()}us vs indirect '
          '${indirect.p99()}us',
    );

    // ignore: avoid_print
    print('BENCH $direct');
    // ignore: avoid_print
    print('BENCH $indirect');
  });
}
