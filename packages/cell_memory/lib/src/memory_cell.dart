// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:meta/meta.dart' show visibleForTesting;

import 'codec.dart';
import 'envelope.dart';
import 'id.dart';
import 'memory_pulse.dart';
import 'policy.dart';
import 'scheduler.dart';
import 'store.dart';

part 'memory_cell_nucleus.dart';
part 'memory_cell_chain.dart';
part 'memory_cell_deputy.dart';

/// A durable [Cell] implementation that persists its state to a [MemoryStore].
///
/// [MemoryCell] acts as a managed wrapper around an in-memory state, ensuring
/// that transitions are recorded and can be recovered across application
/// restarts. It provides integrated support for optimistic concurrency
/// control using revision tracking and unique generation identifiers.
///
/// Accepted ingress (synapse delivery, a transaction commit, or an attached
/// upstream via [attach]) adopts the pulse payload as the retained value,
/// emits a [MemoryPulse] of [MemoryEvent.applied], and schedules a store
/// write per [policy]. [load] and [unload] are the public durability
/// surface. A rejected pulse emits nothing and writes nothing.
///
/// ### When to use
/// Use [MemoryCell] when a reactive value must survive a process restart:
/// remembered settings, a last-known selection, a persisted counter, an
/// offline-tolerant cache of the latest read from a remote source.
///
/// Open it with [MemoryCell.open]. For the two-cell shape — a domain cell
/// whose accepted pulses should be persisted — use `remember`, which calls
/// [MemoryCell.open] followed by [attach] with an optional `seed` step in
/// between.
///
/// Do **not** use [MemoryCell] as a general-purpose `Cell` subclass.
/// [MemoryCell] carries durability semantics (a store, a codec, a write
/// policy, a lifecycle) that a plain [Cell] does not have. Reach for
/// `Cell.state` or `Cell.ingress` first; reach for [MemoryCell] only when
/// the durability is the point.
///
/// ### How it works
/// 1. **[MemoryCell.open]** — allocates one runtime per open, builds the
///    one-stage dispatcher receptor chain, and (unless `loadOnOpen` is
///    `false`) calls [load].
/// 2. **Ingress** — an accepted pulse (from a synapse, a transaction
///    commit, an attached upstream, or the runtime's own recovery paths)
///    is encoded, adopted as the retained value, marked dirty when the
///    encoded payload changed, and a write is scheduled per [policy].
/// 3. **Write** — a scheduled write captures the current value and calls
///    [MemoryStore.write] under compare-and-swap. A successful write
///    advances [revision] and emits [MemoryEvent.stored]; a failed write
///    reports on [errors] and leaves [dirty] true.
/// 4. **Durability surface** — [load], [save], [unload], [remove], and
///    [close] are the public methods a caller uses to drive the lifecycle
///    explicitly; [attach] and [detach] wire and unwire an upstream cell.
///
/// ### Non-obvious
/// - **The public methods route through `Cell.apply`, not around it.**
///   Each public method builds a command pulse and hands it to the
///   framework; the receptor chain dispatches it to the matching action
///   body. That is what makes the [TestCell] gate apply to every
///   durability operation and what lets a deputy narrow which actions are
///   allowed. A caller that wants to bypass the gate must not — the
///   durability surface is deliberately gated.
/// - **The deputy's actions are mirrored to the principal's registry.**
///   When a public method is called through a context-only deputy, the
///   result pulse reaches the principal's registry *first* and the
///   deputy's *second*. Two registries, one callback each — never a
///   second delivery on the same registry.
/// - **The receptor chain is one dispatcher stage, no strategy.** The
///   chain returns `null` so the framework never broadcasts a second
///   time; the action body forwards the pulse through the receptor
///   continuation instead. A drop calls the continuation never.
/// - **Ingress is adopted by the codec, not by `T.==`.** Two domain
///   objects that compare equal as Dart values can still differ once
///   encoded, or the reverse. `dirty` reflects the encoded comparison.
/// - **[value] after [unload]** is `null`. Read [loaded] before trusting
///   it: the durable record, not the in-memory value, is the retained
///   copy.
/// - **The public methods return futures, not outcomes.** A [Cell.apply]
///   rejection surfaces as a [StateError] from the returned future; a
///   failure inside the action body (`MemoryCorrupt`, `MemoryConflict`,
///   [StateError]) travels on the reply untouched. There is no
///   [ApplyOutcome] returned to the caller of a durability method.
///
/// ### See also
/// - [MemoryCell.open] — the primary construction path.
/// - [MemoryPulse] — the durability signal this cell emits.
/// - [MemoryEvent] — the five event kinds those pulses report.
/// - [MemoryStore] — the backend contract this cell consumes.
/// - [MemoryWritePolicy] — the write-through configuration.
/// - [remember] — one-call sugar for open + attach + seed.
///
/// ### AI Agent Guide
/// **Layer:** Memory — this is the durable Cell. Not a `Flow` operator,
/// not a `Tissue` book. Memory retains the **latest** value; the ledger
/// retains the **causality**; this class durably persists that latest
/// value and emits it as a reactive signal.
/// **When to use:** a BRD says "remember this across restarts", "persist
/// this setting", or "load the last known value on boot", and a domain
/// cell needs to follow it.
/// **When NOT to use:**
///   - for causal history (that is the ledger);
///   - when the value is genuinely ephemeral — a `Cell.state` with no
///     durability requirement is simpler;
///   - as a substitute for a `cell_tissue` book — memory stores one value
///     per id, not a collection;
///   - as a general-purpose `Cell` subclass — the durability surface is
///     the point, not a side effect.
/// **Live signature:** `final class MemoryCell<T> extends CellBase` —
/// pinned at `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** `Cell.state` (ephemeral state, no durability)
/// or `TissueValue` (governed reserve book). [MemoryCell] is durable
/// state, one record per id.
/// **Guide:** see the memory HowTo for "remembering a `Cell.state`" and
/// "the two-holds split" (a cell has one immutable configuration and one
/// mutable runtime).
/// **Example:** `example/memory_example.dart`.
/// **Cross-layer:** a `Cell.observe` effect that writes into a
/// [MemoryCell] is the Flow → Memory glue for persistence; the *decision*
/// about what to persist stays in a `cell_flow` instruction upstream.
/// **Minimal compilable example**
/// ```dart
/// final store = InMemoryMemoryStore();
/// final counter = await MemoryCell.open<int>(
///   id: 'counter',
///   store: store,
///   codec: JsonMemoryCodec<int>.identity(),
///   initial: 0,
/// );
/// print(counter.value); // 0
/// await counter.close();
/// await store.close();
/// ```
final class MemoryCell<T> extends CellBase {

  MemoryCell._(MemoryCellNucleus<T> super.nucleus)
      : _nucleus = nucleus,
        super.fromNucleus();

  /// The typed view of the cell's nucleus.
  ///
  /// The framework's own nucleus accessor is library-private, so this is a
  /// *shadow*, not an override: both fields point at the same nucleus, each
  /// under its own library-private name. It is initialized in the
  /// initializer list — before the base nucleus setup runs its body — which
  /// is exactly what avoids a `late` shadow trap. Do not turn this into a
  /// `late` field set in a constructor body.
  final MemoryCellNucleus<T> _nucleus;

