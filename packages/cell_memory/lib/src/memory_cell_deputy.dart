// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The memory-typed deputy of a [MemoryCell].
///
/// Shares the principal's runtime, store, and codec through the principal
/// walk ([MemoryCellNucleus.runtime] / [slots]). Unlike a `ValueCell`
/// deputy, the nucleus has `bind: null`: a pulse delivered to a memory
/// receptor is an adopt, and linking the deputy to the principal would
/// re-deliver every [MemoryPulse] into `apply` — the echo guard would miss
/// it because the source is the principal. The deputy's own registry
/// therefore only hears actions run *through* the deputy; the dispatcher
/// mirrors those pulses to the principal's registry instead.
///
/// ### Non-obvious
/// - **`bind: null` on the nucleus is deliberate.** A memory receptor
///   treats an incoming pulse as an adopt. If the deputy were bound to
///   the principal, every pulse the principal emitted would be delivered
///   back into the deputy's receptor and adopted twice. The echo guard
///   that catches a direct loop by source identity cannot catch this
///   shape, because the pulse's source is the principal (which is not
///   the deputy). Leaving `bind` null avoids the re-delivery entirely;
///   the deputy's registry still routes actions run through the deputy
///   to the principal's registry.
/// - **The receptor is cloned from the principal, not shared.** The
///   principal's receptor is already activated; reusing it on a second
///   cell would corrupt the activation state. Each deputy clones the
///   principal's receptor, so the deputy is a fresh activation over the
///   same logical behaviour.
/// - **The chained test rule narrows, it does not replace.** When the
///   caller supplies a `testRule` that is not [TestCell.allowAll], the
///   deputy chains the principal's rule *and* the caller's, so the
///   deputy can only narrow what the principal allows — never widen it.
/// - **The `modifiable` set is what the framework checks when a call
///   arrives.** Adding this deputy's own tear-offs to that set is what
///   lets the caller's `testRule` see the specific function being
///   invoked; membership alone does not decide the outcome, because the
///   framework always runs the cell's `validate.action`.
final class _MemoryCellDeputy<T> extends MemoryCell<T> with Deputy<MemoryCell<T>> {
  _MemoryCellDeputy(
      MemoryCell<T> bind, {
        DeputyContext context = DeputyContext.system,
        TestCell testRule = TestCell.allowAll,
        EphemeralPolicy? ephemeralPolicy,
        Synapses synapses = Synapses.enabled,
      })  : _principal = bind,
        super._(MemoryCellNucleus.evolve(
        principal: bind._nucleus,
        // No bind: `CellBase.fromNucleus` must not link the deputy to the
        // principal's synapses (see the class doc).
        bind: null,
        // The deputy's own receptor clone, unactivated: `fromNucleus`
        // activates it on the deputy. Never reuse the principal's
        // activated receptor.
        receptor: bind._nucleus.receptor.clone,
        testRule: identical(testRule, TestCell.allowAll)
            ? null
            : TestCell<Cell>.chain([bind._nucleus.testRule, testRule]),
        context: identical(context, DeputyContext.system) ? null : context,
        synapses: synapses,
        ephemeralPolicy: ephemeralPolicy,
      ));

  final MemoryCell<T> _principal;

  /// The `Deputy` mixin's `unmodifiable` casts `_nucleus.bind` — null here —
  /// so it resolves the principal's cached view instead.
  @override
  MemoryCell<T> get unmodifiable => _principal.unmodifiable;

  /// The principal's manifest plus this deputy's own `apply` and tear-offs.
  /// Membership only sets the vetted bit; `CellBase.apply` always runs
  /// `validate.action`, and the deputy's chained rule is what narrows.
  @override
  Iterable<Function> get modifiable => {
    ..._principal.modifiable,
    apply<dynamic>,
    _load,
    _save,
    _unload,
    _attach,
    _detach,
    _close,
    _remove,
  };
}

/// Drops every pulse that is not a [MemoryCommand].
///
/// `TestCell.readOnly.call` returns `true` for pulses, so it does not stop
/// an adopt on its own; this rule is the adopt half of the unmodifiable
/// view's gate.
final TestCell<Cell> _dropAdopts = TestCell<Cell>(
      (object, {host, arguments, user}) {
    if (object is MemoryCommand) return true;
    return object is! Pulse;
  },
);

