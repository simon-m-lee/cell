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
  group('CellTextField', () {
    testWidgets('shows the current value', (tester) async {
      final message = Cell.state<String>(initial: 'Hello');
      final registry = CellRegistry()..register('message', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'edit',
            'component': 'CellTextField',
            'cellId': 'message',
            'label': 'Message',
          },
        ],
      );

      expect(find.widgetWithText(TextField, 'Hello'), findsOneWidget);
    });

    testWidgets('writes each keystroke back onto the cell', (tester) async {
      final message = Cell.state<String>(initial: 'Hello');
      final registry = CellRegistry()..register('message', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'edit', 'component': 'CellTextField', 'cellId': 'message'},
        ],
      );

      await tester.enterText(find.byType(TextField), 'Yo');
      await tester.pump();

      expect(message.cell.value, 'Yo');
    });

    testWidgets('an external pulse updates the field', (tester) async {
      final message = Cell.state<String>(initial: 'Hello');
      final registry = CellRegistry()..register('message', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'edit', 'component': 'CellTextField', 'cellId': 'message'},
        ],
      );

      message.update('Zap');
      await tester.pump();

      expect(find.widgetWithText(TextField, 'Zap'), findsOneWidget);
    });

    testWidgets('a wrong-typed cell renders an error and no field', (
      tester,
    ) async {
      final counter = Cell.state<int>(initial: 0);
      final registry = CellRegistry()..register('message', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'edit', 'component': 'CellTextField', 'cellId': 'message'},
        ],
      );

      expect(
        find.text('CellTextField: wrong cell type "message"'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
    });
  });
}
