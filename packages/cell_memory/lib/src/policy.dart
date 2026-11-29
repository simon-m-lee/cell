// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// When an accepted pulse schedules its store write.
///
/// Three modes, each with a distinct contract: [immediate] writes on every
/// accepted pulse; [debounced] coalesces bursts behind a quiet period;
/// [explicit] writes only on [MemoryCell.save] or [MemoryCell.unload].
///
/// ### When to use
/// Read [MemoryWriteMode] when deciding how a [MemoryCell] should write:
/// - **immediate** — the value must be durable the moment the pulse
///   lands. Suitable for a low-frequency setting or a state the app must
///   never lose on a crash.
/// - **debounced** — the value changes in bursts and only the settled
///   value needs to survive. The default for interactive state (search
///   input, form fields, sliders).
/// - **explicit** — the app decides when persistence happens (e.g. a
///   "Save" button). Suitable for form drafts where the user expects
///   control over when the change is durable.
///
/// ### How it works
/// Each mode governs the write scheduling of an accepted pulse. The pulse
/// itself is always adopted as the in-memory value first; the mode only
/// decides whether, and when, a store write follows. In all three modes,
/// [MemoryCell.save] forces a write if the cell is dirty, and
/// [MemoryCell.unload] flushes one last write if the policy allows it.
///
/// ### Non-obvious
/// - **The 300 ms default is not the Flutter default.** The Flutter
///   `cell_memory` package uses a 1 s debounce; this package uses 300 ms
///   so a single write reaches disk well within a typical frame budget
///   on the platforms this package targets. The two packages must not be
///   confused — pass an explicit `debounce` to match the other's default
///   if porting a policy between them.
/// - **A rejected pulse does not write in any mode.** The mode governs
///   the write of an *accepted* pulse; a pulse rejected by the memory
///   cell's ingress validation writes nothing regardless of mode.
/// - **`enabled: false` overrides every mode.** A policy with
///   `enabled: false` (such as [MemoryWritePolicy.replay]) never writes,
///   even [immediate]. That is the point — see the `enabled` field on
///   [MemoryWritePolicy].
///
/// ### See also
/// - [MemoryWritePolicy] — the configuration that carries a mode.
/// - [MemoryCell.save] — forces a write regardless of mode.
/// - [MemoryCell.unload] — flushes a final write if the policy allows.
///
/// ### AI Agent Guide
/// **Layer:** Memory — write-timing decision. Not a Cell, not a Flow.
/// **When to use:** pick the mode when constructing a [MemoryWritePolicy]
/// for a [MemoryCell]. Default to [debounced] for interactive state;
/// [immediate] when durability on every pulse is the point; [explicit]
/// when the app must control the moment of persistence.
/// **When NOT to use:** as a runtime switch — a mode is fixed at policy
/// construction; a cell is opened with one policy. Changing the mode means
/// opening a new cell.
/// **Live signature:** `enum MemoryWriteMode` — pinned at
/// `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryWritePolicy.enabled] (a global off
/// switch that overrides the mode) or [MemoryWritePolicy.debounce] (the
/// quiet period used only by [debounced]).
/// **Guide:** see the memory HowTo for "choosing a write mode".
/// **Example:** `example/memory_example.dart`.
/// **Cross-layer:** the mode is a persistence policy; the *business* rule
/// for when a value changes is a `cell_flow` instruction on the upstream
/// domain cell.
enum MemoryWriteMode {
  /// Persist on every accepted pulse.
  ///
  /// A write is scheduled the moment an accepted pulse is adopted. There
  /// is no coalescing: a burst of N accepted pulses schedules N writes,
  /// each capturing the value current at its turn. Use when the
  /// durability of every pulse matters more than write volume.
  immediate,

  /// Coalesce bursts. Default quiet period: 300 ms (shorter than the
  /// Flutter package's 1 s default; the two packages must not be
  /// confused).
  ///
  /// A write is scheduled after the cell has been quiet for
  /// [MemoryWritePolicy.debounce]. A new accepted pulse inside the quiet
  /// window restarts the timer, so only the settled value is written.
  /// This is the default mode.
  debounced,