/// The read-only view of a [MemoryCell].
///
/// A [MemoryCell] deputy sharing the principal's runtime, with `validate`
/// chained to reject every function action and every adopt pulse. The
/// public durability methods are sealed with [UnsupportedError] *before*
/// `apply`, exactly the way `UnmodifiableValueCell` seals `value`:
/// `TestCell.readOnly` alone cannot stop a method that forgot to call
/// `apply`.
///
/// ### When to use
/// Use [UnmodifiableMemoryCell] when handing a [MemoryCell] to a UI
/// listener, a downstream cell, or any consumer that must observe the
/// retained value without being able to change it. Obtain one with
/// [MemoryCell.unmodifiable]; do not construct one directly.
///
/// Do **not** use [UnmodifiableMemoryCell] when the caller needs to
/// write, save, load, unload, attach, detach, close, or remove. Every one
/// of those operations throws on the read-only view; hand the principal
/// cell instead.
///
/// ### How it works
/// 1. **Shares the principal's runtime.** The underlying state (value,
///    revision, generation, errors) is the principal's; a read through
///    the read-only view and a read through the principal see the same
///    data.
/// 2. **Chains three rules into `validate`.** The principal's own
///    integrity rule (so the read-only view cannot be narrower than what
///    the principal already allows), [TestCell.readOnly] (so a function
///    action cannot pass), and an adopt-dropping rule (so a
///    [Pulse] cannot be adopted through the read-only view's receptor).
/// 3. **Seals every durability method.** `load`, `save`, `unload`,
///    `attach`, `detach`, `close`, and `remove` throw [UnsupportedError]
///    on entry, *before* `apply`. The read-only contract therefore does
///    not depend on the caller remembering to go through `apply` — the
///    method itself refuses.
/// 4. **Seals its own deputy escape hatch.** `deputy` returns `this`
///    regardless of arguments; the inherited method would build a
///    mutable deputy around the read-only view.
///
/// ### Non-obvious
/// - **The seals are before `apply`, not inside it.** A caller that
///   forgets to route an operation through `apply` is exactly the shape
///   `TestCell.readOnly` cannot stop. The `UnsupportedError` fires the
///   moment the method is called, which is the only place a forgotten
///   route can be caught.
/// - **`load` and `save` are sealed for the same reason as `close` and
///   `remove`.** A read-only view that could `save` would let a caller
///   force a write of a value it cannot change but could, at least in
///   principle, race with a writable view. A read-only view that could
///   `load` would let a caller replace the principal's value with a
///   stale one. Both are refused.
/// - **`unmodifiable` returns `this`.** Calling `.unmodifiable` on a
///   read-only view is a no-op; there is nothing narrower than the
///   read-only view to return.
/// - **`deputy` returns `this`, not a new deputy.** A mutable deputy
///   around the read-only view would be a security hole — the caller
///   could write through the deputy. Returning `this` makes the read-only
///   contract hold for every call shape.
/// - **The `validate` chain is lazy.** It is built on first access and
///   cached; a caller that reads `validate` before any action runs pays
///   the construction cost once. After that it is a single field read.
///
/// ### See also
/// - [MemoryCell] — the writable cell this is a read-only view of.
/// - [MemoryCell.unmodifiable] — the method that returns this type.
/// - [TestCell.readOnly] — the framework rule this view chains in.
/// - [TestCell.chain] — the combinator used to build the chained rule.
///
/// ### AI Agent Guide
/// **Layer:** Memory — the read-only view of a [MemoryCell]. Not a Cell
/// factory, not a Flow operator, not a Tissue book.
/// **When to use:** hand a memory cell to a consumer that must observe
/// but not write. The canonical case is a UI listener or a downstream
/// derived cell.
/// **When NOT to use:** when the caller needs any durability operation —
/// every one of them throws. Use the principal cell instead.
/// **Live signature:** `final class UnmodifiableMemoryCell<T> extends
/// _MemoryCellDeputy<T>` — pinned at `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryCell] (the writable principal) or a
/// [MemoryCell] deputy (which narrows via a caller-supplied
/// `testRule` but remains writable where the rule allows).
/// [UnmodifiableMemoryCell] is the strongest read-only guarantee the
/// package offers.
/// **Guide:** see the memory HowTo for "the three deputy shapes".
/// **Example:** `example/memory_example.dart`.
/// **Cross-layer:** a read-only view is the safe way to pass a memory
/// cell into a `Cell.observe` effect or a `Cell.derive` project; the
/// downstream cell still receives the value, and the read-only view
/// cannot be used to write it back.
final class UnmodifiableMemoryCell<T> extends _MemoryCellDeputy<T> {
  UnmodifiableMemoryCell._(super.bind) : super(testRule: TestCell.readOnly);

