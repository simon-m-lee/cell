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
  group('field on CellValue and CellText', () {
    testWidgets('field: name shows the name', (tester) async {
      final user = Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
      final registry = CellRegistry()..register('user', user.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'name',
            'component': 'CellValue',
            'cellId': 'user',
            'field': 'name',
          },
        ],
      );

      expect(find.text('Simon'), findsOneWidget);
    });

    testWidgets('changing city only leaves the name text alone', (
      tester,
    ) async {
      final user = Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
      final registry = CellRegistry()..register('user', user.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'name',
            'component': 'CellValue',
            'cellId': 'user',
            'field': 'name',
          },
        ],
      );

      user.update(<String, Object?>{'name': 'Simon', 'city': 'NYC'});
      await tester.pump();

      expect(find.text('Simon'), findsOneWidget);
      expect(find.textContaining('NYC'), findsNothing);
    });

    testWidgets('changing the field updates the text', (tester) async {
      final user = Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
      final registry = CellRegistry()..register('user', user.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'name',
            'component': 'CellValue',
            'cellId': 'user',
            'field': 'name',
          },
        ],
      );

      user.update(<String, Object?>{'name': 'Ada', 'city': 'HK'});
      await tester.pump();

      expect(find.text('Ada'), findsOneWidget);
    });

    testWidgets('field on a non-map cell renders an error', (tester) async {
      final counter = Cell.state<int>(initial: 0);
      final registry = CellRegistry()..register('user', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'name',
            'component': 'CellValue',
            'cellId': 'user',
            'field': 'name',
          },
        ],
      );

      expect(
        find.text('CellValue: field requires a map cell "user"'),
        findsOneWidget,
      );
    });

    testWidgets('omitting field keeps the whole-value behavior', (
      tester,
    ) async {
      final user = Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
      final registry = CellRegistry()..register('user', user.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'user', 'component': 'CellValue', 'cellId': 'user'},
        ],
      );

      expect(find.text('{name: Simon, city: HK}'), findsOneWidget);
    });

    testWidgets('CellText applies the prefix to the field', (tester) async {
      final user = Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
      final registry = CellRegistry()..register('user', user.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'name',
            'component': 'CellText',
            'cellId': 'user',
            'field': 'name',
            'prefix': '>',
          },
        ],
      );

      expect(find.text('>Simon'), findsOneWidget);
    });
  });
}
