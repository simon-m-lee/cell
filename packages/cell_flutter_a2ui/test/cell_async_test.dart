// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/surface_harness.dart';

void main() {
  group('CellAsync', () {
    testWidgets('shows progress while not yet complete', (tester) async {
      final Completer<String> completer = Completer<String>();
      final Cell quote = Cell.fromFuture<String>(
        completer.future,
        journal: RecordingJournal(),
      );
      final registry = CellRegistry()..register('quote', quote);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'quote', 'component': 'CellAsync', 'cellId': 'quote'},
        ],
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete('ok');
      await tester.pump();
    });

    testWidgets('shows the value once completed', (tester) async {
      final Cell quote = Cell.fromFuture<String>(
        Future<String>.value('ok'),
        journal: RecordingJournal(),
      );
      final registry = CellRegistry()..register('quote', quote);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'quote', 'component': 'CellAsync', 'cellId': 'quote'},
        ],
      );
      await tester.pump();

      expect(find.text('ok'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('shows the error without throwing', (tester) async {
      final Cell quote = Cell.fromFuture<String>(
        Future<String>.error(StateError('boom')),
        journal: RecordingJournal(),
      );
      final registry = CellRegistry()..register('quote', quote);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'quote', 'component': 'CellAsync', 'cellId': 'quote'},
        ],
      );
      await tester.pump();

      expect(find.textContaining('"quote"'), findsOneWidget);
      expect(find.textContaining('boom'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing id uses the registry error copy', (tester) async {
      final registry = CellRegistry();

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {'id': 'quote', 'component': 'CellAsync', 'cellId': 'quote'},
        ],
      );

      expect(find.text('CellAsync: no cell "quote"'), findsOneWidget);
    });
  });
}
