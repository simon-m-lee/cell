// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 1.5: expectCellError, pumpCellAsync, recordErrorPulses, and
// the async-aware CellTestHarness teardown.

import 'dart:async';

import 'package:cell_flutter/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('expectCellError', () {
    testWidgets('passes for a failed fromFuture', (tester) async {
      final cell = Cell.fromFuture<int>(
        Future<int>.error(StateError('boom')),
        journal: RecordingJournal(),
      );
      await tester.expectCellError(cell, matcher: isA<StateError>());
    });

    testWidgets('passes for a failed fromStream', (tester) async {
      final cell = Cell.fromStream<int>(
        Stream<int>.error(StateError('boom')),
        journal: RecordingJournal(),
      );
      await tester.expectCellError(cell, matcher: isA<StateError>());
    });

    testWidgets('passes for a failed asyncMap mapper', (tester) async {
      final src = Cell.ingress<int>();
      final mapped = Cell.asyncMap<int, int>(
        src.cell,
        (value, {required journal}) async => throw StateError('boom'),
        journal: RecordingJournal(),
      );
      src.emit(1);
      await tester.expectCellError(mapped, matcher: isA<StateError>());
    });

    testWidgets('matches the payload predicate', (tester) async {
      final cell = Cell.fromFuture<int>(
        Future<int>.error(StateError('specific')),
        journal: RecordingJournal(),
      );
      await tester.expectCellError(
        cell,
        matcher: predicate<Object>((e) => '$e'.contains('specific')),
      );
    });

    testWidgets('fails with a clear message when no error arrives', (
      tester,
    ) async {
      final cell = Cell.ingress<int>().cell;
      try {
        await tester.expectCellError(
          cell,
          timeout: const Duration(milliseconds: 50),
        );
        fail('expected expectCellError to throw TestFailure');
      } on TestFailure catch (e) {
        expect(e.message, contains('no error pulse'));
        expect(e.message, contains('0:00:00.050000'));
      }
    });
  });

  group('pumpCellAsync', () {
    testWidgets('settles a Future.delayed-driven cell', (tester) async {
      final cell = Cell.fromFuture<int>(
        Future.delayed(const Duration(milliseconds: 50), () => 42),
        journal: RecordingJournal(),
      );
      await tester.pumpCellAsync(cell);
      expect(Cell.latestPulse(cell)!.payload, 42);
    });

    testWidgets('settles on an error pulse too (loading state ends)', (
      tester,
    ) async {
      final cell = Cell.fromFuture<int>(
        Future.delayed(
          const Duration(milliseconds: 30),
          () => throw StateError('boom'),
        ),
        journal: RecordingJournal(),
      );
      await tester.pumpCellAsync(cell);
      expect(Cell.latestPulse(cell)!.type, 'error');
    });

    testWidgets('fails with a clear message when the cell never settles', (
      tester,
    ) async {
      final cell = Cell.ingress<int>().cell;
      try {
        await tester.pumpCellAsync(
          cell,
          timeout: const Duration(milliseconds: 50),
        );
        fail('expected pumpCellAsync to throw TestFailure');
      } on TestFailure catch (e) {
        expect(e.message, contains('did not settle'));
        expect(e.message, contains('0:00:00.050000'));
      }
    });
  });

  group('recordErrorPulses', () {
    test('returns only error-type pulses from a mixed stream', () async {
      final src = Cell.ingress<int>();
      var fail = false;
      final mapped = Cell.asyncMap<int, int>(src.cell, (
        value, {
        required journal,
      }) async {
        if (fail) throw StateError('boom $value');
        return value * 2;
      }, journal: RecordingJournal());
      final recorder = mapped.recordPulses();
      addTearDown(recorder.stop);

      src.emit(1);
      await pumpEventQueue();
      fail = true;
      src.emit(2);
      await pumpEventQueue();
      src.emit(3);
      fail = false;
      await pumpEventQueue();

      final errors = recorder.recordErrorPulses();
      expect(errors, hasLength(1));
      expect(errors.single.payload, isA<StateError>());
      expect(recorder.payloads, [2, isA<StateError>(), 6]);
    });
  });

  group('CellTestHarness async teardown', () {
    test('disposeAsync leaves no observation link behind', () async {
      final controller = StreamController<int>();
      final cell = Cell.fromStream<int>(
        controller.stream,
        journal: RecordingJournal(),
      );
      final harness = CellTestHarness()..add(#stream, cell);
      final recorder = harness.recordPulses(#stream);

      controller.add(1);
      // The emission is still settling when teardown runs.
      await harness.disposeAsync();
      final recordedAfterDrain = recorder.payloads;

      // The link is closed: later emissions are not recorded and the
      // recorder no longer pins the cell.
      controller.add(2);
      await pumpEventQueue();
      expect(recorder.payloads, recordedAfterDrain);
      expect(harness.cells, isEmpty);

      await controller.close();
    });
  });
}