  /// Only `save()` and `unload()` write. Link still delivers pulses into
  /// the memory cell's in-memory value.
  ///
  /// No write is scheduled by ingress. The in-memory value still updates
  /// on every accepted pulse (the cell is "dirty"), but persistence
  /// happens only when [MemoryCell.save] is called or
  /// [MemoryCell.unload] flushes. Use when the user expects an explicit
  /// save action.
  explicit,
}

/// The write-through configuration of a memory cell.
///
/// A [MemoryWritePolicy] bundles the choices a [MemoryCell] makes about
/// when it writes: the [mode], the [debounce] quiet period for the
/// [MemoryWriteMode.debounced] mode, and the [enabled] switch that can
/// disable writing entirely (used during Causal Replay).
///
/// Pass one instance to [MemoryCell.open] (or [remember]); the cell reads
/// it on every write decision. The policy is immutable — the defaults
/// below describe the shipped behaviour; pass an explicit value to change
/// one.
///
/// ### When to use
/// Use [MemoryWritePolicy] when opening a [MemoryCell] and the default
/// (debounced, 300 ms) is not the right shape for the value:
/// - a setting the user cannot lose → `mode: immediate`;
/// - a form the user saves explicitly → `mode: explicit`;
/// - a replay host → [MemoryWritePolicy.replay] (no writes).
///
/// Pass `const MemoryWritePolicy()` (the default) for interactive state
/// that should coalesce bursts. That is the right answer most of the
/// time.
///
/// ### How it works
/// A [MemoryWritePolicy] is read by the [MemoryCell] on every write
/// decision:
/// 1. **[enabled]** is checked first. If `false`, no write is ever
///    scheduled, regardless of [mode].
/// 2. **[mode]** selects the scheduling path: immediate writes on
///    ingress; debounced writes after the quiet period; explicit writes
///    only on [MemoryCell.save] or [MemoryCell.unload].
/// 3. **[debounce]** is the quiet period for the debounced mode only;
///    ignored by the other two.
///
/// The policy does not observe the cell, does not store state, and does
/// not change after construction. Every write decision reads it fresh, so
/// the same policy instance is safe to share across memory cells.
///
/// ### Non-obvious
/// - **`enabled: false` is not "pause".** A disabled policy means "never
///   write", not "write later". The cell stays dirty; the value
///   accumulates in memory until the cell is closed or the caller changes
///   the policy by opening a new cell. That is correct for replay, and
///   almost never correct elsewhere.
/// - **`debounce` is ignored unless `mode` is [MemoryWriteMode.debounced].**
///   A policy that sets `mode: immediate` and `debounce: 1s` is misleading
///   — the debounce value is dead configuration.
/// - **The default debounce is 300 ms, not the Flutter package's 1 s.**
///   The two packages are separate; a policy is not portable as a
///   zero-change object between them. See [MemoryWriteMode.debounced].
/// - **The policy cannot be mutated.** A cell opened with a policy holds
///   that policy for its lifetime. Changing the mode means closing the
///   cell and opening a new one with the new policy (which loads the same
///   durable record).
///
/// ### See also
/// - [MemoryWriteMode] — the three modes and their contracts.
/// - [MemoryCell.open] — where a policy is passed.
/// - [MemoryWritePolicy.replay] — the zero-write policy for Causal
///   Replay.
///
/// ### AI Agent Guide
/// **Layer:** Memory — write configuration. Not a Cell, not a Flow.
/// **When to use:** opening a [MemoryCell] or `remember` call; pass a
/// policy when the default (debounced 300 ms) is not right for the value.
/// **When NOT to use:** as a runtime switch — the policy is fixed at
/// cell construction.
/// **Live signature:** `const MemoryWritePolicy({MemoryWriteMode mode =
/// MemoryWriteMode.debounced, Duration debounce = const
/// Duration(milliseconds: 300), bool enabled = true})` — pinned at
/// `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryWriteMode] (a single field of this
/// class) or `MemoryCell.dirty` (a runtime getter, not a configuration).
/// **Guide:** see the memory HowTo for "choosing a write mode".
/// **Example:** `example/memory_example.dart`.
/// **Minimal compilable example**
/// ```dart
/// const policy = MemoryWritePolicy(
///   mode: MemoryWriteMode.immediate,
/// );
/// final cell = await MemoryCell.open<int>(
///   id: 'counter',
///   store: InMemoryMemoryStore(),
///   codec: JsonMemoryCodec<int>.identity(),
///   policy: policy,
/// );
/// print(cell.policy.mode); // MemoryWriteMode.immediate
/// await cell.close();
/// ```
final class MemoryWritePolicy {
  /// Creates a write policy.
  ///
  /// ### Parameters:
  /// * [mode]: The write mode. Defaults to [MemoryWriteMode.debounced].
  /// * [debounce]: The quiet period for [MemoryWriteMode.debounced].
  ///   Defaults to 300 ms. Ignored by the other modes.
  /// * [enabled]: Whether writes are scheduled at all. Defaults to
  ///   `true`. Pass `false` (or [MemoryWritePolicy.replay]) for Causal
  ///   Replay, where historical pulses must not be written back.
  const MemoryWritePolicy({
    this.mode = MemoryWriteMode.debounced,
    this.debounce = const Duration(milliseconds: 300),
    this.enabled = true,
  });

