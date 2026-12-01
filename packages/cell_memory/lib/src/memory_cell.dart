// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The persistence cell of the memory layer.
///
/// A [MemoryCell] wraps a source cell with durability: every accepted
/// pulse is projected to a value, encoded, and written through the
/// store per the cell's write policy, with compare-and-swap conflict
/// handling and configurable retry.
///
/// The source cell owns the value. The memory cell owns the record:
/// [MemoryCell.snapshot] is a [MemorySnapshot] — status, revision,
/// generation, and flags — never a `T`.
library;

import 'dart:async';

import 'package:cell/cell.dart';

import 'codec.dart';
import 'clock.dart';
import 'envelope.dart';
import 'id.dart';
import 'memory_action.dart';
import 'memory_cell_config.dart';
import 'memory_pulse.dart';
import 'memory_snapshot.dart';
import 'policy.dart';
import 'scheduler.dart';
import 'store.dart';

part 'instruction/apply_instruction.dart';
part 'instruction/attach_instruction.dart';
part 'instruction/close_instruction.dart';
part 'instruction/detach_instruction.dart';
part 'instruction/load_instruction.dart';
part 'instruction/memory_instruction_base.dart';
part 'instruction/remove_instruction.dart';
part 'instruction/resolve_instruction.dart';
part 'instruction/save_instruction.dart';
part 'instruction/unload_instruction.dart';
part 'memory_cell_chain.dart';
part 'memory_cell_deputy.dart';
part 'memory_cell_nucleus.dart';
part 'memory_flush.dart';

/// A durable [Cell] implementation that persists its state to a [MemoryStore].
///
/// [MemoryCell] acts as a managed wrapper around an in-memory state, ensuring
/// that transitions are recorded and can be recovered across application
/// restarts. It provides integrated support for optimistic concurrency
/// control using revision tracking and unique generation identifiers.
///
/// Unlike standard cells, a [MemoryCell] does not own the application data
/// directly; instead, it observes a "source cell" and manages the record
/// metadata (the "envelope") in storage.
///
/// ### When to use
/// - **Persistent State**: Use this when a component's state must survive
///   process restarts or system reboots.
/// - **Conflict Detection**: Use this to ensure that multiple instances of
///   an application can interact with the same state safely using built-in
///   Compare-And-Swap (CAS) logic.
/// - **Audit Requirements**: Use this when you need a stable history of
///   revisions for a particular state address.
///
/// ### How it works
/// 1. **Binding**: The cell is linked to a "source cell" (the source of truth)
///    and a "store" (the persistence backend).
/// 2. **Observation**: It monitors the source cell for changes. When a new
///    value is emitted, the [MemoryCell] projects that value into a
///    persistent format.
/// 3. **Persistence Pipeline**: The projected data is wrapped in a
///    [MemoryEnvelope], assigned a new revision number, and sent to the
///    [MemoryStore] according to a [MemoryWritePolicy].
/// 4. **Recovery**: During startup (via [open]), the cell reads from the
///    store and can automatically update the source cell via a "hydration"
///    callback.
///
/// ### Concurrency Safety
/// [MemoryCell] ensures that writes only succeed if the store's current
/// revision matches the cell's baseline. If a conflict occurs (e.g., another
/// process updated the record), the cell follows a [MemoryConflictPolicy]
/// to either fail, overwrite, or adopt the external changes.
///
/// ### See also
/// - [MemoryStore]: The abstract interface for the storage backend.
/// - [MemorySnapshot]: The point-in-time view of the record's metadata.
/// - [MemoryEnvelope]: The container used to move data between memory and storage.
/// {@category Getting Started}
/// {@category Architecture}
/// {@category Features}
interface class MemoryCell<T> extends CellBase {

  final MemoryCellNucleus<T> _nucleus;

  // ignore: use_super_parameters
  MemoryCell._(MemoryCellNucleus<T> nucleus)
      : _nucleus = nucleus,
        super.fromNucleus(nucleus);