  /// The principal's rule, read-only action gating, and adopt dropping.
  ///
  /// Three rules chained into one gate:
  /// 1. **The principal's integrity rule** — the read-only view cannot be
  ///    narrower than what the principal already allows, so any action
  ///    the principal would accept is still permitted by the read-only
  ///    view's gate.
  /// 2. **[TestCell.readOnly]** — rejects every function action. This is
  ///    the action half of the read-only contract.
  /// 3. **Adopt dropping** — rejects every [Pulse], including a
  ///    [MemoryPulse], so a caller cannot route a value into the
  ///    read-only view's receptor by hand. This is the value half of the
  ///    read-only contract.
  ///
  /// The chain is lazy — built on first access and cached.
  @override
  late final TestCell validate = TestCell<Cell>.chain([
    _principal._nucleus.testRule,
    TestCell.readOnly,
    _dropAdopts,
  ]);

  /// Sealed — a read-only view cannot load.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. A read-only view that could load would let a caller
  /// replace the principal's value with a stale record; the read-only
  /// contract refuses.
  ///
  /// ### Non-obvious
  /// - **The throw is unconditional.** Unlike the `validate` chain, this
  ///   is not a rule the caller can override. A test that wants to
  ///   exercise the load path must use the principal cell.
  @override
  Future<T?> load() => throw UnsupportedError(
      'MemoryCell: cannot call load() on the read-only view. '
          'Use the principal cell instead.');

  /// Sealed — a read-only view cannot save.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. A read-only view that could save would let a caller
  /// force a write of a value it cannot change; the read-only contract
  /// refuses.
  @override
  Future<MemoryEnvelope?> save() => throw UnsupportedError(
      'MemoryCell: cannot call save() on the read-only view. '
          'Use the principal cell instead.');

  /// Sealed — a read-only view cannot unload.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. Unloading flushes and closes the cell; either operation
  /// would change the principal's lifecycle. The read-only contract
  /// refuses.
  @override
  Future<void> unload() => throw UnsupportedError(
      'MemoryCell: cannot call unload() on the read-only view. '
          'Use the principal cell instead.');

  /// Sealed — a read-only view cannot attach an upstream cell.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. Attaching installs an observer and lets future pulses
  /// update the retained value; that is a write. The read-only contract
  /// refuses.
  ///
  /// ### Parameters:
  /// * [upstream]: Ignored. The method throws before reading it.
  /// * [project]: Ignored. The method throws before reading it.
  /// * [saveOnUpdate]: Ignored. The method throws before reading it.
  @override
  Future<void> attach(
    Cell upstream, {
    T? Function(Pulse pulse)? project,
    bool saveOnUpdate = false,
  }) =>
      throw UnsupportedError(
          'MemoryCell: cannot call attach() on the read-only view. '
              'Use the principal cell instead.');

  /// Sealed — a read-only view cannot detach an upstream cell.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. Detaching clears the observer and stops future pulses
  /// from updating the value; that is a lifecycle write. The read-only
  /// contract refuses.
  @override
  Future<void> detach() => throw UnsupportedError(
      'MemoryCell: cannot call detach() on the read-only view. '
          'Use the principal cell instead.');

  /// Sealed — a read-only view cannot close.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. Closing flushes, detaches, and releases the store; that
  /// is a terminal lifecycle write. The read-only contract refuses.
  @override
  Future<void> close() => throw UnsupportedError(
      'MemoryCell: cannot call close() on the read-only view. '
          'Use the principal cell instead.');

  /// Sealed — a read-only view cannot remove the durable record.
  ///
  /// Throws [UnsupportedError] on entry, before the framework's action
  /// path runs. Removing deletes the record; that is a terminal write.
  /// The read-only contract refuses.
  ///
  /// ### Parameters:
  /// * [detach]: Ignored. The method throws before reading it.
  @override
  Future<void> remove({bool detach = true}) => throw UnsupportedError(
      'MemoryCell: cannot call remove() on the read-only view. '
          'Use the principal cell instead.');

  /// Returns `this` — a read-only view is already unmodifiable.
  ///
  /// There is nothing narrower to return, so this is a no-op.
  @override
  MemoryCell<T> get unmodifiable => this;

  /// Returns itself for every parameter set.
  ///
  /// The inherited [MemoryCell.deputy] would build a *mutable* deputy
  /// around the read-only view, which would be a security hole — the
  /// caller could write through the deputy. Returning `this` makes the
  /// read-only contract hold for every call shape.
  ///
  /// ### Parameters:
  /// * [ephemeralPolicy]: Ignored. The method returns `this`.
  /// * [context]: Ignored. The method returns `this`.
  /// * [testRule]: Ignored. The method returns `this`.
  /// * [synapses]: Ignored. The method returns `this`.
  ///
  /// ### Returns:
  /// `this` — the same [UnmodifiableMemoryCell] instance.
  ///
  /// ### Non-obvious
  /// - **The parameters are marked `covariant` so that a caller can pass
  ///   a narrower type without a cast.** They have no effect on the
  ///   result.
  @override
  FutureOr<MemoryCell<T>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) =>
      this;
}