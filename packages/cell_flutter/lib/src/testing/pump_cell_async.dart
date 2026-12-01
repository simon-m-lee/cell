// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

/// An extension on [WidgetTester] that pumps until an async [Cell] settles.
///
/// [CellPumpAsync] is the binding's **Async Settlement Pumper** — the
/// deliverable-1.5 helper for tests whose async cell is driven by timers,
/// streams, or futures. It is deliberately narrower than
/// `pumpAndSettle`: `pumpAndSettle` waits for animations to stop and fails
/// on a much longer budget, while `pumpCellAsync` only waits until the
/// cell has emitted its first pulse (data or error) — the moment at which
/// a `CellAsyncBuilder` leaves its loading state.
///
/// ### Why it is used
/// - **Timer-driven cells**: `emitAndSettle` drains microtasks but not
///   `Future.delayed` / `Timer` callbacks (ARCHITECTURE §11). This helper
///   pumps explicit durations, which advances the widget-test clock, so a
///   `fromFuture` that completes after `Future.delayed(50 ms)` settles
///   without a hand-rolled pump loop.
/// - **No animation dependency**: cells driven by streams or timers do not
///   schedule frames in the animation sense; `pumpAndSettle` is the wrong
///   tool for them. This helper is the right one.
///
/// ### How it works
/// 1. Reads [Cell.latestPulse] — the same retained pulse
///   [CellAsyncBuilder] seeds from. `null` means "loading" (the cell has
///   never emitted).
/// 2. Pumps 10 ms steps until a pulse is retained or [timeout] is
///   exhausted.
/// 3. Fails with a clear message listing the timeout if the cell never
///   settles.
///
/// ### Design Note: settle means "first pulse", not "done"
/// No core operator emits a completion pulse, so there is no `done` state
/// to wait for. "Settled" here means "the cell has produced its first
/// observable state" — for `CellAsyncBuilder` that is the transition from
/// `ConnectionState.none` to `active`.
///
/// ### Example
/// ```dart
/// testWidgets('async value renders after the timer fires', (tester) async {
///   final cell = Cell.fromFuture<int>(
///     Future.delayed(const Duration(milliseconds: 50), () => 42),
///     journal: RecordingJournal(),
///   );
///   await tester.pumpCellAsync(cell);
///   expect(Cell.latestPulse(cell)!.payload, 42);
/// });
/// ```
///
/// ### See Also:
/// - [CellExpectError.expectCellError] — the failure-side counterpart.
/// - [CellEmitAndSettle.emitAndSettle] — the synchronous-settle helper
///   (does not wait for timers; documented).
/// - `Cell.latestPulse` — the retained-pulse probe this helper reads.
extension CellPumpAsync on WidgetTester {
  /// Pumps until [cell] has emitted its first pulse (data or error).
  ///
  /// ### Parameters:
  /// * [cell]: **The Observed Cell.** Any [Cell].
  /// * [timeout]: **Settlement Budget.** Pump budget before the helper
  ///   fails; default 5 s, consumed in 10 ms steps.
  ///
  /// ### Throws:
  /// [TestFailure] when [cell] has still not emitted after [timeout].
  ///
  /// ### Returns:
  /// A future that resolves once the cell has settled (or throws).
  Future<void> pumpCellAsync(
    Cell cell, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final maxSteps = (timeout.inMilliseconds / 10).ceil();
    for (var i = 0; i < maxSteps && Cell.latestPulse(cell) == null; i++) {
      await pump(const Duration(milliseconds: 10));
    }
    if (Cell.latestPulse(cell) == null) {
      fail(
        'pumpCellAsync: $cell did not settle within $timeout '
        '(no pulse emitted; the loading state never ended).',
      );
    }
  }
}