  /// Creates a [MemoryCell] surface from an existing
  /// [MemoryCellNucleus].
  ///
  /// ### When to use
  /// - **Capability Hiding**: Use this to wrap a persistence nucleus in
  ///   a standard [Cell] interface when providing it to downstream
  ///   components that should not have access to durability actions.
  ///   The static type does the hiding: `Cell view = ...` exposes only
  ///   the reactive surface while the machinery stays intact.
  /// - **Surface Reconstruction**: Use this to create additional
  ///   handles over the same link — every view shares the nucleus's
  ///   runtime, so their [snapshot]s report the same revision.
  /// - **Mix-and-match views**: Pass [catalog] to rebuild the receptor
  ///   with a different instruction set for this surface only. A
  ///   partial catalog is fail-closed: an action whose entry is missing
  ///   completes with [StateError] instead of running.
  ///
  /// ### How it works
  /// Without [catalog], the factory returns a surface over the exact
  /// nucleus (same receptor, same instruction catalog, same runtime).
  /// With [catalog], it evolves a derivative nucleus that carries the
  /// provided instructions in its slots and a fresh receptor chain
  /// built from them, while still walking to the principal for the
  /// shared runtime and record state.
  ///
  /// ### Non-obvious
  /// - **Forensic symmetry**: the original cell and every
  ///   [fromNucleus] view report the same nucleus identity — they are
  ///   lenses on one persistent link, not copies.
  /// - **Governance still applies.** [fromNucleus] never bypasses the
  ///   nucleus's test rule; a catalog override is a capability change
  ///   *under* the existing gate.
  factory MemoryCell.fromNucleus(
    MemoryCellNucleus<T> nucleus, {
    Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>>? catalog,
  }) {
    if (catalog == null) return MemoryCell._(nucleus);
    final slots = nucleus.slots;
    final derived = MemoryCellNucleus<T>.evolve(
      principal: nucleus,
      receptor: Receptor<Cell>.instruction(_memoryDispatcherChain<T>(catalog)),
      slots: (
        memoryId: slots.memoryId,
        store: slots.store,
        codec: slots.codec,
        policy: slots.policy,
        scheduler: slots.scheduler,
        clock: slots.clock,
        source: slots.source,
        read: slots.read,
        hydrate: slots.hydrate,
        project: slots.project,
        onConflict: slots.onConflict,
        ttl: slots.ttl,
        ownsStore: slots.ownsStore,
        runtime: slots.runtime,
        catalog: catalog,
      ),
    );
    return MemoryCell._(derived);
  }

  // ── front door ────────────────────────────────────────────────────────

