// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'record_pulses.dart';

/// An extension on [WidgetTester] that waits for a [Cell] to emit an error
/// pulse and asserts on the failure payload.
///
/// [CellExpectError] is the binding's **Error Assertion Helper** — the
/// deliverable-1.5 counterpart of [CellExpectValue] for the unified 2.0
/// error taxonomy. Where `expectCellValue` asserts a `ValueCell`'s current
/// value, `expectCellError` asserts that any [Cell] failed: it pumps until
/// a `type == 'error'` pulse arrives and then runs the payload through
/// [matcher].
///
/// ### Why it is used
/// - **One call covers all three async sources**: `Cell.fromFuture`,
///   `Cell.fromStream`, and `Cell.asyncMap` all emit `type: 'error'`
///   pulses on failure under the unified contract (RFC-001), so this
///   helper works uniformly where 1.x tests needed three hand-rolled
///   idioms.
/// - **Timer-safe pumping**: it pumps with an explicit 10 ms step, so
///   `Future.delayed`-driven failures settle without depending on
///   `pumpAndSettle`'s animation-settling behavior.
///
/// ### How it works
/// 1. Opens one recorder on [cell] via [CellRecordPulses.recordPulses].
/// 2. Pumps 10 ms steps until [PulseRecorder.recordErrorPulses] is
///    non-empty or [timeout] is exhausted.
/// 3. Asserts the first error pulse's payload against [matcher]
///    (default `isNotNull`).
/// 4. Releases the recorder in `finally`, so a failed expectation never
///    leaks the observation link.
///
/// ### Design Note: tester extension, not a free function
/// The pump loop needs a [WidgetTester] to advance the test clock; plain
/// `test()` bodies that drive a cell without widgets should use
/// [CellRecordPulses.recordPulses] +
/// [PulseRecorder.recordErrorPulses] directly (see
/// `test/error_pulse_ordering_test.dart`).
///
/// ### Example
/// ```dart
/// testWidgets('fromStream failure renders as an error', (tester) async {
///   final cell = Cell.fromStream<int>(
///     Stream<int>.error(StateError('boom')),
///     journal: RecordingJournal(),
///   );
///   await tester.expectCellError(cell, matcher: isA<StateError>());
/// });
/// ```
///
/// ### See Also:
/// - [CellRecordPulses.recordPulses] — the underlying recorder.
/// - [PulseRecorder.recordErrorPulses] — the error-only filter.
/// - `test/error_pulse_sources_test.dart` — the authoritative per-source
///   statement.
extension CellExpectError on WidgetTester {
  /// Pumps until [cell] emits an error pulse, then asserts the payload.
  ///
  /// ### Parameters:
  /// * [cell]: **The Observed Cell.** Any [Cell] — async operators,
  ///   derived cells, or ingress cells that were failed.
  /// * [matcher]: **The Expected Payload.** Any matcher accepted by
  ///   [expect] (`isA<StateError>()`, `predicate(...)`, a literal). When
  ///   omitted, the assertion is only that an error pulse arrived with a
  ///   non-null payload.
  /// * [timeout]: **Settlement Budget.** Pump budget before the helper
  ///   fails; default 5 s, consumed in 10 ms steps.
  /// * [reason]: **Optional Failure Context.** Passed to [expect].
  ///
  /// ### Throws:
  /// [TestFailure] if no error pulse arrives within [timeout], or if the
  /// payload does not match [matcher].
  Future<void> expectCellError(
    Cell cell, {
    Object? matcher,
    Duration timeout = const Duration(seconds: 5),
    String? reason,
  }) async {
    final recorder = cell.recordPulses();
    try {
      final maxSteps = (timeout.inMilliseconds / 10).ceil();
      for (
        var i = 0;
        i < maxSteps && recorder.recordErrorPulses().isEmpty;
        i++
      ) {
        await pump(const Duration(milliseconds: 10));
      }
      final errors = recorder.recordErrorPulses();
      if (errors.isEmpty) {
        fail(
          'expectCellError: no error pulse from $cell within $timeout. '
          'Recorded pulses: ${recorder.payloads}',
        );
      }
      expect(
        errors.first.payload,
        matcher ?? isNotNull,
        reason: reason ?? 'first error pulse of $cell',
      );
    } finally {
      recorder.stop();
    }
  }
}
