// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// expect_lint fixtures for cell_prefer_pump_cell_async.
// ignore_for_file: unused_local_variable, unused_import

import 'package:cell_flutter/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('hand-rolled pump loop', (tester) async {
    final cell = Cell.ingress<int>().cell;
    // expect_lint: cell_prefer_pump_cell_async
    while (Cell.latestPulse(cell) == null) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  testWidgets('hand-rolled for loop', (tester) async {
    final cell = Cell.ingress<int>().cell;
    // expect_lint: cell_prefer_pump_cell_async
    for (var i = 0; i < 100 && Cell.latestPulse(cell) == null; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  });

  // NOT a lint: pumpCellAsync used instead.
  testWidgets('preferred helper', (tester) async {
    final cell = Cell.ingress<int>().cell;
    await tester.pumpCellAsync(cell);
  });

  // NOT a lint: no pump loop at all.
  testWidgets('no loop', (tester) async {
    final cell = Cell.ingress<int>().cell;
    await tester.pump();
    expect(Cell.latestPulse(cell), isNull);
  });
}
