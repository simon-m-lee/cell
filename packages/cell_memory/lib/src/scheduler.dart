// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

/// A timer seam for memory writes.
///
/// The production default is [TimerScheduler]. Tests pass
/// [ManualScheduler], a virtual-time scheduler with no real timers:
/// [ManualScheduler.advance] moves the clock forward and fires exactly
/// the timers that became due, in due order. No test waits out a
/// debounce window on a real timer.
///
/// ### When to use
/// Use [MemoryScheduler] when writing a [MemoryStore] backend or a test
/// double that must drive the debounced write path deterministically.
/// Pass a [TimerScheduler] in production; pass a [ManualScheduler] in
/// tests.
///
/// Do **not** use [MemoryScheduler] as a general-purpose timer. It is a
/// one-shot timer pool scoped to the memory write path.
///
/// ### How it works
/// 1. **[schedule]** registers a one-shot timer for the given delay and
///    returns a [MemoryTimerHandle]. Unlike the old replace-only
///    contract, several timers can be pending at once — a debounce
///    timer and a `maxWait` timer coexist by design.
/// 2. **Fire** — when the delay elapses, the callback runs once. The
///    timer is consumed; the caller schedules again if it needs a
///    repeat.
/// 3. **[cancel]** drops every pending timer without running it.
///    Individual timers can be dropped through their handle without
///    touching the others.
/// 4. **[dispose]** releases the scheduler's resources. After dispose,
///    [schedule] is a no-op that returns a cancelled handle.
///
/// ### Non-obvious
/// - **The callback runs at most once per [schedule] call.** A
///   scheduler that fires twice for one schedule is broken; a test
///   double that does so would mask a real debounce bug.
/// - **No error channel.** If a callback throws, the throw is reported
///   to the zone it runs in. The scheduler does not catch it; a caller
///   that needs error isolation wraps the callback.
/// - **Virtual time is strict.** [ManualScheduler.advance] fires only
///   timers whose due time has arrived, and never the same timer twice.
///   A callback that is not yet due stays pending.
///
/// ### See also
/// - [TimerScheduler] — the production implementation backed by real
///   [Timer]s.
/// - [ManualScheduler] — the deterministic test implementation.
/// - [MemoryTimerHandle] — the per-timer cancel surface.
/// - `MemoryWritePolicy` — the policy that decides when a memory cell
///   calls [schedule].
/// - `MemoryClock` — the wall-clock seam, separate from this timer
///   seam.
abstract interface class MemoryScheduler {
  /// Schedules [run] to fire once after [delay].
  ///
  /// The returned handle cancels exactly this timer. Scheduling several
  /// timers is allowed; each fires independently at its own due time.
  MemoryTimerHandle schedule(Duration delay, void Function() run);

  /// Cancels every pending timer without running its callback.
  ///
  /// A no-op when nothing is pending. Does not affect a callback that
  /// is already running.
  void cancel();

  /// Releases the scheduler's resources and cancels pending timers.
  ///
  /// After [dispose], [schedule] returns a handle that is already
  /// cancelled. [dispose] is idempotent.
  void dispose();
}

/// A handle to one scheduled timer.
///
/// Returned by [MemoryScheduler.schedule]. The timer can be cancelled
/// individually; the other pending timers are untouched.
abstract interface class MemoryTimerHandle {
  /// Whether this timer is still pending.
  bool get isPending;

  /// Cancels this timer without running its callback. Idempotent.
  void cancel();
}

/// A scheduler backed by real [Timer]s.
///
/// The production implementation. Use this outside tests.
final class TimerScheduler implements MemoryScheduler {
  final Set<Timer> _timers = <Timer>{};
  bool _disposed = false;

  @override
  MemoryTimerHandle schedule(Duration delay, void Function() run) {
    if (_disposed) return _TimerHandle(this, null);
    late final Timer timer;
    timer = Timer(delay, () {
      _timers.remove(timer);
      run();
    });
    _timers.add(timer);
    return _TimerHandle(this, timer);
  }

  @override
  void cancel() {
    for (final timer in _timers.toList()) {
      timer.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    cancel();
    _disposed = true;
  }

  void _cancelOne(Timer timer) {
    timer.cancel();
    _timers.remove(timer);
  }
}

final class _TimerHandle implements MemoryTimerHandle {
  _TimerHandle(this._scheduler, this._timer);

  final TimerScheduler _scheduler;
  final Timer? _timer;

  @override
  bool get isPending => _timer != null && _timer.isActive;

