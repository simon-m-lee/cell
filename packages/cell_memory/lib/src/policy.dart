// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// When an accepted pulse schedules its store write.
///
/// Three modes, each with a distinct contract: [immediate] (the
/// default) writes on every accepted pulse, coalescing while a write
/// is already in flight; [debounced] coalesces bursts behind a quiet
/// period with a [MemoryWritePolicy.maxWait] starvation bound;
/// [explicit] writes only on `save()` or `unload()`.
///
/// ### When to use
/// Read [MemoryWriteMode] when deciding how a [MemoryCell] should
/// write:
/// - **immediate** — the value must be durable the moment the pulse
///   lands. Crash-safe by default; a burst coalesces into one
///   in-flight write.
/// - **debounced** — the value changes in bursts and only the settled
///   value needs to survive, but `maxWait` still bounds how long a
///   write may be postponed. Opt-in for hot paths.
/// - **explicit** — the app decides when persistence happens (for
///   example a "Save" button).
///
/// ### How it works
/// Each mode governs the write scheduling of an accepted pulse. The
/// pulse itself is always adopted first; the mode only decides
/// whether, and when, a store write follows. In all three modes
/// `save()` forces a write if the cell is dirty, and `unload()`
/// flushes one last write if the policy allows it.
///
/// ### Non-obvious
/// - **A rejected pulse does not write in any mode.** The mode
///   governs the write of an *accepted* pulse only.
/// - **`enabled: false` overrides every mode.** A policy with
///   `enabled: false` (such as [MemoryWritePolicy.replay]) never
///   writes, even [immediate].
/// - **`immediate` coalesces.** A second pulse that arrives while a
///   write is in flight does not start a second store call; the flush
///   re-reads the domain value and one follow-up write covers it.
///
/// ### See also
/// - [MemoryWritePolicy] — the configuration that carries a mode.
/// - [MemoryWritePolicy.maxWait] — the starvation bound.
/// - [MemoryWritePolicy.retry] — the retry policy.
enum MemoryWriteMode {
  /// Persist on every accepted pulse, coalescing while a write is in
  /// flight.
  ///
  /// A write is scheduled the moment an accepted pulse is adopted. If
  /// a write is already running, the new pulse only re-touches the
  /// cell; the running flush reads the live domain value, so one
  /// follow-up write covers every pulse that landed during it. This
  /// is the default mode.
  immediate,

  /// Coalesce bursts behind a quiet period, bounded by `maxWait`.
  ///
  /// A write is scheduled after the cell has been quiet for
  /// [MemoryWritePolicy.debounce]. A new accepted pulse inside the
  /// quiet window restarts the timer. No matter how dense the pulse
  /// stream, the oldest pending write fires after
  /// [MemoryWritePolicy.maxWait].
  debounced,

  /// Only `save()` and `unload()` write.
  ///
  /// No write is scheduled by ingress. The cell is still marked dirty
  /// on every accepted pulse, but persistence happens only when
  /// `save()` is called or `unload()` flushes. Use when the user
  /// expects an explicit save action.
  explicit,
}

/// How a failed write is retried.
///
/// Retries apply to **retryable IO only** — a `MemoryIoException` with
/// `retryable: true`. `MemoryConflict` and `MemoryCorrupt` are never
/// retried; retrying a corrupt row would be a hot loop, and conflicts
/// go through the conflict policy instead.
///
/// [MemoryRetry.transient] is the default: three attempts, 200 ms
/// apart. [MemoryRetry.none] disables retries entirely.
final class MemoryRetry {
  /// Creates a retry policy.
  ///
  /// ### Parameters:
  /// * [attempts]: How many additional attempts follow the first
  ///   write. Zero means no retries.
  /// * [interval]: The pause between attempts.
  const MemoryRetry({this.attempts = 3, this.interval = const Duration(milliseconds: 200)});

  /// The default transient-IO retry: three attempts, 200 ms apart.
  const MemoryRetry.transient()
      : attempts = 3,
        interval = const Duration(milliseconds: 200);

  /// Retries disabled. The first failure is final.
  const MemoryRetry.none()
      : attempts = 0,
        interval = Duration.zero;

  /// Additional attempts after the first write. Zero disables retries.
  final int attempts;

  /// The pause between attempts.
  final Duration interval;

  /// Whether retries are enabled.
  bool get enabled => attempts > 0;
}

