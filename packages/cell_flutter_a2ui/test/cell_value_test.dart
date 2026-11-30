// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/surface_harness.dart';

void main() {
  group('CellValue', () {
    testWidgets('shows the current value', (tester) async {
      final counter = Cell.state<int>(initial: 2);
      final registry = CellRegistry()..register('counter', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
        ],
      );

      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('rebuilds when the cell changes', (tester) async {
      final counter = Cell.state<int>(initial: 2);
      final registry = CellRegistry()..register('counter', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
        ],
      );

      expect(find.text('2'), findsOneWidget);

      counter.update(3);
      await tester.pump();

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('missing id renders an inline error', (tester) async {
      final registry = CellRegistry();

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
        ],
      );

      expect(find.text('CellValue: no cell "counter"'), findsOneWidget);
    });

    testWidgets('is deliberately untyped and renders a string cell', (
      tester,
    ) async {
      final message = Cell.state<String>(initial: 'hi');
      final registry = CellRegistry()..register('counter', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
        ],
      );

      expect(find.text('hi'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });
}