  /// Creates and initializes a [MemoryCell] to provide durability for a source cell.
  ///
  /// ### When to use
  /// - **Application Bootstrapping**: Use this during startup to link your core
  ///   logic cells to persistent storage.
  /// - **State Restoration**: Use this to automatically recover the last known
  ///   state of a component from a [MemoryStore].
  /// - **Persistence Injection**: Use this to wrap an existing reactive cell
  ///   (the [source]) with a persistence layer without modifying the source logic.
  ///
  /// ### How it works
  /// 1. **Validation**: The method verifies that conflict policies are
  ///    correctly paired with a [MemoryLifecycle.hydrate] callback. The
  ///    [MemoryRecord.id] was already validated by [MemoryRecord.new].
  /// 2. **Discovery**: If the [source] is a [ValueCell], the method
  ///    automatically infers how to read its state. Otherwise, an explicit
  ///    [MemoryLifecycle.read] function must be provided.
  /// 3. **Initialization**: It constructs a [MemoryCell] instance and sets up
  ///    an internal command pipeline to handle storage operations.
  /// 4. **Restoration**: If [MemoryLifecycle.mode] is [MemoryOpenMode.load]
  ///    or [MemoryOpenMode.loadOrSeed], the cell immediately attempts to
  ///    [load] the record from the store. If a value is found and
  ///    [MemoryLifecycle.hydrate] is provided, the source cell is updated.
  /// 5. **Initial Persistence**: If the mode is [MemoryOpenMode.seed] — or
  ///    [MemoryOpenMode.loadOrSeed] and the store is empty — the cell writes
  ///    the source's current state to the store.
  /// 6. **Cleanup**: If the initialization process fails (e.g., storage I/O
  ///    error), the method ensures that any owned resources are released
  ///    before rethrowing the error.
  ///
  /// ### Parameters
  /// - [source]: The reactive cell whose state is being persisted.
  /// - [record]: The durable record — the stable id, the storage backend,
  ///   and the codec that locate and translate `T` in the store.
  /// - [strategy]: The durability rules — the write policy, the conflict
  ///   policy, and the record's time-to-live.
  /// - [lifecycle]: The source coupling — how to read the live value, how
  ///   to hydrate a restored value, and what to project from a pulse —
  ///   plus the open-time synchronization [MemoryLifecycle.mode].
  /// - [infrastructure]: The system resources — the debounce scheduler, the
  ///   clock, and whether `close()` also closes the store.
  /// - [governance]: The governance quartet — context, test rule, synapses,
  ///   and the signal [EphemeralPolicy].
  ///
  /// ### Errors
  /// - Throws [ArgumentError] if the [source] is not a [ValueCell] and no
  ///   [MemoryLifecycle.read] function is provided.
  /// - Throws [ArgumentError] if a conflict policy requiring state adoption
  ///   is used without a [MemoryLifecycle.hydrate] callback.
  /// - Throws [ArgumentError] if [MemoryRecord.id] violates
  ///   [MemoryIdGrammar] (thrown by [MemoryRecord.new]).
  /// - Throws storage-specific exceptions (e.g., [MemoryIoException]) if
  ///   the initial restoration fails.
  static Future<MemoryCell<T>> open<T>(Cell source, {
    required MemoryRecord<T> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryLifecycle<T> lifecycle = const MemoryLifecycle<Never>(),
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    var effectiveRead = lifecycle.read;
    if (effectiveRead == null && source is ValueCell) {
      final valueDomain = source;
      effectiveRead = () => valueDomain.value;
    }
    if (effectiveRead == null) {
      throw ArgumentError.value(
        source,
        'source',
        'a non-ValueCell source requires an explicit read function',
      );
    }
    if (strategy.conflict is AdoptConflictPolicy && lifecycle.hydrate == null) {
      throw ArgumentError.value(
        strategy.conflict,
        'strategy',
        'the adopt policy requires a hydrate callback',
      );
    }
    if (strategy.conflict is MergeConflictPolicy && lifecycle.hydrate == null) {
      throw ArgumentError.value(
        strategy.conflict,
        'strategy',
        'the merge policy requires a hydrate callback',
      );
    }
    final runtime = MemoryRuntime<T>();
    final catalog = _memoryCatalog<T>();
    final overrides = infrastructure.customCatalog;
    if (overrides != null) {
      for (final entry in overrides.entries) {
        catalog[entry.key] =
            entry.value as Instruction<MemoryCell<T>, Pulse, Pulse>;
      }
    }
    final slots = (
      memoryId: record.id,
      store: record.store,
      codec: record.codec,
      policy: strategy.write,
      scheduler: infrastructure.scheduler ?? TimerScheduler(),
      clock: infrastructure.clock ?? SystemMemoryClock(),
      source: source,
      read: effectiveRead,
      hydrate: lifecycle.hydrate,
      project: lifecycle.project,
      onConflict: strategy.conflict,
      ttl: strategy.ttl,
      ownsStore: infrastructure.ownsStore,
      runtime: runtime,
      catalog: catalog,
    );

    final receptor =
        Receptor<Cell>.instruction(_memoryDispatcherChain<T>(catalog));
    final nucleus = MemoryCellNucleus<T>(
      slots: slots,
      receptor: receptor,
      context: governance.context,
      synapses: governance.synapses,
      testRule: governance.testRule,
      ephemeralPolicy: governance.ephemeralPolicy,
    );

    final memory = MemoryCell<T>._(nucleus);
    try {
      switch (lifecycle.mode) {
        case MemoryOpenMode.load:
          await memory.load();
        case MemoryOpenMode.seed:
          await memory._writeTurn(allowCreate: true);
        case MemoryOpenMode.loadOrSeed:
          await memory.load();
          if (runtime.revision == 0) {
            await memory._writeTurn(allowCreate: true);
          }
        case MemoryOpenMode.dormant:
          break;
      }
    } catch (_) {
      // The cell never reaches the caller: close the error stream and
      // release an owned store so a failed open leaks nothing.
      await runtime.releaseStore();
      if (infrastructure.ownsStore) {
        try {
          await record.store.close();
        } catch (_) {
          // The open error is the caller's error; a failing store
          // close must not replace it.
        }
      }
      rethrow;
    }
    return memory;
  }

  // ── surfaces ──────────────────────────────────────────────────────────


  /// The unique identifier used to address this cell's persistent state in storage.
  ///
  /// ### When to use
  /// - **Resource Identification**: Use this to identify which physical record
  ///   (e.g., a specific file name or database row key) represents this cell.
  /// - **Storage Auditing**: Use this string when inspecting a [MemoryStore]
  ///   externally to locate the specific [MemoryEnvelope] for this component.
  ///
  /// ### How it works
  /// The [memoryId] is established during [open] and remains immutable. It serves
  /// as the primary lookup key for all persistence operations ([load], [save],
  /// [remove]). To ensure cross-platform safety, the string is validated against
  /// [MemoryIdGrammar].
  ///
  /// ### Difference from `cell.id`
  /// While both are identifiers, they serve different layers of the system:
  /// - **`cell.id` (Reactive Identity)**: Identifies the cell's location within
  ///    the in-memory **Reactive Graph**. It is used for routing signals,
  ///   debugging the graph topology, and logical naming.
  /// - **`memoryId` (Storage Identity)**: Identifies the cell's location within
  ///   the **Persistence Layer**.
  ///
  /// In many cases, these IDs are the same. However, they can differ—for example,
  /// when multiple cells in different graph locations (different `id`s) are
  /// designed to synchronize against the same shared record in storage
  /// (same `memoryId`).
  ///
  /// ### See also
  /// - [MemoryIdGrammar]: The rules governing valid persistence identifiers.
  String get memoryId => _nucleus.slots.memoryId;

  /// Whether [close] closes the wrapped store.
  bool get ownsStore => _nucleus.slots.ownsStore;

  /// The point-in-time metadata and synchronization status of the persistent record.
  ///
  /// ### When to use
  /// - **UI Integration**: Use this to drive UI indicators (e.g., showing a
  ///   spinner when [MemorySnapshot.status] is `saving`).
  /// - **Conflict Resolution**: Inspect [MemoryCell.conflict] to handle
  ///   optimistic concurrency failures.
  /// - **Durability Checks**: Check [MemorySnapshot.revision] to verify how many
  ///   successful writes have occurred.
  ///
  /// ### How it works
  /// This getter returns a [MemorySnapshot] that captures the current
  /// internal state of the durability pipeline. It is a flyweight object
  /// derived from the internal [MemoryRuntime].
  ///
  /// **Note**: This does not return the application data [T]; that data
  /// is managed by the source cell.
  MemorySnapshot get snapshot {
    final runtime = _nucleus.runtime;
    final MemoryStatus status;
    if (runtime.closed) {
      status = MemoryStatus.closed;
    } else if (runtime.saveSuspended) {
      status = MemoryStatus.conflicted;
    } else if (runtime.lastError != null && runtime.touched) {
      status = MemoryStatus.failed;
    } else if (runtime.writeFuture != null) {
      status = MemoryStatus.saving;
    } else if (runtime.touched) {
      status = MemoryStatus.dirty;
    } else if (runtime.loaded) {
      status = MemoryStatus.clean;
    } else {
      status = MemoryStatus.unloaded;
    }
    return MemorySnapshot(
      status: status,
      revision: runtime.revision,
      generation: runtime.generation,
      loaded: runtime.loaded,
      dirty: runtime.touched,
      attached: runtime.attached,
      lastError: runtime.lastError,
      conflict: runtime.conflict,
    );
  }

  /// Indicates if the cell has finished its initial synchronization with the store.
  ///
  /// ### How it works
  /// This becomes `true` after the first successful [load] or [save]
  /// operation completes, regardless of whether a record was actually
  /// found in the store.
  bool get loaded => _nucleus.runtime.loaded;

  /// Whether an upstream observer is installed.
  bool get attached => _nucleus.runtime.attached;

  /// Indicates if an update has been accepted but not yet written to storage.
  ///
  /// ### When to use
  /// Check this to determine if there is pending I/O. A `true` value
  /// indicates that the in-memory state is ahead of the persistent store.
  bool get dirty => _nucleus.runtime.touched;

  /// Whether the cell has been closed by `unload` or `close`.
  bool get closed => _nucleus.runtime.closed;

  /// The last failed write or ingress encoding; null after a success.
  Object? get lastError => _nucleus.runtime.lastError;

  /// Broadcast stream of write failures and ingress encoding failures.
  Stream<Object> get errors => _nucleus.runtime.errors.stream;

  /// The stored row held while conflicted, when known.
  MemoryEnvelope? get conflict => _nucleus.runtime.conflict;

  /// The topmost *activated* principal surface.
  ///
  /// Deputies walk to the original cell so their emissions mirror to
  /// the principal's registry. A [fromNucleus] view whose principal
  /// nucleus was never activated (a standalone composition unit) is
  /// its own root — there is no principal surface to mirror to.
  MemoryCell<T> get _rootCell {
    MemoryCellNucleus<T> nucleus = _nucleus;
    while (nucleus.principal != null && nucleus.principal!.isActivated) {
      nucleus = nucleus.principal!;
    }
    return nucleus.cell as MemoryCell<T>;
  }

  // ── capability manifest ───────────────────────────────────────────────

  late final Pulse Function({required Completer<Object?> reply}) _load = _loadCommand;

  Pulse _loadCommand({required Completer<Object?> reply}) => MemoryCommand<T>(MemoryAction.load, reply: reply);

  late final Pulse Function({required Completer<Object?> reply})
      _save = _saveCommand;

  Pulse _saveCommand({required Completer<Object?> reply}) =>
      MemoryCommand<T>(MemoryAction.save, reply: reply);

  late final Pulse Function({
    required Completer<void> reply,
    required MemoryResolution resolution,
  }) _resolve = _resolveCommand;

  Pulse _resolveCommand({
    required Completer<void> reply,
    required MemoryResolution resolution,
  }) => MemoryCommand<T>(MemoryAction.resolve, reply: reply,
      resolution: resolution);

  late final Pulse Function({required Completer<void> reply}) _unload =
      _unloadCommand;

  Pulse _unloadCommand({required Completer<void> reply}) =>
      MemoryCommand<T>(MemoryAction.unload, reply: reply);

  late final Pulse Function({
    required Completer<Object?> reply,
    required Cell source,
    T? Function(Pulse pulse)? project,
  }) _attach = _attachCommand;

  Pulse _attachCommand({
    required Completer<Object?> reply,
    required Cell source,
    T? Function(Pulse pulse)? project,
  }) => MemoryCommand<T>(MemoryAction.attach, reply: reply,
      source: source, project: project);

  late final Pulse Function({required Completer<void> reply}) _detach =
      _detachCommand;

  Pulse _detachCommand({required Completer<void> reply}) =>
      MemoryCommand<T>(MemoryAction.detach, reply: reply);

  late final Pulse Function({required Completer<void> reply}) _close =
      _closeCommand;

  Pulse _closeCommand({required Completer<void> reply}) =>
      MemoryCommand<T>(MemoryAction.close, reply: reply);

  late final Pulse Function({
    required Completer<Object?> reply,
    required bool detach,
    MemoryVersion? ifVersion,
  }) _remove = _removeCommand;

  Pulse _removeCommand({
    required Completer<Object?> reply,
    required bool detach,
    MemoryVersion? ifVersion,
  }) => MemoryCommand<T>(MemoryAction.remove, reply: reply, detach: detach,
      ifVersion: ifVersion);

  /// The collection of function references that define the cell's
  /// governable action surface.
  ///
  /// ### When to use
  /// - **Governance & Testing**: Used by [TestCell] rules to intercept
  ///   and authorize interactions before they are processed by the cell.
  /// - **Middleware**: Used by decorators to identify which operations
  ///   can be wrapped or audited.
  ///
  /// ### How it works
  /// This getter returns a set of function references. In the case of
  /// [MemoryCell], it includes the standard [apply] method and the
  /// internal "Command Minting" functions (e.g., [_load], [_save]).
  ///
  /// The framework uses these references to perform identity checks.
  /// When an interaction is attempted, the system compares the target
  /// function against this list to determine which specific durability
  /// action is being performed.
  ///
  /// ### Design Note: Surface vs. User API
  /// This list specifically uses internal tear-offs (prefixed with `_`)
  /// rather than public methods (like `load()` or `save()`).
  /// - **Stability**: Public methods are ergonomics wrappers that return
  ///   Futures; internal tear-offs are stable capabilities that return
  ///   [Pulse] signals.
  /// - **Security**: Governing the internal "Surface API" ensures that
  ///   security rules cannot be bypassed by calling the command pipeline
  ///   directly, while preventing recursive logic errors that can occur
  ///   when governing public-facing async wrappers.
  /// - **Encapsulation**: While the references are exposed in this
  ///   iterable for identity comparison, the functions themselves
  ///   remain private to prevent external callers from invoking the
  ///   low-level command pipeline directly.
  @override
  Iterable<Function> get modifiable => {
    apply<dynamic>,
    _load,
    _save,
    _resolve,
    _unload,
    _attach,
    _detach,
    _close,
    _remove,
  };

  /// Identifies the [MemoryAction] associated with a specific durability
  /// action tear-off.
  ///
  /// ### When to use
  /// - **Governance & Security**: Use this within [TestCell] rules or
  ///   middleware to determine which specific durability operation (e.g.,
  ///   `load`, `save`, `remove`) is being attempted.
  /// - **Command Auditing**: Use this to translate raw function references
  ///   into a enumerable action type for logging or telemetry.
  ///
  /// ### How it works
  /// This method performs an identity check (`identical`) between the
  /// provided [fn] and the internal, private tear-offs of the durability
  /// manifest (such as `_load`, `_save`, etc.).
  ///
  /// ### Constraints
  /// - **Instance Specificity**: Tear-offs are unique to each cell instance.
  ///   A tear-off from a "Deputy" (proxy) cell will not be identical to
  ///   the tear-off from its "Principal" (source) cell.
  /// - **Return Value**: Returns the matching [MemoryAction] if the
  ///   function is a recognized durability action; otherwise, returns `null`.
  MemoryAction? _actionOf(Function fn) {
    if (identical(fn, _load)) return MemoryAction.load;
    if (identical(fn, _save)) return MemoryAction.save;
    if (identical(fn, _resolve)) return MemoryAction.resolve;
    if (identical(fn, _unload)) return MemoryAction.unload;
    if (identical(fn, _attach)) return MemoryAction.attach;
    if (identical(fn, _detach)) return MemoryAction.detach;
    if (identical(fn, _close)) return MemoryAction.close;
    if (identical(fn, _remove)) return MemoryAction.remove;
    return null;
  }

  /// Creates a [TestCell] governance rule that restricts execution to a specific
  /// set of durability actions.
  ///
  /// ### When to use
  /// - **Security Sandboxing**: Use this to create a restricted view of a
  ///   [MemoryCell], preventing certain operations like `remove` or `unload`
  ///   in specific contexts.
  /// - **Testing**: Use this in unit tests to verify that a component only
  ///   attempts to perform the storage actions it is authorized to use.
  /// - **Read-Only Mode**: Pass a set containing only [MemoryAction.load] to
  ///   effectively lock the cell against mutations.
  ///
  /// ### How it works
  /// This method returns a [TestCell] that intercepts every interaction attempt.
  /// It performs the following checks:
  /// 1. **Commands**: If the object is a [MemoryCommand], it is permitted
  ///    immediately as its validity was checked when the command was minted.
  /// 2. **Signal Pulses**: Standard pulses are only allowed if
  ///    [MemoryAction.apply] is present in the [allow] set.
  /// 3. **Action Tear-offs**: If a function is passed, the rule identifies if
  ///    it is one of this cell's durability actions (like `load` or `save`).
  ///    The call is allowed only if that specific action is in the [allow] set.
  /// 4. **Infrastructure Support**: Parameters like positional/named arguments,
  ///    null values, and [Completer] objects are explicitly allowed to ensure
  ///    the internal command pipeline functions correctly.
  ///
  /// ### Errors
  /// Any interaction not explicitly recognized or authorized by the [allow] set
  /// results in a "fail-closed" state, where the interaction is denied.
  static TestCell<Cell> allow(Set<MemoryAction> allow) =>
      TestCell<Cell>.chain([
        TestCell<Cell>((object, {host, arguments, user}) {
          if (object is MemoryCommand) return true;
          if (object is Pulse) return allow.contains(MemoryAction.apply);
          if (object is Function) {
            final h = host;
            if (h is MemoryCell) {
              final action = h._actionOf(object);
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

  // ── public operations ─────────────────────────────────────────────────

  /// Refreshes the cell by reading the latest record from the store.
  ///
  /// ### When to use
  /// Call this to synchronize the local state with the store if you
  /// expect the store has been updated by an external process.
  ///
  /// ### How it works
  /// This fetches the latest [MemoryEnvelope]. If [MemoryLifecycle.hydrate] was provided
  /// during [open], the restored value is pushed into the source cell.
  Future<LoadResult<T>> load() {
    final reply = Completer<Object?>();
    return _submit<LoadResult<T>>(
      (
        function: _load,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply},
        ),
        compensation: null,
      ),
      reply,
      'load',
    );
  }

  /// Attempts to write the current in-memory state to the persistent store.
  ///
  /// ### How it works
  /// The cell encodes the source value, increments the local revision,
  /// and sends a write request to the store. If the write fails due
  /// to a revision mismatch, the configured [MemoryConflictPolicy] is
  /// triggered.
  ///
  /// Returns a future that completes once the store has acknowledged the
  /// write or the conflict has been resolved.
  Future<MemoryEnvelope?> save() {
    final reply = Completer<Object?>();
    return _submit<MemoryEnvelope?>(
      (
        function: _save,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply},
        ),
        compensation: null,
      ),
      reply,
      'save',
    );
  }

  /// Resolves a held conflict per [resolution].
  ///
  /// `keepLocal` rebases the baseline onto the stored row and writes
  /// the local value again. `takeRemote` decodes the stored row,
  /// hydrates the source, and adopts the stored baseline. `merge`
  /// computes `merge(local, remote)`, hydrates, and writes.
  ///
  /// No-op when no conflict is held.
  Future<void> resolve(MemoryResolution resolution) {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _resolve,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply, #resolution: resolution},
        ),
        compensation: null,
      ),
      reply,
      'resolve',
    );
  }

