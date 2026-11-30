// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// A wall-clock seam for memory writes.
///
/// The memory layer stamps `updatedAt` and `expiresAt` from a
/// [MemoryClock], never from `DateTime.now()` directly. Production code
/// receives [SystemMemoryClock]; tests receive [ManualMemoryClock] so
/// expiry and ordering are deterministic and no test waits on real
/// time.
///
/// ### When to use
/// Pass a [MemoryClock] to `MemoryCell.open` (or `remember`) whenever a
/// test needs to control the passage of time. Stores take a `now`
/// parameter on the operations that need one (`write`, `read`,
/// `purgeExpired`) and the runtime supplies the clock's value.
///
/// ### How it works
/// The clock is a single `now()` function. [ManualMemoryClock] holds
/// the current instant and [ManualMemoryClock.advance] moves it; the
/// wall clock delegates to `DateTime.now()`. A clock has no timers and
/// never fires anything — scheduling lives in `MemoryScheduler`.
///
/// ### Non-obvious
/// - **One clock, one timeline.** A memory cell, its scheduler and its
///   store must agree on time for expiry to be coherent. The runtime
///   passes its clock to all three; a mixed wall/manual clock is a
///   configuration bug.
/// - **The clock is injected, not global.** Two memory cells with two
///   manual clocks can disagree on "now" in the same test, which is
///   exactly what makes interleaving tests deterministic.
///
/// ### See also
/// - [SystemMemoryClock] — the production implementation.
/// - [ManualMemoryClock] — the deterministic test implementation.
/// - `MemoryScheduler` — the timer seam, separate from the clock.
abstract interface class MemoryClock {
  /// The current instant on this clock's timeline.
  DateTime now();
}

/// A clock backed by the system wall clock.
///
/// The production implementation. `now()` is `DateTime.now()`; the
/// clock itself carries no state.
final class SystemMemoryClock implements MemoryClock {
  /// Creates a wall-clock.
  const SystemMemoryClock();

  @override
  DateTime now() => DateTime.now();
}

/// A deterministic clock for tests.
///
/// Holds a mutable instant. [advance] moves it forward, [now] returns
/// it, and nothing ever moves on its own.
final class ManualMemoryClock implements MemoryClock {
  /// The current instant. Starts at the given [start] (or the Unix
  /// epoch when omitted) and only changes through [advance] or a direct
  /// assignment.
  ManualMemoryClock({DateTime? start}) : _now = start ?? DateTime.fromMillisecondsSinceEpoch(0);

  DateTime _now;

  @override
  DateTime now() => _now;

  /// Moves the current instant forward by [duration].
  void advance(Duration duration) {
    _now = _now.add(duration);
  }

  /// Sets the current instant to [instant].
  void set(DateTime instant) {
    _now = instant;
  }
}
