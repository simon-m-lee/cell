// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/surface_harness.dart';

void main() {
  group('CellText', () {
    testWidgets('applies prefix and suffix', (tester) async {
      final message = Cell.state<String>(initial: 'Hi');
      final registry = CellRegistry()..register('message', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'text',
            'component': 'CellText',
            'cellId': 'message',
            'prefix': '>',
            'suffix': '!',
          },
        ],
      );

      expect(find.text('>Hi!'), findsOneWidget);
    });

    testWidgets('uses the empty fallback for an empty value', (tester) async {
      final message = Cell.state<String>(initial: '');
      final registry = CellRegistry()..register('message', message.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'text',
            'component': 'CellText',
            'cellId': 'message',
            'empty': 'none',
          },
        ],
      );

      expect(find.text('none'), findsOneWidget);
    });

    testWidgets('missing id renders an inline error', (tester) async {
      final registry = CellRegistry();

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'text', 'component': 'CellText', 'cellId': 'message'},
        ],
      );

      expect(find.text('CellText: no cell "message"'), findsOneWidget);
    });
  });
}