  /// Flushes a dirty value, detaches the upstream, emits `unloaded`,
  /// and stops emitting. The durable record remains.
  Future<void> unload() {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _unload,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply},
        ),
        compensation: null,
      ),
      reply,
      'unload',
    );
  }

  /// Wires [upstream] through `Cell.observe`: every upstream pulse is
  /// projected and adopted. Throws [StateError] when already attached.
  Future<void> attach(
    Cell upstream, {
    T? Function(Pulse pulse)? project,
  }) {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _attach,
        arguments: (
          positionalArguments: null,
          namedArguments: {
            #reply: reply,
            #source: upstream,
            #project: project,
          },
        ),
        compensation: null,
      ),
      reply,
      'attach',
    );
  }

  /// Stops the upstream wiring created by [attach]. Idempotent.
  Future<void> detach() {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _detach,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply},
        ),
        compensation: null,
      ),
      reply,
      'detach',
    );
  }

  /// Flushes once, releases an owned store, and stops emitting.
  /// Idempotent, including two calls made before the first one runs.
  Future<void> close() {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _close,
        arguments: (
          positionalArguments: null,
          namedArguments: {#reply: reply},
        ),
        compensation: null,
      ),
      reply,
      'close',
    );
  }

  /// Deletes the durable record and clears the baseline. Does not close
  /// the cell — [load] may hydrate it again.
  ///
  /// [detach] also stops the upstream wiring (default). [ifVersion]
  /// guards the delete against a concurrent writer.
  Future<void> remove({bool detach = true, MemoryVersion? ifVersion}) {
    final reply = Completer<Object?>();
    return _submit<void>(
      (
        function: _remove,
        arguments: (
          positionalArguments: null,
          namedArguments: {
            #reply: reply,
            #detach: detach,
            #ifVersion: ifVersion,
          },
        ),
        compensation: null,
      ),
      reply,
      'remove',
    );
  }

  /// Submits [command] through `CellBase.apply` and returns the reply
  /// channel of the public method that built it.
  ///
  /// [ApplyRejected] is the integrity gate: the tear-off never entered
  /// the instruction. It surfaces as a [StateError]; the instruction's
  /// own failures travel on the reply completer untouched. These
  /// methods never pass `tx`, so `ApplyStaged` cannot occur.
  Future<R> _submit<R>(
    ApplyCommand command,
    Completer<Object?> reply,
    String name,
  ) {
    final outcome = apply(command);
    if (outcome is ApplyRejected) {
      return Future<R>.error(StateError('$name rejected'));
    }
    if (outcome is Future<ApplyOutcome>) {
      return outcome.then((next) {
        if (next is ApplyRejected) throw StateError('$name rejected');
        return reply.future.then((value) => value as R);
      });
    }
    return reply.future.then((value) => value as R);
  }

  /// Creates a governed projection of this cell that shares its underlying
  /// state and storage logic.
  ///
  /// ### When to use
  /// - **Permission Narrowing**: Use a [testRule] to create a restricted view
  ///   of a cell, for example, allowing a component to only call `load()`
  ///   but not `remove()`.
  /// - **Lifecycle Management**: Provide an [ephemeralPolicy] to set specific
  ///   signal expiration times or hop limits for interactions performed
  ///   through this instance.
  /// - **Identity Overrides**: Use a different [context] to change the
  ///   actor or reason associated with storage operations without creating
  ///   a new physical cell.
  ///
  /// ### How it works
  /// 1. **Shared Runtime**: The deputy points to the same internal state
  ///    and persistence logic as the original cell. Any update made
  ///    through the deputy is reflected in the original, and vice versa.
  /// 2. **Additive Governance**: Governance rules are layered. The
  ///    deputy's [testRule] is applied on top of the original cell's rule.
  ///    This means a deputy can only restrict permissions further; it
  ///    cannot grant permissions that the original cell has denied.
  /// 3. **Optimization**: If all parameters are their default values, the
  ///    method returns the current instance (`this`) to avoid unnecessary
  ///    object allocation.
  /// 4. **Connectivity**: The [synapses] parameter determines if this
  ///    specific deputy can propagate signals to downstream listeners.
  ///
  /// ### Parameters
  /// - [ephemeralPolicy]: Defines lifecycle constraints like Time-to-Live
  ///   (TTL) for signals originating from this deputy.
  /// - [context]: The security authority and operational metadata for
  ///   requests made via this deputy.
  /// - [testRule]: A governance policy used to intercept and authorize
  ///   specific interactions.
  /// - [synapses]: The connectivity registry for this specific projection.
  @override
  FutureOr<MemoryCell<T>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    if (identical(testRule, TestCell.allowAll) &&
        identical(context, DeputyContext.system) &&
        ephemeralPolicy == null &&
        identical(synapses, Synapses.enabled)) {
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

  /// A read-only view sharing this cell's runtime. Every durability
  /// method returns a future that completes with [UnsupportedError].
  @override
  MemoryCell<T> get unmodifiable => UnmodifiableMemoryCell._(this);

  // ── ingress ────────────────────────────────────────────────────────────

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

  Object? _encodeValue(T? value) =>
      _nucleus.slots.codec.encode(value as T);

  String _payloadKey(Object? encoded) =>
      const JsonPayloadKey().keyOf(encoded);

  // ── mailbox turns ──────────────────────────────────────────────────────

  /// Appends [turn] to the runtime's FIFO mailbox and completes
  /// [reply] and the continuation from its result.
  void _enqueue({
    required MemoryCommand<T> command,
    required Future<Object?> Function() turn,
    void Function({required Pulse? result, required dynamic token})? future,
    required dynamic token,
  }) {
    final runtime = _nucleus.runtime;
    final reply = command.reply;
    final Future<Object?> work = runtime.mailbox.then((_) => turn());
    runtime.mailbox = work.then((_) {}, onError: (_) {});
    work.then((result) {
      if (reply != null && !reply.isCompleted) reply.complete(result);
      if (result is Pulse) {
        future?.call(result: result, token: token);
      }
    }, onError: (Object error, StackTrace stackTrace) {
      if (reply != null && !reply.isCompleted) {
        reply.completeError(error, stackTrace);
      }
    });
  }

  // -- cross-capability routes --------------------------------------------
  //
  // The instruction turns call each other through these routes, which
  // resolve the catalog on the principal cell. The flush barriers of
  // `unload`/`close`, the rebases of `resolve`, the seed modes of
  // `open`, and the attach observer's adopt all honor the catalog's
  // overrides through here.

  /// Routes one flush through the catalog's save capability.
  ///
  /// When the save entry is not a [SaveInstruction], a fully custom
  /// save owns the persistence contract and the internal flush is a
  /// no-op.
  Future<MemoryEnvelope?> _writeTurn({bool allowCreate = false}) {
    final save = _nucleus.slots.catalog[MemoryAction.save];
    if (save is SaveInstruction<T>) {
      return save.writeTurn(
        this,
        MemoryFlushContext<T>._(this),
        allowCreate: allowCreate,
      );
    }
    return Future<MemoryEnvelope?>.value(null);
  }

  /// Routes one unwiring through the catalog's detach capability.
  Future<void> _detachTurn() {
    final detach = _nucleus.slots.catalog[MemoryAction.detach];
    if (detach is DetachInstruction<T>) {
      return detach.detachTurn(this);
    }
    return Future<void>.value();
  }

  /// Routes one adopt through the catalog's apply capability.
  ///
  /// The attach observer delivers domain pulses through here, so a
  /// custom [ApplyInstruction] governs attached ingress too.
  MemoryPulse<T>? _adopt(
    Pulse pulse,
    T? Function(Pulse pulse) project,
  ) {
    final apply = _nucleus.slots.catalog[MemoryAction.apply];
    if (apply is ApplyInstruction<T>) {
      return apply.adopt(this, pulse, project);
    }
    return null;
  }

  // ── scheduling ─────────────────────────────────────────────────────────

  String _mintGeneration() {
    final bytes = <int>[];
    for (var i = 0; i < 16; i++) {
      _mintState = (_mintState * 1103515245 + 12345) & 0x7fffffff;
      bytes.add(_mintState & 0xff);
    }
    return bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static int _mintState = 0x9e3779b9 ^ DateTime.now().microsecondsSinceEpoch;

  /// Schedules a flush per the write policy.
  void _scheduleWrite() {
    final runtime = _nucleus.runtime;
    final policy = _nucleus.slots.policy;
    if (!policy.enabled) return;
    if (runtime.closed || runtime.closing || runtime.saveSuspended) return;
    switch (policy.mode) {
      case MemoryWriteMode.immediate:
        final inFlight = runtime.writeFuture;
        if (inFlight == null) {
          final run = _runScheduledWrite();
          runtime.writeFuture = run;
          run.whenComplete(() {
            if (identical(runtime.writeFuture, run)) {
              runtime.writeFuture = null;
            }
          });
        }
      case MemoryWriteMode.debounced:
        runtime.debounce?.cancel();
        runtime.maxWait?.cancel();
        runtime.debounce = _nucleus.slots.scheduler.schedule(
          policy.debounce,
          _runScheduledWrite,
        );
        final maxWaitDeadline = policy.maxWait;
        runtime.maxWait = _nucleus.slots.scheduler.schedule(
          maxWaitDeadline,
          _runScheduledWrite,
        );
      case MemoryWriteMode.explicit:
        return;
    }
  }

  Future<void> _runScheduledWrite() {
    final runtime = _nucleus.runtime;
    final work = runtime.mailbox.then((_) async {
      await _writeTurn();
    });
    runtime.mailbox = work.then((_) {}, onError: (_) {});
    // A scheduled write's failure is already reported on 
    // inside the turn; the returned future must never surface an
    // unhandled error.
    return work.then((_) {}, onError: (_) {});
  }

  // ── egress ─────────────────────────────────────────────────────────────

  /// Broadcasts [pulse] from the write engine and the attach observer —
  /// the emissions that do not travel through the dispatcher
  /// continuation.
  ///
  /// When the emitting host is a deputy, the principal's registry must
  /// hear the pulse too (a context-only deputy's `save` still writes
  /// the shared record, and principal observers must see the stored
  /// event). Two registries, one callback each — never a second
  /// delivery on the same registry.
  void _emit(MemoryPulse<T> pulse) {
    if (_nucleus.runtime.closed) return;
    _nucleus.synapses.call(pulse);
    final root = _rootCell;
    if (!identical(this, root)) root._nucleus.synapses.call(pulse);
  }

  void _reportError(Object error) {
    final runtime = _nucleus.runtime;
    runtime.lastError = error;
    if (!runtime.errors.isClosed) runtime.errors.add(error);
  }

}