  @override
  void cancel() {
    final timer = _timer;
    if (timer != null) {
      _scheduler._cancelOne(timer);
    }
  }
}

/// A deterministic, virtual-time scheduler for tests.
///
/// [schedule] registers a timer on a virtual timeline; nothing fires
/// until [advance] (or [elapse]) moves the timeline forward. Timers
/// fire in due order, and a timer that is not yet due stays pending —
/// advancing time never fires it early.
///
/// ### When to use
/// Use [ManualScheduler] in tests that exercise the debounced
/// [MemoryWritePolicy] or the `maxWait` bound. Pass it to
/// `MemoryCell.open` (or `remember`) in place of the production
/// [TimerScheduler]; no test should wait on real time.
///
/// ### How it works
/// 1. **[schedule]** records the callback with its due time
///    (`now + delay`).
/// 2. **[advance]** moves [now] forward by [dt] and fires every timer
///    whose due time has arrived, in due order. Firing a timer removes
///    it; a callback that schedules a new timer during an advance sees
///    the remaining timeline.
/// 3. **[elapse]** is the convenience spelling: with no argument it
///    advances to the earliest pending timer and fires it (the old
///    "wait out the debounce window" gesture); with an argument it is
///    exactly [advance].
/// 4. **[cancel]** drops every pending timer; each [MemoryTimerHandle]
///    drops only its own.
///
/// ### Non-obvious
/// - **No real time passes.** [advance] is instantaneous; it does not
///   sleep.
/// - **Strict due time.** Advancing by less than a timer's remaining
///   delay leaves it pending. The old behavior — firing the pending
///   callback regardless of the elapsed amount — is gone.
/// - **Order is deterministic.** Two timers due at the same virtual
///   instant fire in schedule order.
final class ManualScheduler implements MemoryScheduler {
  final List<_ManualTimer> _timers = <_ManualTimer>[];
  bool _disposed = false;

  /// The current virtual time.
  ///
  /// Starts at [Duration.zero] and advances only through [advance] and
  /// [elapse].
  Duration now = Duration.zero;

  /// Whether at least one timer is pending.
  bool get isPending => _timers.isNotEmpty;

  /// The number of pending timers.
  int get pendingCount => _timers.length;

  @override
  MemoryTimerHandle schedule(Duration delay, void Function() run) {
    if (_disposed) return _DisposedTimerHandle();
    final timer = _ManualTimer(this, now + delay, run);
    _timers.add(timer);
    return timer;
  }

  @override
  void cancel() {
    _timers.clear();
  }

  @override
  void dispose() {
    cancel();
    _disposed = true;
  }

  /// Moves virtual time forward by [dt] and fires every timer that
  /// became due, in due order.
  ///
  /// A timer scheduled from inside a fired callback participates in the
  /// same advance when its due time has also arrived.
  void advance(Duration dt) {
    if (_disposed) return;
    if (dt < Duration.zero) {
      throw ArgumentError.value(dt, 'dt', 'virtual time only moves forward');
    }
    now += dt;
    _fireDue();
  }

  /// Convenience spelling of [advance].
  ///
  /// With [dt] omitted, advances to the earliest pending timer and
  /// fires it — the gesture tests use to wait out a debounce window.
  /// With [dt] given, behaves exactly like [advance].
  void elapse([Duration? dt]) {
    if (dt != null) {
      advance(dt);
      return;
    }
    if (_timers.isEmpty) return;
    final earliest = _timers
        .map((timer) => timer.due)
        .reduce((a, b) => a < b ? a : b);
    advance(earliest - now);
  }

  void _fireDue() {
    // Fire in due order. A fired callback may schedule new timers and
    // may cancel others; re-collect the due set each round.
    var fired = true;
    while (fired) {
      fired = false;
      final due = _timers.where((timer) => timer.due <= now).toList()
        ..sort((a, b) {
          final byDue = a.due.compareTo(b.due);
          return byDue != 0 ? byDue : a.seq.compareTo(b.seq);
        });
      for (final timer in due) {
        if (!timer.isPending) continue;
        timer._fire();
        fired = true;
      }
    }
  }
}

/// A handle returned after [ManualScheduler.dispose] or
/// [TimerScheduler.dispose]. It is never pending and [cancel] is a
/// no-op.
final class _DisposedTimerHandle implements MemoryTimerHandle {
  @override
  bool get isPending => false;

  @override
  void cancel() {}
}

final class _ManualTimer implements MemoryTimerHandle {
  _ManualTimer(this._scheduler, this.due, this._run);

  static int _nextSeq = 0;

  final ManualScheduler _scheduler;
  final Duration due;
  final void Function() _run;
  final int seq = _nextSeq++;
  bool _pending = true;

  @override
  bool get isPending => _pending;

  @override
  void cancel() {
    if (!_pending) return;
    _pending = false;
    _scheduler._timers.remove(this);
  }

  void _fire() {
    if (!_pending) return;
    _pending = false;
    _scheduler._timers.remove(this);
    _run();
  }
}
