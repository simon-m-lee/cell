// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:cell_tissue/cell_tissue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/surface_harness.dart';

void main() {
  group('CellList', () {
    testWidgets('shows one row per string element', (tester) async {
      final TissueList<String> bags = TissueList<String>.of(['a', 'b', 'c']);
      final registry = CellRegistry()..register('bags', bags);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'list', 'component': 'CellList', 'cellId': 'bags'},
        ],
      );

      expect(find.text('a'), findsOneWidget);
      expect(find.text('b'), findsOneWidget);
      expect(find.text('c'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(3));
    });

    testWidgets('adds a row when the tissue grows', (tester) async {
      final TissueList<String> bags = TissueList<String>.of(['a', 'b', 'c']);
      final registry = CellRegistry()..register('bags', bags);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'list', 'component': 'CellList', 'cellId': 'bags'},
        ],
      );

      bags.add('d');
      await tester.pump();

      expect(find.text('d'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(4));
    });

    testWidgets('reads map title and subtitle fields', (tester) async {
      final TissueList<Map<String, Object?>> bags =
          TissueList<Map<String, Object?>>.of([
            <String, Object?>{'id': '1', 'label': 'One'},
            <String, Object?>{'id': '2', 'label': 'Two'},
          ]);
      final registry = CellRegistry()..register('bags', bags);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'list',
            'component': 'CellList',
            'cellId': 'bags',
            'titleField': 'label',
            'subtitleField': 'id',
          },
        ],
      );

      expect(find.text('One'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('missing id renders an inline error', (tester) async {
      final registry = CellRegistry();

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'list', 'component': 'CellList', 'cellId': 'bags'},
        ],
      );

      expect(find.text('CellList: no cell "bags"'), findsOneWidget);
    });

    testWidgets('a state cell is not a tissue and renders an error', (
      tester,
    ) async {
      final counter = Cell.state<int>(initial: 0);
      final registry = CellRegistry()..register('bags', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'list', 'component': 'CellList', 'cellId': 'bags'},
        ],
      );

      expect(
        find.text('CellList: expects a TissueList "bags"'),
        findsOneWidget,
      );
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('an empty tissue renders zero tiles without an error', (
      tester,
    ) async {
      final TissueList<String> bags = TissueList<String>.of([]);
      final registry = CellRegistry()..register('bags', bags);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'list', 'component': 'CellList', 'cellId': 'bags'},
        ],
      );

      expect(find.byType(ListTile), findsNothing);
      expect(find.textContaining('CellList:'), findsNothing);
    });
  });
}
