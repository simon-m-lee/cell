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
  group('CellButton', () {
    testWidgets('emits the payload into the ingress cell', (tester) async {
      final gate = Cell.ingress<String>();
      final received = <String>[];
      final observer = Cell.observe<Pulse<String>>(
        source: gate.cell,
        effect: (pulse) => received.add(pulse.payload ?? ''),
      );
      addTearDown(observer.stop);
      final registry = CellRegistry()..register('commands', gate.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'inc',
            'component': 'CellButton',
            'cellId': 'commands',
            'label': 'Increment',
            'payload': 'increment',
          },
        ],
      );

      await tester.tap(find.text('Increment'));
      await tester.pump();

      expect(received, ['increment']);
    });

    testWidgets('emits an empty payload by default', (tester) async {
      final gate = Cell.ingress<String>();
      final received = <String>[];
      final observer = Cell.observe<Pulse<String>>(
        source: gate.cell,
        effect: (pulse) => received.add(pulse.payload ?? ''),
      );
      addTearDown(observer.stop);
      final registry = CellRegistry()..register('commands', gate.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'go',
            'component': 'CellButton',
            'cellId': 'commands',
            'label': 'Go',
          },
        ],
      );

      await tester.tap(find.text('Go'));
      await tester.pump();

      expect(received, ['']);
    });

    testWidgets('missing cell renders an error and nothing to tap', (
      tester,
    ) async {
      final registry = CellRegistry();

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'inc',
            'component': 'CellButton',
            'cellId': 'commands',
            'label': 'Increment',
          },
        ],
      );

      expect(find.text('CellButton: no cell "commands"'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('a state cell is not an ingress and renders an error', (
      tester,
    ) async {
      final counter = Cell.state<int>(initial: 0);
      final registry = CellRegistry()..register('commands', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'inc',
            'component': 'CellButton',
            'cellId': 'commands',
            'label': 'Increment',
          },
        ],
      );

      expect(
        find.text('CellButton: expects an ingress cell "commands"'),
        findsOneWidget,
      );
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