  /// The write mode. Defaults to [MemoryWriteMode.debounced].
  ///
  /// Selects how an accepted pulse schedules its store write. See
  /// [MemoryWriteMode] for the three contracts.
  final MemoryWriteMode mode;

  /// The quiet period for [MemoryWriteMode.debounced].
  ///
  /// A new accepted pulse inside this window restarts the timer, so only
  /// the settled value is written. Ignored by [MemoryWriteMode.immediate]
  /// and [MemoryWriteMode.explicit]. Defaults to 300 ms.
  final Duration debounce;

  /// When `false`, no write is ever scheduled — including `unload`. Pass
  /// this during Causal Replay. Replay must not write historical pulses
  /// back to the store.
  ///
  /// Overrides [mode] entirely: a disabled policy never writes, even
  /// [MemoryWriteMode.immediate]. The cell stays dirty and the value
  /// accumulates in memory until the cell is closed; that is the correct
  /// shape for replay, and almost never correct elsewhere.
  final bool enabled;

  /// A policy that performs zero writes. Use with
  /// `MemoryCell.open(loadOnOpen: false, policy: MemoryWritePolicy.replay)`.
  ///
  /// Equivalent to `const MemoryWritePolicy(enabled: false)`. The [mode]
  /// and [debounce] fields default to their usual values but are never
  /// read because [enabled] is `false`.
  ///
  /// ### When to use
  /// In a Causal Replay host: open the cell with `loadOnOpen: false` so
  /// the historical value is not loaded, pass [replay] so the historical
  /// pulses are not written back, and feed the recorded pulses through
  /// the cell. The cell emits the same [MemoryPulse]s the original run
  /// emitted, without duplicating writes to the durable store.
  ///
  /// ### Non-obvious
  /// - **`loadOnOpen: false` is part of the replay contract.** Passing
  ///   [replay] without `loadOnOpen: false` still loads the last stored
  ///   value, which is usually not what a replay host wants (it should
  ///   start from [MemoryCell.open]'s [MemoryCell.open] `initial`, not
  ///   the current durable value).
  /// - **Replay is not a write barrier on `save()`.** A caller that calls
  ///   [MemoryCell.save] directly on a cell opened with [replay] still
  ///   gets `null` back (no write); the policy short-circuits before any
  ///   store call. See [MemoryCell.save]'s contract.
  static const MemoryWritePolicy replay = MemoryWritePolicy(enabled: false);
}