/// The write-through configuration of a memory cell.
///
/// A [MemoryWritePolicy] bundles the choices a [MemoryCell] makes
/// about when it writes: the [mode], the [debounce] quiet period and
/// [maxWait] starvation bound for the [MemoryWriteMode.debounced]
/// mode, the [retry] policy for transient IO failures, and the
/// [enabled] switch that can disable writing entirely (used during
/// Causal Replay).
///
/// Pass one instance to `MemoryCell.open` (or `remember`); the cell
/// reads it on every write decision. The policy is immutable — the
/// defaults below describe the shipped behaviour; pass an explicit
/// value to change one.
///
/// ### When to use
/// Use [MemoryWritePolicy] when opening a [MemoryCell] and the default
/// (immediate, transient retries) is not the right shape for the
/// value:
/// - a hot pulse stream that only needs the settled value →
///   `mode: debounced`;
/// - a form the user saves explicitly → `mode: explicit`;
/// - a replay host → [MemoryWritePolicy.replay] (no writes);
/// - a backend with strict write budgets → `retry: MemoryRetry.none()`.
///
/// Pass `const MemoryWritePolicy()` (the default) when durability on
/// every accepted pulse matters. That is the right answer most of the
/// time.
///
/// ### How it works
/// A [MemoryWritePolicy] is read by the [MemoryCell] on every write
/// decision:
/// 1. **[enabled]** is checked first. If `false`, no write is ever
///    scheduled, regardless of [mode].
/// 2. **[mode]** selects the scheduling path: immediate writes on
///    ingress (coalescing); debounced writes after the quiet period,
///    bounded by [maxWait]; explicit writes only on `save()` or
///    `unload()`.
/// 3. **[retry]** governs transient IO failures; conflicts and
///    corruption never retry.
///
/// The policy does not observe the cell, does not store state, and
/// does not change after construction. Every write decision reads it
/// fresh, so the same policy instance is safe to share across memory
/// cells.
///
/// ### Non-obvious
/// - **`enabled: false` is not "pause".** A disabled policy means
///   "never write", not "write later". That is correct for replay,
///   and almost never correct elsewhere.
/// - **`debounce` and `maxWait` are ignored unless `mode` is
///   [MemoryWriteMode.debounced].**
/// - **The policy cannot be mutated.** Changing the mode means
///   closing the cell and opening a new one with the new policy
///   (which loads the same durable record).
///
/// ### See also
/// - [MemoryWriteMode] — the three modes and their contracts.
/// - [MemoryRetry] — the retry shape.
/// - [MemoryWritePolicy.replay] — the zero-write policy for Causal
///   Replay.
final class MemoryWritePolicy {
  /// Creates a write policy.
  ///
  /// ### Parameters:
  /// * [mode]: The write mode. Defaults to [MemoryWriteMode.immediate].
  /// * [debounce]: The quiet period for [MemoryWriteMode.debounced].
  ///   Defaults to 300 ms. Ignored by the other modes.
  /// * [maxWait]: The longest a debounced write may be postponed.
  ///   Defaults to 5 s. Ignored by the other modes.
  /// * [retry]: The retry policy for transient IO failures. Defaults
  ///   to [MemoryRetry.transient]. Never applied to conflicts or
  ///   corruption.
  /// * [enabled]: Whether writes are scheduled at all. Defaults to
  ///   `true`. Pass `false` (or [MemoryWritePolicy.replay]) for Causal
  ///   Replay, where historical pulses must not be written back.
  const MemoryWritePolicy({
    this.mode = MemoryWriteMode.immediate,
    this.debounce = const Duration(milliseconds: 300),
    this.maxWait = const Duration(seconds: 5),
    this.retry = const MemoryRetry.transient(),
    this.enabled = true,
  });

  /// The write mode. Defaults to [MemoryWriteMode.immediate].
  ///
  /// Selects how an accepted pulse schedules its store write. See
  /// [MemoryWriteMode] for the three contracts.
  final MemoryWriteMode mode;

  /// The quiet period for [MemoryWriteMode.debounced].
  ///
  /// A new accepted pulse inside this window restarts the timer, so
  /// only the settled value is written. Ignored by
  /// [MemoryWriteMode.immediate] and [MemoryWriteMode.explicit].
  /// Defaults to 300 ms.
  final Duration debounce;

  /// The starvation bound for [MemoryWriteMode.debounced].
  ///
  /// No matter how dense the pulse stream, a dirty cell writes at
  /// least this long after its first pending pulse. Ignored by
  /// [MemoryWriteMode.immediate] and [MemoryWriteMode.explicit].
  /// Defaults to 5 s.
  final Duration maxWait;

  /// The retry policy for transient IO failures.
  ///
  /// Applied only to `MemoryIoException` failures with
  /// `retryable: true`. Conflicts go through the conflict policy and
  /// corruption is never retried. Defaults to
  /// [MemoryRetry.transient].
  final MemoryRetry retry;

  /// When `false`, no write is ever scheduled — including `unload`.
  /// Pass this during Causal Replay. Replay must not write historical
  /// pulses back to the store.
  ///
  /// Overrides [mode] entirely: a disabled policy never writes, even
  /// [MemoryWriteMode.immediate].
  final bool enabled;

  /// A policy that performs zero writes. Use with
  /// `MemoryCell.open(..., lifecycle: MemoryLifecycle(mode: MemoryOpenMode.dormant), strategy: MemoryStrategy(write: MemoryWritePolicy.replay))`.
  ///
  /// Equivalent to `const MemoryWritePolicy(enabled: false)`. The
  /// remaining fields keep their defaults but are never read because
  /// [enabled] is `false`.
  ///
  /// ### When to use
  /// In a Causal Replay host: open the cell with
  /// [MemoryOpenMode.dormant] so the historical value is not loaded,
  /// pass [replay] so the historical pulses are not written back, and
  /// feed the recorded pulses through the cell. The cell emits the same
  /// memory pulses the original run emitted, without duplicating writes
  /// to the durable store.
  static const MemoryWritePolicy replay = MemoryWritePolicy(enabled: false);
}