  /// Opens a memory cell.
  ///
  /// [id] is the stable memory id — the file name or document id. It is
  /// never derived from `Cell.id`, which the framework assigns per process.
  /// [loadOnOpen] defaults to `true`; pass `false` together with
  /// [MemoryWritePolicy.replay] during Causal Replay.
  ///
  /// [ownsStore] is `false` by default: [close] only closes [store] when
  /// this cell opened it (for example a single-cell `FileMemoryStore.file`).
  ///
  /// ### When to use
  /// Use [MemoryCell.open] when the caller needs a durable cell that is
  /// **not** following an upstream domain cell. The canonical uses are:
  /// - a memory cell driven by direct ingress (a save button, a network
  ///   response);
  /// - a memory cell that downstream cells are bound to (the memory cell
  ///   is the source of truth, not the follower);
  /// - a memory cell that is opened, inspected, and then attached to a
  ///   domain in a second step (the `remember` shape, unwound).
  ///
  /// For the two-cell shape — a domain cell whose accepted pulses are
  /// persisted — prefer `remember`, which calls [MemoryCell.open],
  /// optionally seeds the domain with the loaded value, and then attaches.
  ///
  /// ### How it works
  /// 1. **Validate the id** — the shared grammar is checked before any IO,
  ///    so an illegal id is an [ArgumentError] in the caller's frame.
  /// 2. **Allocate the runtime** — one per open. A clone or deputy walks
  ///    the principal chain back to exactly this runtime; two opens never
  ///    share one.
  /// 3. **Build the receptor chain** — the one-stage dispatcher chain that
  ///    maps action pulses to action bodies. The receptor is not activated
  ///    here; the base nucleus construction activates it.
  /// 4. **Construct the nucleus and cell** — the slots, receptor, and
  ///    synapses are folded into a nucleus; the cell wraps it.
  /// 5. **Load (unless `loadOnOpen: false`)** — [MemoryCell.load] runs,
  ///    which reads the store, decodes the payload, and emits one
  ///    [MemoryEvent.loaded] pulse on a hit.
  /// 6. **Return the cell** — [MemoryCell.loaded], [MemoryCell.value], and
  ///    every other public state getter are correct before the caller
  ///    receives it.
  ///
  /// ### Non-obvious
  /// - **`loadOnOpen: false` is not "skip the load forever".** The cell
  ///   still has a store and a policy; a later [MemoryCell.load] will
  ///   hydrate it. The flag exists for the Causal Replay case, where the
  ///   historical pulses should be replayed on top of `initial`, not on
  ///   top of the current durable value.
  /// - **A failed load does not leave a half-open cell.** If
  ///   [MemoryCell.load] throws (a [MemoryCorrupt] envelope, a
  ///   [MemoryIoException], a codec mismatch), the cell is closed before
  ///   the error propagates. A caller that catches the open error does not
  ///   leak a listener or a store.
  /// - **The receptor host is `Cell`, not `MemoryCell<T>`.** The
  ///   inherited `_CellDeputy` type would fail activation if the receptor
  ///   were narrowed to `MemoryCell<T>`; the dispatcher chain handles the
  ///   host dynamically. This is not visible to the caller but it is why
  ///   the receptor is built as `Receptor<Cell>.instruction(...)` rather
  ///   than as a typed memory receptor.
  /// - **`scheduler` defaults to `TimerScheduler`.** Tests pass a
  ///   `ManualScheduler` so no test waits out the debounce window on a
  ///   real timer.
  ///
  /// ### Parameters:
  /// * [id]: The stable memory id — the file name or document id. Must
  ///   satisfy [MemoryIdGrammar]. Required.
  /// * [store]: The durable backend. Required. Use [InMemoryMemoryStore]
  ///   for tests and replay hosts, `FileMemoryStore` for local disk, or a
  ///   cloud backend.
  /// * [codec]: How a value of type [T] is encoded and decoded. Required.
  ///   Use [JsonMemoryCodec.identity] for JSON-shaped values,
  ///   [JsonMemoryCodec.mapped] for a `toJson` / `fromJson` pair.
  /// * [initial]: The value used before a load hit and after an unload.
  ///   Optional; `null` is a valid initial value.
  /// * [context]: The [Context] the cell runs under. Defaults to
  ///   [Context.system].
  /// * [policy]: The write-through configuration. Defaults to a debounced
  ///   300 ms policy. Pass [MemoryWritePolicy.replay] for Causal Replay.
  /// * [loadOnOpen]: Whether to load the stored value on open. Defaults to
  ///   `true`. Pass `false` with [MemoryWritePolicy.replay] during replay.
  /// * [scheduler]: The debounce scheduler. Defaults to `TimerScheduler`;
  ///   tests pass a `ManualScheduler` for determinism.
  /// * [ownsStore]: Whether closing the cell closes [store]. Defaults to
  ///   `false`. Pass `true` only when the store was opened for this cell
  ///   alone.
  ///
  /// ### Returns:
  /// The opened [MemoryCell]. Its loaded value (if any) has already been
  /// applied; future ingress is routed through the receptor chain.
  ///
  /// ### Example: A persisted counter
  /// ```dart
  /// final store = InMemoryMemoryStore();
  /// final counter = await MemoryCell.open<int>(
  ///   id: 'counter',
  ///   store: store,
  ///   codec: JsonMemoryCodec<int>.identity(),
  ///   initial: 0,
  /// );
  ///
  /// print(counter.value);  // 0 on a fresh store, loaded value otherwise
  /// print(counter.loaded); // true
  ///
  /// await counter.close();
  /// await store.close();
  /// ```
  ///
  /// ### See also
  /// - [MemoryCell.load] — what open calls by default.
  /// - [MemoryCell.attach] — the second step of the `remember` shape.
  /// - [MemoryIdGrammar] — the id grammar every open must satisfy.
  /// - [MemoryWritePolicy] — the write configuration.
  ///
  /// ### AI Agent Guide
  /// **Layer:** Memory — the primary constructor. Not a Cell factory, not
  /// a Flow operator. A store persists one record; a cell wraps one
  /// store record.
  /// **When to use:** open a durable cell. The default constructor of the
  /// memory package; the one-call `remember` wraps it plus `attach`.
  /// **When NOT to use:** the two-cell shape — use `remember` (which calls
  /// this); a plain `Cell.state` when durability is not required.
  /// **Live signature:** `static Future<MemoryCell<T>> open<T>({required
  /// String id, required MemoryStore store, required MemoryCodec<T>
  /// codec, T? initial, Context context = Context.system,
  /// MemoryWritePolicy policy = const MemoryWritePolicy(), bool
  /// loadOnOpen = true, MemoryScheduler? scheduler, bool ownsStore =
  /// false})` — pinned at `cell_memory: 1.1.0`.
  /// **Do NOT confuse with:** `MemoryCell.open` vs `remember` — `remember`
  /// is open + attach; `open` is only the open half.
  /// **Guide:** see the memory HowTo for "choosing a store backend" and
  /// "open vs remember".
  /// **Example:** `example/memory_example.dart`.
  /// **Cross-layer:** the id passed here is a durable name; `Cell.id` is a
  /// per-process identity. The two namespaces are unrelated.
  /// **Minimal compilable example**
  /// ```dart
  /// final store = InMemoryMemoryStore();
  /// final counter = await MemoryCell.open<int>(
  ///   id: 'counter',
  ///   store: store,
  ///   codec: JsonMemoryCodec<int>.identity(),
  ///   initial: 0,
  /// );
  /// print(counter.loaded); // true
  /// await counter.close();
  /// await store.close();
  /// ```
  static Future<MemoryCell<T>> open<T>({
    required String id,
    required MemoryStore store,
    required MemoryCodec<T> codec,
    T? initial,
    Context context = Context.system,
    MemoryWritePolicy policy = const MemoryWritePolicy(),
    bool loadOnOpen = true,
    MemoryScheduler? scheduler,
    bool ownsStore = false,
  }) async {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'memory id must not be empty');
    }
    // The shared grammar, without the Windows device-name rule: `CON`
    // stays a legal Firestore id and an illegal file id.
    MemoryIdGrammar.check(id);
    // One runtime per open: two opens must never share one, and a clone or
    // deputy must always walk back to exactly this holder.
    final runtime = MemoryRuntime<T>(initial);
    final MemoryCellSlots<T> slots = (
    memoryId: id,
    store: store,
    codec: codec,
    policy: policy,
    scheduler: scheduler ?? TimerScheduler(),
    ownsStore: ownsStore,
    runtime: runtime,
    );
    // The receptor is the one-stage dispatcher chain (Fork Dispatcher, the
    // Phase 1 spike's verdict): one `Instruction.future` stage, no strategy.
    // The chain is built once, unactivated, stored on the nucleus, and
    // activated by `CellBase.fromNucleus`. Every instruction resolves its
    // host through the framework's `cell` argument — never a captured
    // runtime local — so a clone or deputy runs the action on its own
    // nucleus.
    //
    // The receptor's host type is `Cell`, not `MemoryCell<T>`: the
    // inherited `_CellDeputy` (Phase 2/3) inherits this receptor, and a
    // `MemoryCell<T>`-hosted receptor clone would fail activation there
    // (the deputy is not a `MemoryCell`). Instruction dispatch is dynamic,
    // so a real memory host still reaches the action bodies; a non-memory
    // host fails inside the framework's contained instruction boundary.
    final receptor = Receptor<Cell>.instruction(
        _memoryDispatcherChain<T>(_memoryCatalog<T>()));
    final synapses = Synapses();
    final nucleus = MemoryCellNucleus<T>(
      slots: slots,
      receptor: receptor,
      context: context,
      synapses: synapses,
    );
    final cell = MemoryCell<T>._(nucleus);
    if (loadOnOpen) {
      try {
        await cell.load();
      } catch (_) {
        // The cell never reaches the caller: release its stream so a
        // failed open does not leak listeners.
        cell._disposeAfterFailedOpen();
        rethrow;
      }
    }
    return cell;
  }

  // ── capability manifest ───────────────────────────────────────────────
  //
  // Stable tear-offs, one per action. Each tear-off only builds a
  // [MemoryCommand] and returns it — no I/O. `CellBase.apply` runs the
  // gate, invokes the tear-off, and hands the returned command to the
  // receptor chain, whose instruction does the I/O exactly once.

  late final Pulse Function({required Completer<T?> reply}) _load = _loadCommand;

  Pulse _loadCommand({required Completer<T?> reply}) => MemoryCommand<T>(MemoryAction.load, reply: reply);

  late final Pulse Function({required Completer<MemoryEnvelope?> reply}) _save = _saveCommand;

  Pulse _saveCommand({required Completer<MemoryEnvelope?> reply}) => MemoryCommand<T>(MemoryAction.save, reply: reply);

  late final Pulse Function({required Completer<void> reply}) _unload = _unloadCommand;

  Pulse _unloadCommand({required Completer<void> reply}) => MemoryCommand<T>(MemoryAction.unload, reply: reply);

  late final Pulse Function({
    required Completer<void> reply,
    required Cell source,
    T? Function(Pulse pulse)? project,
    bool saveOnUpdate,
  }) _attach = _attachCommand;

  Pulse _attachCommand({
    required Completer<void> reply,
    required Cell source,
    T? Function(Pulse pulse)? project,
    bool saveOnUpdate = false,
  }) => MemoryCommand<T>(
    MemoryAction.attach,
    reply: reply,
    source: source,
    project: project,
    saveOnUpdate: saveOnUpdate,
  );

  late final Pulse Function({required Completer<void> reply}) _detach = _detachCommand;

  Pulse _detachCommand({required Completer<void> reply}) => MemoryCommand<T>(MemoryAction.detach, reply: reply);

  late final Pulse Function({required Completer<void> reply}) _close = _closeCommand;

  Pulse _closeCommand({required Completer<void> reply}) => MemoryCommand<T>(MemoryAction.close, reply: reply);

  late final Pulse Function({required Completer<void> reply, bool detach}) _remove = _removeCommand;

  Pulse _removeCommand({required Completer<void> reply, bool detach = true}) => MemoryCommand<T>(MemoryAction.remove, reply: reply, detach: detach);

  @override
  Iterable<Function> get modifiable => {apply<dynamic>, _load, _save, _unload, _attach, _detach, _close, _remove};

  /// Submits [command] through `CellBase.apply` and returns the reply
  /// channel of the public method that built it.
  ///
  /// [ApplyRejected] is the integrity gate: the tear-off never entered the
  /// instruction. It surfaces as a [StateError]; the instruction's own
  /// failures (`MemoryCorrupt`, `MemoryConflict`, `StateError`) travel on
  /// the reply completer untouched. These methods never pass `tx`, so
  /// `ApplyStaged` cannot occur.
  Future<R> _submit<R>(ApplyCommand command, Completer<R> reply, String name) {
    final outcome = apply(command);
    if (outcome is ApplyRejected) {
      return Future.error(StateError('$name rejected'));
    }
    if (outcome is Future<ApplyOutcome>) {
      return outcome.then((next) {
        if (next is ApplyRejected) throw StateError('$name rejected');
        return reply.future;
      });
    }
    return reply.future;
  }

  // ── deputies ───────────────────────────────────────────────────────────

  /// The durability action [fn] tears off, or `null` when [fn] is not one
  /// of this cell's action tear-offs (including `Cell.apply`).
  ///
  /// Tear-offs are per instance, so identity — not equality — is the test:
  /// a deputy's save tear-off is never identical to the principal's, by
  /// construction.
  ///
  /// ### Parameters:
  /// * [fn]: The function to classify. Typically a tear-off submitted to a
  ///   cell's `apply`.
  ///
  /// ### Returns:
  /// The matching [MemoryAction], or `null` when [fn] is not one of this
  /// cell's action tear-offs.
  ///
  /// ### Non-obvious
  /// - **The comparison is by identity, not by equality.** Two
  ///   tear-offs that call the same method are not equal under `==`;
  ///   identity is the only test that catches the deputy case, where the
  ///   tear-off is a distinct object on a distinct cell instance.
  /// - **`Cell.apply` itself returns `null`.** It is not a durability
  ///   action; it is the framework method that submits commands.
  MemoryAction? actionOf(Function fn) {
    if (identical(fn, _load)) return MemoryAction.load;
    if (identical(fn, _save)) return MemoryAction.save;
    if (identical(fn, _unload)) return MemoryAction.unload;
    if (identical(fn, _attach)) return MemoryAction.attach;
    if (identical(fn, _detach)) return MemoryAction.detach;
    if (identical(fn, _close)) return MemoryAction.close;
    if (identical(fn, _remove)) return MemoryAction.remove;
    return null;
  }

  /// A [TestCell] that allows only the durability actions in [allow].
  ///
  /// The only narrowing surface: a function passes only when the host maps
  /// it to an allowed action; a [MemoryCommand] always passes (its tear-off
  /// was already gated by `apply`, and rejecting here would hang the public
  /// method on its own reply completer); any other pulse passes only when
  /// [MemoryAction.apply] is allowed; everything else (arguments, link
  /// objects) passes. Installed through [TestCell.chain] — a plain
  /// `TestCell(rule)` never consults its rule for the action function.
  ///
  /// ### When to use
  /// Use [allow] when building a [TestCell] that should narrow a memory
  /// cell to a subset of durability actions — for example a "read-only"
  /// rule that permits [MemoryAction.load] but not [MemoryAction.save].
  ///
  /// Do **not** use [allow] for a plain action rule. The chained structure
  /// it produces is specifically what makes the gate read the action
  /// function; a bare `TestCell(rule)` is fine for non-memory cells.
  ///
  /// ### How it works
  /// The returned [TestCell] is a single-element [TestCell.chain] whose
  /// rule branches on the object's runtime type:
  /// 1. A [MemoryCommand] always passes — the tear-off that built it was
  ///    already gated by [Cell.apply], and re-rejecting here would leave
  ///    the public method waiting on its reply completer forever.
  /// 2. A bare [Pulse] passes only when [MemoryAction.apply] is in
  ///    [allow] — the pulse will reach the adopt path.
  /// 3. A [Function] passes only when [actionOf] maps it to an allowed
  ///    action. Any function not recognized by [actionOf] is rejected.
  /// 4. Everything else (arguments, link objects, user data) passes.
  ///
  /// ### Parameters:
  /// * [allow]: The set of [MemoryAction]s to permit. Required.
  ///
  /// ### Returns:
  /// A [TestCell] that narrows a memory cell to [allow].
  ///
  /// ### Non-obvious
  /// - **The [MemoryCommand] branch is not the caller's gate.** By the
  ///   time a command reaches the chain, its tear-off has already been
  ///   vetted by [Cell.apply]. Rejecting the command here would be
  ///   redundant for the tear-off and destructive for the reply — the
  ///   caller would hang waiting for a completer that never completes.
  /// - **`allow: {}` does not make a cell unmodifiable.** It narrows
  ///   the durability actions but does not seal the methods themselves; a
  ///   caller that wants a sealed view uses [unmodifiable] instead.
  static TestCell<Cell> allow(Set<MemoryAction> allow) =>
      TestCell<Cell>.chain([
        TestCell<Cell>((object, {host, arguments, user}) {
          if (object is MemoryCommand) return true;
          if (object is Pulse) return allow.contains(MemoryAction.apply);
          if (object is Function) {
            final h = host;
            if (h is MemoryCell) {
              final action = h.actionOf(object);
              if (action != null) return allow.contains(action);
            }
            return false;
          }
          // The framework vets the command's arguments record through
          // this rule after the command itself passed: the record is
          // not an action surface and must stay permitted. A null
          // compensation/user slot is equally not an action surface.
          if (object == null) return true;
          if (object is ({
            Map<Symbol, Object?>? namedArguments,
            List<Object?>? positionalArguments,
          })) {
            return true;
          }
          // The reply completer travels in the command's named
          // arguments; it is a completion channel, not an action
          // surface, and the command already passed the gate.
          if (object is Completer) return true;
          // Fail-closed: an object this gate does not recognize is
          // denied, not allowed by default.
          return false;
        }),
      ]);

  /// Creates a governed, memory-typed projection of this cell that shares
  /// its runtime.
  ///
  /// The returned deputy's rule is chained additively on top of this cell's
  /// rule — permissions can only narrow. Default arguments return `this`.
  ///
  /// ### When to use
  /// Use [deputy] when handing a memory cell to a consumer that should
  /// observe the value but be allowed only a subset of durability
  /// actions — typically a UI listener that may read but not write, or a
  /// module that may save but not remove.
  ///
  /// Do **not** use [deputy] when the caller needs the full durability
  /// surface. Pass the principal cell instead. Do not use it as a security
  /// boundary against a trusted caller — that is not its purpose. A
  /// [deputy] narrows the actions; it does not seal the methods.
  ///
  /// ### How it works
  /// 1. **Causal check** — a new [DeputyContext] must be a direct
  ///    descendant of the current one, otherwise the call throws a
  ///    [StateError]. That is the same check the framework's own deputy
  ///    performs; it uses the published [Context.lineage] surface because
  ///    the framework's own ancestry check reads a private field.
  /// 2. **Identity preservation** — when no attenuation is requested
  ///    (`ephemeralPolicy` is null, `context` and `testRule` are the
  ///    defaults, `synapses` is default), [deputy] returns `this`. A
  ///    no-op deputy is not created.
  /// 3. **Deputy construction** — otherwise a memory-typed deputy is
  ///    returned. It shares the principal's runtime, store, and codec,
  ///    narrows the actions via the caller's `testRule` (chained on top of
  ///    the principal's), and mirrors its result pulses to the principal's
  ///    registry.
  ///
  /// ### Parameters:
  /// * [ephemeralPolicy]: An optional lifecycle policy on the deputy.
  ///   Defaults to `null`.
  /// * [context]: The deputy's [DeputyContext]. Must be a direct
  ///   descendant of this cell's context when both are non-system.
  ///   Defaults to [DeputyContext.system] (no escalation check).
  /// * [testRule]: The narrowing rule. Chained additively on top of the
  ///   principal's rule. Defaults to [TestCell.allowAll] (no narrowing).
  /// * [synapses]: The deputy's egress configuration. Defaults to
  ///   [Synapses.enabled].
  ///
  /// ### Returns:
  /// `this` when no attenuation is requested, otherwise a memory-typed
  /// deputy sharing the principal's runtime.
  ///
  /// ### Non-obvious
  /// - **Escalation is impossible by construction.** The context check
  ///   runs before any deputy is built; a caller cannot construct a
  ///   deputy with a broader context than the principal's. A testRule is
  ///   chained additively; a caller cannot widen permissions by passing
  ///   a permissive rule.
  /// - **No-op deputy returns `this`, not a copy.** Identity preservation
  ///   is the default: a caller that does not attenuate gets back the
  ///   principal, not a peer. That keeps `identical(deputy, principal)`
  ///   true for the common case and avoids an unnecessary allocation per
  ///   deputy.
  /// - **The mirror is per-callback, not per-pulse.** A pulse resumed on
  ///   a deputy reaches the principal's registry first and the deputy's
  ///   second. Each registry receives exactly one callback for the pulse;
  ///   no observer sees the same pulse twice.
  @override
  FutureOr<MemoryCell<T>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    // Causal Integrity: the security context cannot escalate or bypass.
    // Same StateError as the framework deputies. The framework reads its
    // library-private `_parent`; the published surface exposes ancestry
    // only through `lineage`, so the check compares the Mandate.version /
    // identity lineages (a direct child adds exactly one version entry and
    // shares every base entry).
    if (!identical(context, DeputyContext.system) &&
        !identical(this.context, DeputyContext.system) &&
        !_isDirectDescendant(context, this.context)) {
      throw StateError(
        'Causal Integrity Violation: The new DeputyContext must be a direct '
            'descendant of the current context.',
      );
    }

    // Identity preservation: no proxy when no attenuation was requested.
    final bool isAttenuationRequested = ephemeralPolicy != null ||
        !identical(context, DeputyContext.system) ||
        !identical(testRule, TestCell.allowAll) ||
        !identical(synapses, Synapses.enabled);

    if (!isAttenuationRequested) {
      return this;
    }

    return _MemoryCellDeputy<T>(
      this,
      context: context,
      testRule: testRule,
      ephemeralPolicy: ephemeralPolicy,
      synapses: synapses,
    );
  }

  /// The cached read-only view. Sealed methods throw before `apply`, so the
  /// store is never touched through this projection.
  ///
  /// ### Non-obvious
  /// - **The view is cached.** Repeated reads return the same
  ///   [UnmodifiableMemoryCell] instance; calling [unmodifiable] twice
  ///   does not allocate twice.
  /// - **The seals are on the method, not on the gate.** A
  ///   read-only view rejects every durability method before the framework
  ///   action path runs, so a caller that bypasses the gate cannot write
  ///   through the view. See [UnmodifiableMemoryCell] for the seal list.
  @override
  late final MemoryCell<T> unmodifiable = UnmodifiableMemoryCell<T>._(this);

  /// The root cell of this cell's nucleus chain — the principal.
  MemoryCell<T> get _rootCell {
    MemoryCellNucleus<T> nucleus = _nucleus;
    while (nucleus.principal != null) {
      nucleus = nucleus.principal!;
    }
    return nucleus.cell as MemoryCell<T>;
  }

  /// Whether [child] descends from [base], using the published lineage
  /// surface (the framework's own ancestry check reads a private field
  /// that cross-package code cannot reach).
  ///
  /// A [DeputyContext] contributes no [Ontology] entries of its own, so a
  /// descendant shares the base's identity lineage exactly; an unrelated
  /// mandate built on a differently-identified base diverges. Depth
  /// (grandchild vs. direct child) is not observable from outside the
  /// framework package, so the check guards lineage membership — the
  /// escalation risk the [StateError] exists to stop — while the additive
  /// testRule chain keeps permissions narrowing-only.
  bool _isDirectDescendant(DeputyContext child, Context base) {
    final childIdentity = child.lineage(Ontology.identity);
    final baseIdentity = base.lineage(Ontology.identity);
    if (baseIdentity.isEmpty) {
      // Nothing to compare: both sides carry no identity lineage.
      return true;
    }
    if (childIdentity.length != baseIdentity.length) return false;
    for (var i = 0; i < baseIdentity.length; i++) {
      if (childIdentity[i] != baseIdentity[i]) return false;
    }
    return true;
  }

  /// The stable memory id. Names the record; never equals a `Cell.id`
  /// unless the caller chose one that happens to match.
  String get memoryId => _nucleus.slots.memoryId;

  /// The durable backend.
  MemoryStore get store => _nucleus.slots.store;

  /// The value codec.
  MemoryCodec<T> get codec => _nucleus.slots.codec;

  /// The write-through configuration.
  MemoryWritePolicy get policy => _nucleus.slots.policy;

  /// The debounce scheduler (injected for deterministic tests).
  MemoryScheduler get scheduler => _nucleus.slots.scheduler;

  /// Whether [close] closes [store].
  bool get ownsStore => _nucleus.slots.ownsStore;

  /// The cell's egress registry.
  ///
  /// Link downstream listeners with
  /// `memory.synapses.link(memory, downstreamCell: listener)`.
  Synapses get synapses => _nucleus.synapses;

  // ── forwarding the moved mutable state ────────────────────────────────
  //
  // Every field moved into `MemoryRuntime` keeps its cell-side name as a
  // forwarding getter/setter, so the method bodies below are untouched.

  T? get _value => _nucleus.runtime.value;
  set _value(T? next) => _nucleus.runtime.value = next;

  int get _storedRevision => _nucleus.runtime.storedRevision;
  set _storedRevision(int next) => _nucleus.runtime.storedRevision = next;

  Object? get _storedPayload => _nucleus.runtime.storedPayload;
  set _storedPayload(Object? next) => _nucleus.runtime.storedPayload = next;

  String? get _generation => _nucleus.runtime.generation;
  set _generation(String? next) => _nucleus.runtime.generation = next;

  String? get _pendingGeneration => _nucleus.runtime.pendingGeneration;
  set _pendingGeneration(String? next) =>
      _nucleus.runtime.pendingGeneration = next;

  bool get _loaded => _nucleus.runtime.loaded;
  set _loaded(bool next) => _nucleus.runtime.loaded = next;

  bool get _dirty => _nucleus.runtime.dirty;
  set _dirty(bool next) => _nucleus.runtime.dirty = next;

  bool get _closed => _nucleus.runtime.closed;
  set _closed(bool next) => _nucleus.runtime.closed = next;

  bool get _closing => _nucleus.runtime.closing;
  set _closing(bool next) => _nucleus.runtime.closing = next;

  bool get _storeReleased => _nucleus.runtime.storeReleased;
  set _storeReleased(bool next) => _nucleus.runtime.storeReleased = next;

  Object? get _flushError => _nucleus.runtime.flushError;
  set _flushError(Object? next) => _nucleus.runtime.flushError = next;

  // Setter-only: the public [lastError] getter reads the runtime directly.
  set _lastError(Object? next) => _nucleus.runtime.lastError = next;

  int get _commitGeneration => _nucleus.runtime.commitGeneration;
  set _commitGeneration(int next) => _nucleus.runtime.commitGeneration = next;

  int get _writeEpoch => _nucleus.runtime.writeEpoch;
  set _writeEpoch(int next) => _nucleus.runtime.writeEpoch = next;

  MemoryPulse<T>? get _lastEmitted => _nucleus.runtime.lastEmitted;
  set _lastEmitted(MemoryPulse<T>? next) => _nucleus.runtime.lastEmitted = next;

  EgressHandle? get _observer => _nucleus.runtime.observer;
  set _observer(EgressHandle? next) => _nucleus.runtime.observer = next;

  Object? get _attachToken => _nucleus.runtime.attachToken;
  set _attachToken(Object? next) => _nucleus.runtime.attachToken = next;

  bool get _saveOnUpdate => _nucleus.runtime.saveOnUpdate;
  set _saveOnUpdate(bool next) => _nucleus.runtime.saveOnUpdate = next;

  StreamController<Object> get _errors => _nucleus.runtime.errors;

  Future<void> get _turnChain => _nucleus.runtime.turnChain;
  set _turnChain(Future<void> next) => _nucleus.runtime.turnChain = next;

  Future<void> get _writeChain => _nucleus.runtime.writeChain;
  set _writeChain(Future<void> next) => _nucleus.runtime.writeChain = next;

  Future<void> get _ingressChain => _nucleus.runtime.ingressChain;
  set _ingressChain(Future<void> next) => _nucleus.runtime.ingressChain = next;

  /// The committed in-process value, or `null` before the first load and
  /// after [unload]. After [unload], read [loaded] before trusting [value]:
  /// the durable record, not the in-memory value, is the retained copy.
  T? get value => _nucleus.runtime.value;

  /// The revision of the last successful store write; 0 when nothing has
  /// been stored. It advances only when a write succeeds, not when an
  /// ingress pulse is accepted.
  int get revision => _nucleus.runtime.storedRevision;

  /// Whether a load has finished (hit or miss). `false` before the first
  /// load and after [unload].
  bool get loaded => _nucleus.runtime.loaded;

  /// Whether [attach] currently wires an upstream cell.
  bool get attached => _nucleus.runtime.observer != null;

  /// Whether the cell has been closed by [unload] or [close].
  bool get closed => _nucleus.runtime.closed;

  /// Whether a newer in-memory value is still unwritten. This is the only
  /// way a caller can see that [save] persisted an older value and left a
  /// newer one pending.
  bool get dirty => _nucleus.runtime.dirty;

  /// The last failed write or failed ingress encoding, or `null` after a
  /// success.
  Object? get lastError => _nucleus.runtime.lastError;

  /// Broadcast stream of write failures and ingress encoding failures.
  /// Neither rolls back [value].
  Stream<Object> get errors => _nucleus.runtime.errors.stream;

  /// The nucleus of this cell — the test seam for identity tests
  /// (`clone` / `evolve` sharing).
  @visibleForTesting
  MemoryCellNucleus<T> get nucleusForTest => _nucleus;

  /// The mutable runtime of this cell — the test seam for identity tests
  /// (two opens, distinct runtimes).
  @visibleForTesting
  MemoryRuntime<T> get runtimeForTest => _nucleus.runtime;

  void _checkOpen() {
    if (_closed || _closing) {
      throw StateError('MemoryCell "$memoryId" is closed');
    }
  }

  Future<R> _enqueue<R>(FutureOr<R> Function() turn) {
    final completer = Completer<R>();
    _turnChain = _turnChain.then((_) async {
      try {
        completer.complete(await turn());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  void _reportError(Object error) {
    _lastError = error;
    if (!_errors.isClosed) _errors.add(error);
  }

  void _disposeAfterFailedOpen() {
    _closed = true;
    if (!_errors.isClosed) _errors.close();
  }

  // ── ingress ──────────────────────────────────────────────────────────

  T? _defaultProject(Pulse pulse) {
    try {
      return pulse.payload as T?;
    } catch (e) {
      throw MemoryCorrupt(
        'incoming payload ${pulse.payload.runtimeType} cannot be retained '
            'as $T',
      );
    }
  }

  /// The synchronous [MemoryAction.apply] body: called by the dispatcher
  /// after the TestCell gate. Adopts the pulse payload or drops it.
  MemoryPulse<T>? _applyAction(Pulse pulse) {
    if (_closed || _closing) return null;
    return _adopt(pulse, _defaultProject);
  }

  /// Adopts [pulse]'s projected value as the committed value, marks the
  /// cell dirty when the encoded form changed, schedules a write, and
  /// returns the [MemoryPulse] to broadcast. Returns `null` on rejection or
  /// echo. Once [unload] or [close] has been called, ingress latches: the
  /// pulse is dropped before projection or encoding, without an `errors`
  /// report — a rejected pulse is not a failure.
  ///
  /// Echoes are suppressed in two ways: a pulse that is identical to the
  /// last emission, and any memory pulse whose [Pulse.source] is this cell.
  /// The framework hands the receptor a step wrapper whose runtime type is
  /// not [MemoryPulse]; both checks therefore read the delegating
  /// [Pulse.type] / [Pulse.source] surface, which the wrapper forwards to
  /// the wrapped pulse. A chained memory cell's
  /// [MemoryEvent.removed] / [MemoryEvent.unloaded] pulses are not value
  /// updates and are ignored.
  MemoryPulse<T>? _adopt(Pulse pulse, T? Function(Pulse pulse) project) {
    if (_closed || _closing || identical(pulse, _lastEmitted)) return null;
    final type = pulse.type;
    if (type is MemoryEvent) {
      if (identical(pulse.source, this)) return null;
      if (type == MemoryEvent.removed || type == MemoryEvent.unloaded) {
        return null;
      }
    }
    final T? next;
    try {
      next = project(pulse);
    } on MemoryCorrupt catch (e) {
      _reportError(e);
      return null;
    } catch (e) {
      _reportError(
          MemoryCorrupt('incoming pulse cannot be retained as $T: $e'));
      return null;
    }
    // Encode before committing: a non-serializable value must be rejected
    // without touching `_value` or the generation, and the failure belongs
    // on `errors`, not in the framework's delivery path.
    final Object? encoded;
    try {
      encoded = _encodeValue(next);
    } on MemoryNotSerializable catch (e) {
      _reportError(e);
      return null;
    } catch (e) {
      _reportError(
          MemoryCorrupt('incoming value cannot be encoded as $T: $e'));
      return null;
    }
    _commitGeneration++;
    _value = next;
    // Dirty is decided by the codec, not by T.==: two domain objects can
    // be equal as values and still differ once encoded, or the reverse.
    _dirty = _payloadKey(encoded) != _payloadKey(_storedPayload);
    final emitted = memoryApplied<T>(
      source: this,
      value: next,
      revision: _storedRevision,
    );
    _lastEmitted = emitted;
    _scheduleWrite();
    return emitted;
  }

  /// Calls [save] after an upstream pulse was accepted.
  ///
  /// No-op unless the current [attach] wiring asked for it. Store failures
  /// are already reported inside the write. A [TestCell] rejection of the
  /// save tear-off never enters the action body, so that [StateError] is
  /// reported here. The future is not awaited: delivery stays synchronous,
  /// the same way [MemoryWriteMode.immediate] schedules its write.
  void _saveAfterAcceptedUpdate() {
    if (!_saveOnUpdate || _closed || _closing) return;
    unawaited(save().then<void>(
      (_) {},
      onError: (Object error, StackTrace _) {
        if (error is StateError) _reportError(error);
      },
    ));
  }

  Object? _encodeValue(T? current) =>
      current == null ? null : codec.encode(current as T);

  /// The generation the next write carries: the one loaded from the store,
  /// or the create generation already minted for an in-flight attempt, or
  /// a freshly minted one.
  String _generationForWrite() {
    final known = _generation;
    if (known != null) return known;
    return _pendingGeneration ??= MemoryEnvelope.mintGeneration();
  }

  static String _payloadKey(Object? payload) =>
      const JsonPayloadKey().keyOf(payload);

  // ── write scheduling ─────────────────────────────────────────────────

  void _scheduleWrite() {
    if (_closed || _closing || !policy.enabled) return;
    switch (policy.mode) {
      case MemoryWriteMode.immediate:
        unawaited(_runWrite(detached: true));
      case MemoryWriteMode.debounced:
        scheduler.schedule(policy.debounce, () {
          unawaited(_runWrite(detached: true));
        });
      case MemoryWriteMode.explicit:
        break;
    }
  }

  /// Runs one write turn on the serial write chain. With [detached], errors
  /// are reported on [errors]; otherwise they propagate to the caller of
  /// `save` / the flush.
  ///
  /// The dirty check is repeated when the turn actually runs: a queued
  /// write behind a newer one must not write the same payload again and
  /// inflate the revision. The write epoch is captured at queue time and
  /// re-checked at execution time, so a write queued before
  /// `remove`/`unload`/`close` is fenced out after them. Once the cell is
  /// closing, only the flush's own call (with [flush]) may start a write.
  Future<MemoryEnvelope?> _runWrite({
    required bool detached,
    bool flush = false,
  }) {
    if (_closed || !policy.enabled || !_dirty) {
      return Future.value(null);
    }
    if (_closing && !flush) {
      return Future.value(null);
    }
    final epoch = _writeEpoch;
    final result = _writeChain.then((_) {
      if (_closed || epoch != _writeEpoch || !policy.enabled || !_dirty) {
        return null;
      }
      if (_closing && !flush) return null;
      return _performWrite(epoch);
    });
    // The chain must survive failures or every later write would be
    // skipped. Failures are already reported inside `_performWrite`.
    _writeChain = result.then<void>((_) {}, onError: (_) {});
    if (detached) {
      return Future.value(null);
    }
    return result;
  }

  Future<MemoryEnvelope?> _performWrite(int epoch) async {
    final generation = _commitGeneration;
    final current = _value;
    final expected = _storedRevision;
    // Minted before the await; the envelope and the conflict-recovery
    // comparison envelope must carry the same string, and a lost-response
    // retry must resend it or it will not match the row that landed.
    final writeGeneration = _generationForWrite();
    try {
      final encoded = _encodeValue(current);
      final draft = MemoryDraft(
        id: memoryId,
        generation: writeGeneration,
        codec: codec.name,
        codecVersion: codec.version,
        payload: encoded,
      );
      final committed = await store.write(
        draft,
        expected: expected == 0
            ? null
            : (revision: expected, generation: writeGeneration),
      );
      if (_closed || epoch != _writeEpoch) {
        // A remove/unload/close won while the write was in flight. The
        // record the write created was already deleted (or is about to
        // be) — adopt nothing, emit nothing.
        return null;
      }
      // The store assigned the committed revision; adopt it whatever
      // else happened in memory meanwhile.
      _storedRevision = committed.revision;
      _storedPayload = committed.payload;
      _generation = committed.generation;
      _pendingGeneration = null;
      if (generation == _commitGeneration) {
        _dirty = false;
        _lastError = null;
        final emitted = memoryStored<T>(
          source: this,
          value: current,
          revision: committed.revision,
        );
        _lastEmitted = emitted;
        _emit(emitted);
        return committed;
      }
      // A newer value was committed while the write was in flight: keep the
      // cell dirty and write the newer value next (unless the cell is
      // closing — the flush owns the last write). The stale envelope is
      // not installed as the current payload, and `stored` is emitted only
      // for the value that matches the commit generation above; the
      // caller still gets the envelope the store accepted.
      _dirty = _payloadKey(_encodeValue(_value)) !=
          _payloadKey(committed.payload);
      if (!_closing) _scheduleWrite();
      return committed;
    } on MemoryConflict catch (e) {
      // Lost-race recovery: if the store holds exactly this attempt's
      // envelope (same generation included), the write actually landed —
      // adopt its revision and go clean. Otherwise the conflict is real:
      // report it, drop the pending create generation, and keep the cell
      // dirty for the caller's retry. Nothing reschedules, so a real
      // conflict cannot hot-loop.
      if (epoch != _writeEpoch || _closed) {
        // A remove/unload/close won while the write was in flight: adopt
        // nothing.
        return null;
      }
      final MemoryEnvelope? stored;
      if (e.stored != null) {
        stored = e.stored;
      } else {
        try {
          stored = await store.read(memoryId);
        } on MemoryStoreException {
          _reportError(e);
          rethrow;
        }
      }
      if (stored != null &&
          stored.sameContent(MemoryEnvelope(
            id: memoryId,
            revision: stored.revision,
            generation: writeGeneration,
            updatedAt: stored.updatedAt,
            codec: codec.name,
            codecVersion: codec.version,
            payload: _encodeValue(current),
          ))) {
        _storedRevision = stored.revision;
        _storedPayload = stored.payload;
        _generation = stored.generation;
        _pendingGeneration = null;
        _dirty =
            _payloadKey(_encodeValue(_value)) != _payloadKey(stored.payload);
        _lastError = null;
        if (!_dirty && !_closing) {
          // The landed row is the current value: publish the recovered
          // write. No scheduling from this path.
          final emitted = memoryStored<T>(
            source: this,
            value: _value,
            revision: stored.revision,
          );
          _lastEmitted = emitted;
          _emit(emitted);
        }
        return null;
      }
      _pendingGeneration = null;
      _reportError(e);
      rethrow;
    } on MemoryStoreException catch (e) {
      _reportError(e);
      rethrow;
    } on MemoryNotSerializable catch (e) {
      _reportError(e);
      rethrow;
    }
  }

  /// Broadcasts [pulse] from the write engine and the attach observer —
  /// the emissions that do not travel through the dispatcher continuation.
  ///
  /// When the emitting host is a deputy, the principal's registry must hear
  /// the pulse too (a context-only deputy's `save` still writes the shared
  /// record, and principal observers must see the stored event). Two
  /// registries, one callback each — never a second delivery on the same
  /// registry.
  void _emit(MemoryPulse<T> pulse) {
    if (_closed) return;
    synapses.call(pulse);
    final root = _rootCell;
    if (!identical(this, root)) root.synapses.call(pulse);
  }

  // ── durability operations ────────────────────────────────────────────

  /// Reads the store. If an envelope exists, decodes it, adopts its
  /// revision, and emits one [MemoryPulse] of [MemoryEvent.loaded]. If
  /// absent, keeps [initial], emits nothing, and does not write.
  ///
  /// A corrupt envelope — bad bytes, an unknown schema, a non-`value`
  /// kind, or a codec mismatch — throws [MemoryCorrupt] and leaves the
  /// previous value untouched. [load] runs through [Cell.apply]: the
  /// [TestCell] gate vets the load tear-off before the instruction reads
  /// the store, and a rejected tear-off surfaces as a [StateError].
  ///
  /// If a pulse is accepted while the read is in flight, the loaded value
  /// is dropped but the envelope's revision and payload are still adopted:
  /// the store holds them, and every later write must count from there.
  ///
  /// ### When to use
  /// Use [load] to re-hydrate a cell that was [unload]ed (after a
  /// [close], the cell is terminal and cannot be reloaded). Use it after
  /// opening with `loadOnOpen: false` when the caller wants to inspect the
  /// open path before loading. Use it in a Causal Replay host when the
  /// first pass must not read the store.
  ///
  /// Do **not** use [load] to detect whether a record exists — a missing
  /// record is a successful load with no emission, not an error. Read
  /// [loaded] after the future completes for a hit-or-miss signal.
  ///
  /// ### How it works
  /// 1. **Gate** — `Cell.apply` runs the [TestCell] gate against the load
  ///    tear-off. A rejected tear-off surfaces as a [StateError] on the
  ///    returned future.
  /// 2. **Dispatch** — the receptor chain routes the load command to the
  ///    load action body.
  /// 3. **Enqueue** — the action body enqueues on the turn chain, so a
  ///    concurrent save, unload, or close is ordered relative to the
  ///    load.
  /// 4. **Read** — the store is read. A miss (`null`) sets [loaded] and
  ///    returns without emitting. A hit decodes and adopts the envelope.
  /// 5. **Emit** — on a hit with no intervening commit, [MemoryEvent.loaded] is emitted with the decoded value and the envelope's
  ///    revision.
  /// 6. **Reply** — the returned future completes with the loaded value
  ///    (or the current [value] on a miss).
  ///
  /// ### Returns:
  /// A future that completes with the loaded value on a hit, with the
  /// current [value] on a miss, or with the failure on an error.
  ///
  /// ### Non-obvious
  /// - **A pulse accepted during the read wins the value.** The store's
  ///   revision and payload are still adopted, but the loaded value is
  ///   dropped — a concurrent ingress pulse already updated the cell, and
  ///   the in-memory value must not be replaced by an older read.
  /// - **The read does not adopt a generation for a fresh record.** The
  ///   generation is only populated by a hit; a miss leaves [revision] at
  ///   0 and [loaded] at `true` without a create attempt.
  /// - **Codec mismatch is a [MemoryCorrupt].** A record written by one
  ///   codec and read through another is an error, not a silent
  ///   reinterpretation. The cell's codec name is recorded on the
  ///   envelope; a mismatch is caught before the payload is decoded.
  /// - **`load` never calls `Cell.apply` for the *value*.** The loaded
  ///   value is adopted directly; the framework gate only vets the load
  ///   *operation*. That is deliberate — the store is already the retained
  ///   record; a second gate over the value would reject records a
  ///   previous run accepted.
  Future<T?> load() {
    final reply = Completer<T?>();
    final ApplyCommand command = (
    function: _load,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'load');
  }

  /// The [MemoryAction.load] body: the old `load()` turn, moved. Resumes
  /// the receptor continuation with the loaded pulse — exactly one
  /// broadcast — and completes the command's reply with the return value.
  void _loadAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<T?>;
    _enqueue(() async {
      _checkOpen();
      final generation = _commitGeneration;
      final MemoryEnvelope? envelope;
      try {
        envelope = await store.read(memoryId);
      } on MemoryStoreException catch (e) {
        _reportError(e);
        rethrow;
      }
      if (_closed) return null;
      if (envelope == null) {
        _loaded = true;
        return null;
      }
      if (envelope.id != memoryId) {
        throw MemoryCorrupt(
            'envelope id "${envelope.id}" does not match cell '
                '"$memoryId"');
      }
      if (envelope.codec != codec.name) {
        throw MemoryCorrupt(
            'envelope for "$memoryId" was written by codec '
                '"${envelope.codec}" but this cell uses "${codec.name}"');
      }
      final T restored;
      try {
        restored = codec.decode(envelope.payload,
            fromVersion: envelope.codecVersion);
      } on MemoryCorrupt catch (e) {
        _reportError(e);
        rethrow;
      }
      _storedRevision = envelope.revision;
      _storedPayload = envelope.payload;
      _generation = envelope.generation;
      _pendingGeneration = null;
      _loaded = true;
      if (generation != _commitGeneration) {
        // A pulse was accepted while the read was in flight: keep the
        // in-memory value but adopt the store's revision baseline, then
        // recompute whether the newer value still needs writing.
        _dirty =
            _payloadKey(_encodeValue(_value)) != _payloadKey(envelope.payload);
        return null;
      }
      _value = restored;
      _dirty = false;
      _lastError = null;
      final emitted = memoryLoaded<T>(
        source: this,
        value: restored,
        revision: envelope.revision,
      );
      _lastEmitted = emitted;
      return emitted;
    }).then<void>(
          (emitted) {
        if (emitted != null) {
          reply.complete(emitted.payload);
          future?.call(result: emitted, token: token);
        } else {
          reply.complete(_value);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// Encodes the current value and writes one envelope at
  /// `revision + 1`. Returns `null` without writing when the value is
  /// unchanged since the last successful write, and when
  /// [MemoryWritePolicy.enabled] is `false`.
  ///
  /// One write, no loop: the write captures the value that is current when
  /// it starts. If a newer pulse arrived during the `await`, [save] returns
  /// the envelope of the value it captured and leaves [dirty] true — a
  /// later [save] (or the next policy write) persists the newer value. No
  /// `StateError` for non-convergence exists.
  ///
  /// A successful write emits [MemoryEvent.stored]. The value was already
  /// broadcast by ingress or [load] before this runs. A failed write
  /// surfaces the error, reports it on [errors], and leaves the value
  /// dirty.
  ///
  /// ### When to use
  /// Use [save] to force a write of the current value. The canonical uses
  /// are:
  /// - flushing on an explicit user action (a "Save" button) under
  ///   [MemoryWriteMode.explicit];
  /// - forcing a write in a test that asserts an envelope's revision
  ///   without waiting for the debounce timer;
  /// - forcing a write immediately before a destructive operation.
  ///
  /// Do **not** use [save] as the primary write path. Under
  /// [MemoryWriteMode.immediate] or [MemoryWriteMode.debounced] the policy
  /// already writes; a bare [save] adds a redundant call. Reach for [save]
  /// only when the caller needs to control the write moment.
  ///
  /// ### How it works
  /// 1. **Gate** — the framework's integrity check runs against the save
  ///    tear-off.
  /// 2. **Dispatch** — the receptor chain routes the save command to the
  ///    save action body.
  /// 3. **Cancel pending debounce** — a scheduled debounce is cancelled,
  ///    so the save call decides the write moment, not the timer.
  /// 4. **Wait for in-flight write** — the write chain is awaited, so a
  ///    save never races a queued write.
  /// 5. **Dirty check** — a clean cell returns `null` without touching the
  ///    store.
  /// 6. **Write** — one `store.write` attempt. A successful write emits
  ///    [MemoryEvent.stored]; a conflict throws [MemoryConflict] on the
  ///    reply channel.
  ///
  /// ### Returns:
  /// A future that completes with the envelope the store accepted, or
  /// `null` when the cell was clean or the policy was disabled, or with
  /// the failure on an error.
  ///
  /// ### Non-obvious
  /// - **One attempt, no loop.** If a newer value arrived during the
  ///   `await`, [save] returns the envelope of the value it captured and
  ///   leaves [dirty] true. A later [save] (or the next policy write)
  ///   persists the newer value. A caller that needs a loop must build
  ///   one.
  /// - **`save` does not write when the policy is disabled.** A cell
  ///   opened with [MemoryWritePolicy.replay] returns `null` from [save]
  ///   — the policy short-circuits before any store call.
  /// - **A successful write emits [MemoryEvent.stored] but does not
  ///   re-emit the value.** The value was already broadcast by ingress or
  ///   [load]; [save] only reports the persistence event.
  /// - **A failed write leaves the cell dirty.** The next scheduled write
  ///   (or a retried [save]) can complete; nothing is silently discarded.
  Future<MemoryEnvelope?> save() {
    final reply = Completer<MemoryEnvelope?>();
    final ApplyCommand command = (
    function: _save,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'save');
  }

  /// The [MemoryAction.save] body: the old `save()` turn, moved. One
  /// compare-and-swap attempt; a conflict throws [MemoryConflict] from the
  /// reply channel, and a partial `.tmp` throws [MemoryCorrupt].
  void _saveAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<MemoryEnvelope?>;
    _enqueue(() async {
      _checkOpen();
      if (!policy.enabled) return null;
      // Cancels a pending debounce: save() decides the write moment.
      scheduler.cancel();
      await _writeChain;
      if (!_dirty) return null;
      return _runWrite(detached: false);
    }).then<void>(
          (envelope) => reply.complete(envelope),
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// `save()` if dirty, then detaches from the upstream cell [attach]
  /// created, drops the in-memory value, and stops emitting. The durable
  /// record remains — [unload] is not [remove].
  ///
  /// Ingress latches the moment this method returns its future: a pulse
  /// that arrives after the call is not a value. The flush waits for the
  /// in-flight write, issues one more write if still dirty, then closes
  /// the cell. A failed flush still closes and detaches; the error is
  /// rethrown and remains on [lastError]. [unload] does not close the
  /// store — [close] does, once, when [ownsStore] is set.
  ///
  /// ### When to use
  /// Use [unload] to release the cell's runtime resources (the upstream
  /// observer, the in-memory value, the error stream) without deleting
  /// the durable record. The canonical use is a screen that persists a
  /// setting while the user navigates: on leaving, [unload] flushes and
  /// releases; on returning, [load] re-hydrates.
  ///
  /// Do **not** use [unload] when the caller wants to delete the record —
  /// that is [remove]. Do not use it when the caller wants to close the
  /// store — that is [close] (with [ownsStore]) or an explicit
  /// `store.close()`.
  ///
  /// ### How it works
  /// 1. **Latch ingress** — the cell stops accepting new pulses the
  ///    moment [unload] returns its future. No pulse that arrives after
  ///    the call is a value.
  /// 2. **Cancel pending debounce** — a scheduled debounce is cancelled;
  ///    the flush owns the last write.
  /// 3. **Flush** — the in-flight write is awaited; if still dirty, one
  ///    more write is attempted.
  /// 4. **Emit** — on a clean flush, [MemoryEvent.unloaded] is emitted
  ///    with the last value.
  /// 5. **Drop runtime state** — the observer is detached, [value] is
  ///    cleared, [loaded] flips to `false`, [dirty] to `false`, and the
  ///    error stream is closed.
  /// 6. **Close the cell** — [closed] flips to `true`.
  ///
  /// ### Returns:
  /// A future that completes when the flush settles and the cell is
  /// closed. It completes with an error when the flush left the cell
  /// dirty or the store write failed; the cell is still closed in that
  /// case.
  ///
  /// ### Non-obvious
  /// - **`unload` does not close the store.** The record remains. Read
  ///   [value] after an [unload] and it is `null`; read [revision] and it
  ///   is 0. [load] can hydrate the cell again.
  /// - **A failed flush still closes the cell.** The error is rethrown
  ///   and remains on [lastError]; [closed] is still `true`. The caller
  ///   cannot retry via another [unload] — a closed cell rejects every
  ///   operation.
  /// - **`unload` after [close] throws [StateError].** The cell is
  ///   already terminal; there is nothing to unload.
  /// - **`unload` is idempotent only up to the latch.** The first call
  ///   latches and proceeds; a second call before the first completes
  ///   throws [StateError]. Two calls after the first completes both
  ///   throw [StateError].
  Future<void> unload() {
    final reply = Completer<void>();
    final ApplyCommand command = (
    function: _unload,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'unload');
  }

  /// The [MemoryAction.unload] body. Latches synchronously (the dispatcher
  /// runs inside `apply`, so the latch still lands before `unload()`'s
  /// future reaches the caller), then runs the old `unload()` turn and
  /// resumes the continuation with the unloaded pulse.
  void _unloadAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<void>;
    if (_closed || _closing) {
      _enqueue(() async {
        throw StateError('MemoryCell "$memoryId" is closed');
      }).then<void>(
            (_) {},
        onError: (Object error, StackTrace stackTrace) {
          reply.completeError(error, stackTrace);
        },
      );
      return;
    }
    _closing = true;
    scheduler.cancel();
    _enqueue(() async {
      final emitted = await _finish(emitUnloaded: true);
      final error = _flushError;
      if (error != null) {
        _flushError = null;
        // ignore: only_throw_errors
        throw error;
      }
      return emitted;
    }).then<void>(
          (emitted) {
        reply.complete(null);
        if (emitted != null) future?.call(result: emitted, token: token);
      },
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// Deletes the durable record and clears memory. Does not close the cell;
  /// [load] may hydrate it again. Detaches the upstream unless [detach] is
  /// `false`.
  ///
  /// In-flight and queued writes are drained before the delete, and the
  /// write epoch is fenced, so a write queued during the drain — or one
  /// still inside `store.write` when remove wins — cannot resurrect the
  /// record or publish a revision for a record that no longer exists.
  /// `remove` is not a flush and never latches ingress.
  ///
  /// ### When to use
  /// Use [remove] when the caller wants the durable record gone — a
  /// "forget" action, a logout that clears the user's saved preferences,
  /// a migration that supersedes the record. The cell stays open; a later
  /// [load] can hydrate it from a new record.
  ///
  /// Do **not** use [remove] when the caller only wants to free memory —
  /// that is [unload]. Do not use it when the caller wants to close the
  /// store — that is [close].
  ///
  /// ### How it works
  /// 1. **Gate** — the framework's integrity check runs against the
  ///    remove tear-off. A rejected tear-off surfaces as a [StateError].
  /// 2. **Drain writes** — the in-flight write is awaited, so no write is
  ///    in progress when the delete runs.
  /// 3. **Fence** — the write epoch is advanced, so a write that was
  ///    queued before the drain but has not run yet is discarded.
  /// 4. **Delete** — `store.remove(memoryId)` runs. A missing record
  ///    succeeds (matching the store contract).
  /// 5. **Detach** — the upstream observer is detached (unless
  ///    `detach: false` was passed).
  /// 6. **Clear runtime state** — [value] is cleared, [revision] resets to
  ///    0, [dirty] to `false`, [loaded] to `false`. The error stream
  ///    stays open; the cell is still open.
  /// 7. **Emit** — [MemoryEvent.removed] is emitted with the last value
  ///    and revision 0.
  ///
  /// ### Parameters:
  /// * [detach]: Whether to detach the upstream observer. Defaults to
  ///   `true`. Pass `false` when the caller wants to keep the observer
  ///   installed across a remove (rare; the next upstream pulse will
  ///   re-adopt and, under a write policy, start a new record).
  ///
  /// ### Returns:
  /// A future that completes when the delete and every cleanup step
  /// settle, or with the failure on an error.
  ///
  /// ### Non-obvious
  /// - **`remove` does not close the cell.** [closed] stays `false`;
  ///   [load] can hydrate the cell again (a fresh record with a new
  ///   generation). If the caller wants the cell gone, [close] it.
  /// - **`remove` is not a flush.** A dirty cell loses its unwritten
  ///   value when [remove] runs; nothing is written first. If the caller
  ///   wants the value written and then deleted, call [save] first (a
  ///   pointless round-trip, but the honest one).
  /// - **A queued write that runs during the drain can still be in
  ///   flight.** The fence discards it after it lands, but a caller
  ///   watching [errors] may briefly see the write's conflict before the
  ///   discard. This is the fence's job: no resurrection, but not
  ///   invisibility.
  /// - **`detach: false` is rare.** Most callers want the observer
  ///   detached when the record goes away. Passing `false` is useful only
  ///   when the caller is about to re-open the same memory id and wants
  ///   the observer preserved across the gap.
  Future<void> remove({bool detach = true}) {
    final reply = Completer<void>();
    final ApplyCommand command = (
    function: _remove,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply, #detach: detach},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'remove');
  }

  /// The [MemoryAction.remove] body: the old `remove()` turn, moved.
  /// Resumes the continuation with the removed pulse.
  void _removeAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<void>;
    final detach = command.detach;
    _enqueue(() async {
      _checkOpen();
      scheduler.cancel();
      await _writeChain;
      _writeEpoch++;
      _commitGeneration++;
      final lastValue = _value;
      await store.remove(memoryId);
      if (detach) _detachUpstream();
      _value = null;
      _loaded = false;
      _dirty = false;
      _storedRevision = 0;
      _storedPayload = null;
      _generation = null;
      _pendingGeneration = null;
      _lastError = null;
      final emitted = memoryRemoved<T>(source: this, value: lastValue);
      _lastEmitted = emitted;
      return emitted;
    }).then<void>(
          (emitted) {
        reply.complete(null);
        future?.call(result: emitted, token: token);
      },
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// Flushes if loaded, detaches, closes the errors stream, and closes the
  /// store only when [ownsStore] is `true`. Idempotent, including two calls
  /// made before the first turn runs.
  ///
  /// Ingress latches the moment this method returns its future. A failed
  /// flush still closes the cell; the error is rethrown and the owned
  /// store is still asked to close. [close] after [unload] does not flush
  /// again — it releases the owned store the failed flush did not.
  ///
  /// ### When to use
  /// Use [close] when the caller is done with the cell for the lifetime
  /// of the process: a shutdown handler, a test teardown, a route
  /// disposal that will not re-open the same cell. The cell becomes
  /// terminal; every subsequent operation throws [StateError].
  ///
  /// Do **not** use [close] to pause or unload — that is [unload]. Do not
  /// use [close] to delete the record — that is [remove]. Do not use
  /// [close] to close a store shared with another cell — call the store's
  /// own `close()` from the composition root instead.
  ///
  /// ### How it works
  /// 1. **Latch ingress** — the cell stops accepting new pulses.
  /// 2. **Flush** — if the cell was loaded, a final flush runs: the
  ///    in-flight write is awaited; if still dirty, one more write is
  ///    attempted.
  /// 3. **Emit** — on a clean flush, [MemoryEvent.unloaded] is emitted
  ///    with the last value.
  /// 4. **Drop runtime state** — the observer is detached, [value] is
  ///    cleared, every flag resets.
  /// 5. **Close the errors stream** — [errors] completes; no further
  ///    errors can be reported.
  /// 6. **Close the store (conditional)** — when [ownsStore] is `true`,
  ///    the store is closed exactly once. A store-close error does not
  ///    replace the flush error the caller already owns.
  ///
  /// ### Returns:
  /// A future that completes when the cell is fully closed and the owned
  /// store (if any) is closed, or with the failure on an error. The cell
  /// is closed even on failure.
  ///
  /// ### Non-obvious
  /// - **`close` is idempotent up to the completion.** Two calls made
  ///   before the first one finishes both return futures that complete
  ///   successfully; a call made after the first one completes throws
  ///   [StateError].
  /// - **`close` after [unload] does not re-flush.** The cell is already
  ///   unloaded; [close] only releases the owned store (which [unload]
  ///   deliberately did not do). A caller that unloaded and then closed
  ///   pays no second flush.
  /// - **`ownsStore` is the gate.** A cell opened with `ownsStore: false`
  ///   (the default) leaves the store open. The composition root owns the
  ///   store's lifetime in that case.
  /// - **The store closes even when the flush threw.** The store-close
  ///   error is held on [lastError]; the caller's original flush error is
  ///   preserved on the returned future.
  Future<void> close() {
    final reply = Completer<void>();
    final ApplyCommand command = (
    function: _close,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'close');
  }

  /// The [MemoryAction.close] body. The flush-start latch runs
  /// synchronously inside the dispatcher (still before `close()` returns
  /// its future); the turn flushes once, releases the owned store, and
  /// resumes the continuation with the unloaded pulse.
  void _closeAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<void>;
    final startFlush = !_closed && !_closing;
    if (startFlush) {
      _closing = true;
      scheduler.cancel();
    }
    _enqueue(() async {
      MemoryPulse<T>? emitted;
      if (startFlush) {
        emitted = await _finish(emitUnloaded: _loaded || _observer != null);
      }
      await _releaseOwnedStore();
      final error = _flushError;
      if (error != null) {
        _flushError = null;
        // ignore: only_throw_errors
        throw error;
      }
      return emitted;
    }).then<void>(
          (emitted) {
        reply.complete(null);
        if (emitted != null) future?.call(result: emitted, token: token);
      },
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// The shared flush body of [unload] and [close], run inside the turn.
  ///
  /// Ingress is already latched, so the value cannot move while the flush
  /// writes: wait for the in-flight write, issue one more write if the
  /// policy allows and the cell is dirty, then fence the epoch, detach,
  /// drop everything including both generation fields, and close. The
  /// unloaded pulse — when requested — is returned, not emitted: the
  /// action's continuation owns the single broadcast. There is no second
  /// attempt and no path that reports success while the latched value is
  /// unwritten.
  Future<MemoryPulse<T>?> _finish({required bool emitUnloaded}) async {
    final lastValue = _value;
    Object? flushError;
    try {
      await _writeChain;
      if (policy.enabled && _dirty) {
        await _runWrite(detached: false, flush: true);
      }
    } catch (e) {
      // A store error is the caller's error; do not clear lastError
      // afterwards.
      flushError = e;
    }
    if (flushError == null && policy.enabled && _dirty) {
      flushError = StateError('flush left "$memoryId" dirty');
    }
    _flushError = flushError;
    _writeEpoch++;
    MemoryPulse<T>? emitted;
    if (emitUnloaded) {
      emitted = memoryUnloaded<T>(
        source: this,
        value: lastValue,
        revision: _storedRevision,
      );
      _lastEmitted = emitted;
    }
    _detachUpstream();
    _value = null;
    _loaded = false;
    _dirty = false;
    _storedPayload = null;
    _generation = null;
    _pendingGeneration = null;
    _closed = true;
    if (!_errors.isClosed) _errors.close();
    return emitted;
  }

  /// Closes an owned store exactly once, even when the cell was already
  /// unloaded and even when the flush threw. A store-close error never
  /// replaces the flush error the caller already owns.
  Future<void> _releaseOwnedStore() async {
    if (!ownsStore || _storeReleased) return;
    _storeReleased = true;
    try {
      await store.close();
    } catch (error) {
      _flushError ??= error;
    }
  }

  // ── attach / detach ──────────────────────────────────────────────────

  /// Wires [upstream] into this cell through the framework's public
  /// observer binding — the seam Phase 0 verified for sources whose
  /// synapses are not publicly reachable (a `Cell.state`).
  ///
  /// Every accepted upstream pulse is projected with [project] (default:
  /// `pulse.payload as T`) and retained. Attaching twice throws
  /// [StateError]; call [detach] first.
  ///
  /// Synchronous validators adopt inline (delivery stays synchronous);
  /// asynchronous validators are serialised on a FIFO chain so pulses are
  /// adopted in arrival order, never completion order, and a rejecting
  /// validator reports on [errors].
  ///
  /// ### When to use
  /// Use [attach] to make this memory cell follow an upstream domain
  /// cell. Every accepted upstream pulse is projected and persisted per
  /// the write policy. The canonical use is `remember`, which calls
  /// [attach] after [MemoryCell.open].
  ///
  /// Do **not** use [attach] when the caller wants to bind the memory
  /// cell as a *source* — that is `Cell.state`'s `bind` parameter on the
  /// downstream cell, not [attach]. Do not use [attach] when the memory
  /// cell is already attached — [detach] first.
  ///
  /// ### How it works
  /// 1. **Gate** — the framework's integrity check runs against the
  ///    attach tear-off.
  /// 2. **Dispatch** — the receptor chain routes the attach command to
  ///    the attach action body.
  /// 3. **Enqueue** — the action body enqueues on the turn chain.
  /// 4. **Already-attached check** — an already-attached cell throws
  ///    [StateError] from the reply channel.
  /// 5. **Install observer** — a `Cell.observe` effect is installed on
  ///    [upstream]. The effect runs the cell's [TestCell] against each
  ///    pulse; a synchronous validator adopts inline, an asynchronous
  ///    one is serialised on the ingress chain. A pulse that passes the
  ///    gate and whose payload projects and encodes is retained. When
  ///    [saveOnUpdate] is true, that acceptance also calls [save].
  /// 6. **Return** — the returned future completes when the observer is
  ///    installed.
  ///
  /// ### Parameters:
  /// * [upstream]: The cell to observe. Required. Its accepted pulses
  ///   become this memory cell's ingress. This is the upstream the cell
  ///   is bound to for durability — not the nucleus `bind`, which is a
  ///   separate secondary upstream.
  /// * [project]: How to pull a value of type [T] out of an upstream
  ///   pulse. Defaults to `pulse.payload as T?`. A failed projection is
  ///   reported on [errors] and does not write.
  /// * [saveOnUpdate]: When true, a pulse that passes this cell's
  ///   [TestCell] and whose payload is valid calls [save]. Defaults to
  ///   `false`, so an attached cell still writes only according to
  ///   [policy]. [remember] passes true unless `skipSaveOnUpdate` is set.
  ///
  /// ### Returns:
  /// A future that completes when the observer is installed, or with the
  /// failure on an error.
  ///
  /// ### Non-obvious
  /// - **Asynchronous validators are serialised.** A [TestCell] that
  ///   returns a `Future<bool>` (rare) does not race other pulses; the
  ///   ingress chain ensures adoption in arrival order, not completion
  ///   order. A rejecting async validator reports on [errors] without
  ///   adopting.
  /// - **The observer is not attached during the open path.** [attach]
  ///   is a separate call; the memory cell is not implicitly attached to
  ///   anything. `remember` calls [attach] explicitly.
  /// - **`project` is not called on the open path.** The loaded value
  ///   from [load] bypasses `project`; `project` is only for pulses
  ///   delivered through the observer. A caller whose projection is
  ///   required for every pulse must arrange for a second `project`
  ///   application where the value is consumed (typically by making the
  ///   downstream cell re-project through `Cell.derive`).
  /// - **A detached observer's in-flight async validation is dropped.**
  ///   The attach token is compared before the validation result is
  ///   adopted; a detach during a slow async validation discards the
  ///   result.
  /// - **[saveOnUpdate] does not replace the policy.** [save] cancels a
  ///   pending debounce and writes the accepted value now. With the flag
  ///   off, only [policy] writes. A disabled policy (`replay`) makes
  ///   [save] return without a store call.
  Future<void> attach(
    Cell upstream, {
    T? Function(Pulse pulse)? project,
    bool saveOnUpdate = false,
  }) {
    final reply = Completer<void>();
    final ApplyCommand command = (
    function: _attach,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{
      #reply: reply,
      #source: upstream,
      #project: project,
      #saveOnUpdate: saveOnUpdate,
    },
    ),
    compensation: null,
    );
    return _submit(command, reply, 'attach');
  }

  /// The [MemoryAction.attach] body: the old `attach()` turn, moved. The
  /// observer's applied pulses are emitted directly — they enter through
  /// `Cell.observe`, not through the dispatcher, so the continuation has
  /// no part in their delivery.
  void _attachAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<void>;
    final upstream = command.source!;
    _enqueue(() async {
      _checkOpen();
      if (_observer != null) {
        throw StateError(
            'MemoryCell "$memoryId" is already attached; detach first');
      }
      final proj = command.project ?? _defaultProject;
      final attachToken = Object();
      _attachToken = attachToken;
      _saveOnUpdate = command.saveOnUpdate;
      final observer = Cell.observe<Pulse>(
        source: upstream,
        effect: (pulse) {
          final validation = validate(pulse, host: this);
          if (validation is Future<bool>) {
            _ingressChain = _ingressChain.then((_) async {
              // The observer may have been detached while the validation
              // was in flight: the pulse must not be adopted then.
              if (!identical(_attachToken, attachToken) || _closed) return;
              final bool passed;
              try {
                passed = await validation;
              } catch (e) {
                _reportError(e);
                return;
              }
              if (passed) {
                final emitted = _adopt(pulse, proj);
                if (emitted != null) {
                  _emit(emitted);
                  _saveAfterAcceptedUpdate();
                }
              }
            });
            return;
          }
          if (validation == true) {
            final emitted = _adopt(pulse, proj);
            if (emitted != null) {
              _emit(emitted);
              _saveAfterAcceptedUpdate();
            }
          }
        },
      );
      _observer = observer;
    }).then<void>(
          (_) => reply.complete(null),
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  /// Stops the upstream wiring created by [attach]. Idempotent.
  ///
  /// ### When to use
  /// Use [detach] when the caller wants to stop the memory cell from
  /// following an upstream cell without unloading the memory cell itself
  /// — for example a temporary pause where the memory cell keeps its
  /// current value but stops accepting new ones.
  ///
  /// Do **not** use [detach] when the caller wants to dispose the memory
  /// cell — that is [unload] or [close]. Do not use it to detach a cell
  /// that was never attached — a no-op is fine, but a caller that
  /// expected a change should check [attached] first.
  ///
  /// ### How it works
  /// 1. **Gate** — the framework's integrity check runs against the
  ///    detach tear-off.
  /// 2. **Enqueue** — the action body enqueues on the turn chain.
  /// 3. **Close check** — a closed cell throws [StateError].
  /// 4. **Detach** — the observer is stopped and cleared; an in-flight
  ///    async validation is invalidated.
  ///
  /// ### Returns:
  /// A future that completes when the observer is stopped.
  ///
  /// ### Non-obvious
  /// - **Idempotent.** Detaching a cell that is not attached is a no-op;
  ///   the future still completes successfully.
  /// - **A detached cell keeps its value.** The current [value] remains;
  ///   only future pulses from the (former) upstream are dropped.
  /// - **In-flight async validations are discarded.** The attach token is
  ///   cleared, so a slow validator's result cannot adopt after the
  ///   detach.
  Future<void> detach() {
    final reply = Completer<void>();
    final ApplyCommand command = (
    function: _detach,
    arguments: (
    positionalArguments: null,
    namedArguments: <Symbol, Object?>{#reply: reply},
    ),
    compensation: null,
    );
    return _submit(command, reply, 'detach');
  }

  /// The [MemoryAction.detach] body: the old `detach()` turn, moved.
  void _detachAction(
      Pulse pulse,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token,
      ) {
    final command = pulse.type as MemoryCommand<T>;
    final reply = command.reply as Completer<void>;
    _enqueue(() async {
      _checkOpen();
      _detachUpstream();
    }).then<void>(
          (_) => reply.complete(null),
      onError: (Object error, StackTrace stackTrace) {
        reply.completeError(error, stackTrace);
      },
    );
  }

  void _detachUpstream() {
    _attachToken = null;
    _saveOnUpdate = false;
    _observer?.stop();
    _observer = null;
  }
}