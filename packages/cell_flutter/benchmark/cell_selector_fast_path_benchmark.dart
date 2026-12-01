// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 1.6c — CellSelector identical-value fast path.
//
// A mirror ValueCell (asValueCell over an ingress) re-emits on every
// source pulse even when the payload instance is identical. The fast
// path must skip `select` + equality entirely for those emissions: the
// builder must not rebuild beyond the mount.

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'benchmark_runner.dart';

void main() {
  testWidgets('cell selector identical-value fast path', (tester) async {
    final ingress = Cell.ingress<({int id, String name})>();
    const same = (id: 1, name: 'ada');
    // Seed the mirror with the very value the scenario re-emits, so every
    // emission is identical to the last value: the fast path is the only
    // thing under measurement, not the null -> record transition.
    final mirror = ingress.cell
        .asValueCell<({int id, String name})>(initial: same);
    addTearDown(mirror.dispose);

    var builds = 0;
    var selects = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CellSelector<({int id, String name}), String>(
          cell: mirror.cell,
          select: (u) {
            selects++;
            return u?.name ?? '';
          },
          builder: (context, name) {
            builds++;
            return Text(name);
          },
        ),
      ),
    );
    final buildsAfterMount = builds;
    final selectsAfterMount = selects;

    final result = await runScenario(
      tester,
      'cell_flutter selector (identical value fast path)',
      updates: 1000,
      update: (i) async {
        ingress.emit(same); // identical instance every time
        await tester.pump();
      },
      builds: () => builds,
    );

    // The fast path: no select runs and no rebuild happens for identical
    // emissions.
    expect(selects - selectsAfterMount, 0,
        reason: 'identical-value emissions must not run select');
    expect(builds - buildsAfterMount, 0,
        reason: 'identical-value emissions must not rebuild');

    // ignore: avoid_print
    print('BENCH $result');
  });
}
