// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The persistence cell of the memory layer.
///
/// A [MemoryCell] wraps a domain cell with durability: every accepted
/// pulse is projected to a value, encoded, and written through the
/// store per the cell's write policy, with compare-and-swap conflict
/// handling and configurable retry.
///
/// The domain cell owns the value. The memory cell owns the record:
/// [MemoryCell.value] is a [MemorySnapshot] — status, revision,
/// generation, and flags — never a `T`.
library;

import 'dart:async';

import 'package:cell/cell.dart';

import 'codec.dart';
import 'clock.dart';
import 'envelope.dart';
import 'id.dart';
import 'memory_pulse.dart';
import 'memory_snapshot.dart';
import 'policy.dart';
import 'scheduler.dart';
import 'store.dart';

part 'memory_cell_chain.dart';
part 'memory_cell_deputy.dart';
part 'memory_cell_nucleus.dart';

/// The persistence cell of the memory layer.
///
/// ## Binding
///
/// `open` takes the domain cell whose values this cell persists:
///
/// * [MemoryCell.open.domain] — the cell that owns `T`.
/// * `read` — how a flush reads the live value; defaults to the domain
///   cell's `value` when the domain is a `ValueCell`.
/// * `hydrate` — how a load or conflict adopt writes a restored value
///   back into the domain; optional, required for adopt/merge.
/// * `project` — how an incoming pulse maps to `T`; defaults to the
///   pulse payload; returning `null` suppresses the pulse.
///
/// ## Runtime
///
/// Every durability command — load, save, resolve, unload, attach,
/// detach, close, remove — runs as one turn on the runtime's single
/// FIFO mailbox. `close`/`unload` latch admission synchronously; turns
/// already queued drain first. Every admitted command's future
/// completes exactly once.
///
/// ## Writing
///
/// A flush reads the live domain value, encodes it, and compares the
/// canonical payload key against the stored baseline — dirtiness is
/// decided by the codec, never by `T.==`. A write sends the baseline
/// revision/generation as the expected version; [MemoryConflict] routes
/// through the conflict policy ([MemoryConflictPolicy]); retryable
/// [MemoryIoException]s retry per [MemoryWritePolicy.retry].
///
/// ## Events
///
/// [MemoryEvent.applied] on accept, [loaded] on restore, [stored] on
/// commit, [conflicted]/[resolved]/[failed] on the conflict and failure
/// paths, [unloaded] on unload, [removed] on remove. Failures are also
/// reported on [errors].
final class MemoryCell<T> extends CellBase {
  // ignore: use_super_parameters
  MemoryCell._(MemoryCellNucleus<T> nucleus)
      : _nucleus = nucleus,
        super.fromNucleus(nucleus);

  final MemoryCellNucleus<T> _nucleus;

  // ── front door ────────────────────────────────────────────────────────

  /// Opens a memory cell around [domain].
  ///
  /// [read] defaults to the domain's `value` when [domain] is a
  /// [ValueCell]; for any other domain a [read] must be supplied, or
  /// `open` throws [ArgumentError].
  ///
  /// `restore: true` (the default) loads the stored record before
  /// `open` returns; a failed open never leaks: the cell's error stream
  /// is closed, and an owned store is closed before the error is
  /// rethrown.
  ///
  /// `persistInitial: true` writes the domain's current value once when
  /// the store holds nothing. `ownsStore: true` makes [close] close the
  /// store. `ttl` sets the expiry of every committed row.
  ///
  /// The default conflict policy is [MemoryConflictPolicy.adopt], which
  /// requires [hydrate]; without [hydrate] the default is
  /// [MemoryConflictPolicy.fail].
  static Future<MemoryCell<T>> open<T>(
    Cell domain, {
    required String id,
    required MemoryStore store,
    required MemoryCodec<T> codec,
    T? Function()? read,
    FutureOr<bool> Function(T value)? hydrate,
    T? Function(Pulse pulse)? project,
    Context context = Context.system,
    MemoryWritePolicy policy = const MemoryWritePolicy(),
    MemoryConflictPolicy onConflict = const MemoryConflictPolicy.adopt(),
    Duration? ttl,
    bool restore = true,
    bool persistInitial = false,
    bool ownsStore = false,
    MemoryScheduler? scheduler,
    MemoryClock? clock,
    TestCell testRule = TestCell.allowAll,
  }) async {
    MemoryIdGrammar.check(id);
    var effectiveRead = read;
    if (effectiveRead == null && domain is ValueCell) {
      final valueDomain = domain;
      effectiveRead = () => valueDomain.value;
    }
    if (effectiveRead == null) {
      throw ArgumentError.value(
        domain,
        'domain',
        'a non-ValueCell domain requires an explicit read function',
      );
    }
    if (onConflict is AdoptConflictPolicy && hydrate == null) {
      throw ArgumentError.value(
        onConflict,
        'onConflict',
        'the adopt policy requires a hydrate callback',
      );
    }
    if (onConflict is MergeConflictPolicy && hydrate == null) {
      throw ArgumentError.value(
        onConflict,
        'onConflict',
        'the merge policy requires a hydrate callback',
      );
    }
    final runtime = MemoryRuntime<T>();
    final slots = (
      memoryId: id,
      store: store,
      codec: codec,
      policy: policy,
      scheduler: scheduler ?? TimerScheduler(),
      clock: clock ?? SystemMemoryClock(),
      domain: domain,
      read: effectiveRead,
      hydrate: hydrate,
      project: project,
      onConflict: onConflict,
      ttl: ttl,
      ownsStore: ownsStore,
      runtime: runtime,
    );
    final receptor = Receptor<Cell>.instruction(
        _memoryDispatcherChain<T>(_memoryCatalog<T>()));
    final nucleus = MemoryCellNucleus<T>(
      slots: slots,
      receptor: receptor,
      context: context,
      synapses: Synapses(),
      testRule: testRule,
    );
    final cell = MemoryCell<T>._(nucleus);
    try {
      if (restore) {
        await cell.load();
        if (persistInitial && runtime.revision == 0) {
          await cell._writeTurn(allowCreate: true);
        }
      } else if (persistInitial) {
        await cell._writeTurn(allowCreate: true);
      }
    } catch (_) {
      // The cell never reaches the caller: close the error stream and
      // release an owned store so a failed open leaks nothing.
      await runtime.releaseStore();
      if (ownsStore) {
        try {
          await store.close();
        } catch (_) {
          // The open error is the caller's error; a failing store
          // close must not replace it.
        }
      }
      rethrow;
    }
    return cell;
  }

  // ── surfaces ──────────────────────────────────────────────────────────

  /// The stable memory id of this cell.
  String get memoryId => _nucleus.slots.memoryId;

  /// The domain cell whose values this cell persists.
  Cell get domain => _nucleus.slots.domain;

  /// The durable backend.
  MemoryStore get store => _nucleus.slots.store;

  /// The value codec.
  MemoryCodec<T> get codec => _nucleus.slots.codec;

  /// The write-through configuration.
  MemoryWritePolicy get policy => _nucleus.slots.policy;

  /// The debounce scheduler.
  MemoryScheduler get scheduler => _nucleus.slots.scheduler;

  /// Whether [close] closes [store].
  bool get ownsStore => _nucleus.slots.ownsStore;

  /// The point-in-time view of the record this cell owns.
  ///
  /// Never a `T`: the domain cell owns the value.
  MemorySnapshot get value {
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

  /// Whether a load has finished (hit or miss).
  bool get loaded => _nucleus.runtime.loaded;

  /// Whether an upstream observer is installed.
  bool get attached => _nucleus.runtime.attached;

  /// Whether an accepted pulse is still unwritten.
  bool get dirty => _nucleus.runtime.touched;

  /// Whether the cell has been closed by `unload` or `close`.
  bool get closed => _nucleus.runtime.closed;

  /// The last failed write or ingress encoding; null after a success.
  Object? get lastError => _nucleus.runtime.lastError;

  /// Broadcast stream of write failures and ingress encoding failures.
  Stream<Object> get errors => _nucleus.runtime.errors.stream;

  /// The stored row held while conflicted, when known.
  MemoryEnvelope? get conflict => _nucleus.runtime.conflict;

  /// The cell's egress registry.
  ///
  /// Link downstream listeners with
  /// `memory.synapses.link(memory, downstreamCell: listener)`.
  Synapses get synapses => _nucleus.synapses;

  MemoryCell<T> get _rootCell {
    MemoryCellNucleus<T> nucleus = _nucleus;
    while (nucleus.principal != null) {
      nucleus = nucleus.principal!;
    }
    return nucleus.cell as MemoryCell<T>;
  }

  // ── capability manifest ───────────────────────────────────────────────

  late final Pulse Function({required Completer<Object?> reply}) _load =
      _loadCommand;

  Pulse _loadCommand({required Completer<Object?> reply}) =>
      MemoryCommand<T>(MemoryAction.load, reply: reply);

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

  /// The durability action [fn] tears off, or `null` when [fn] is not
  /// one of this cell's action tear-offs (including `Cell.apply`).
  ///
  /// Tear-offs are per instance, so identity — not equality — is the
  /// test: a deputy's tear-off is never identical to the principal's.
  MemoryAction? actionOf(Function fn) {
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

  /// A [TestCell] that allows only the durability actions in [allow].
  ///
  /// The only narrowing surface: a function passes only when the host
  /// maps it to an allowed action; a [MemoryCommand] always passes (its
  /// tear-off was already gated by `apply`); any other pulse passes
  /// only when [MemoryAction.apply] is allowed. Everything else fails
  /// closed — the framework's non-action shapes (null compensation/user
  /// slots, the apply arguments record, and the reply completer inside
  /// command arguments) are exempted explicitly because the command
  /// they belong to already passed the gate.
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

  // ── public operations ─────────────────────────────────────────────────

  /// Reads the store, adopts the stored baseline, and hydrates the
  /// domain cell with the restored value.
  ///
  /// A miss keeps the domain value and returns
  /// `LoadResult(restored: null, applied: false)`. A corrupt row throws
  /// [MemoryCorrupt]. If a pulse arrived while the read was in flight,
  /// the baseline is still adopted but the restored value is not
  /// hydrated — the live value wins.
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

  /// Writes the current domain value when the encoded payload differs
  /// from the stored baseline. Returns the committed envelope, or
  /// `null` when there was nothing to write.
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
  /// hydrates the domain, and adopts the stored baseline. `merge`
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

  /// Creates a governed, memory-typed projection of this cell that
  /// shares its runtime. The deputy's rule is chained additively on top
  /// of this cell's rule — permissions can only narrow. Default
  /// arguments return `this`.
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

  /// The synchronous [MemoryAction.apply] body: called by the
  /// dispatcher after the TestCell gate. Adopts the pulse payload or
  /// drops it.
  MemoryPulse<T>? _applyAction(Pulse pulse) {
    return _adopt(pulse, _nucleus.slots.project ?? _defaultProject);
  }

  /// Projects [pulse], encodes the projected value, and — when
  /// accepted — advances the pulse counter, marks the runtime touched,
  /// and schedules a write. Returns the emitted [MemoryPulse], or null
  /// on rejection or echo.
  ///
  /// Echoes are suppressed in two ways: a pulse identical to the last
  /// emission, and any memory pulse whose [Pulse.source] is this cell.
  /// Once `unload` or `close` has been called, ingress latches: the
  /// pulse is dropped before projection or encoding, without an
  /// `errors` report — a rejected pulse is not a failure.
  MemoryPulse<T>? _adopt(
    Pulse pulse,
    T? Function(Pulse pulse) project,
  ) {
    final runtime = _nucleus.runtime;
    if (runtime.closed || runtime.closing) return null;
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
    if (next == null && !_nucleus.slots.codec.acceptsNull) {
      _reportError(MemoryNotSerializable(
          'null is not serializable by ${_nucleus.slots.codec.name}'));
      return null;
    }
    // Encode before committing: a non-serializable value must be
    // rejected without advancing the counter, and the failure belongs
    // on `errors`, not in the framework's delivery path.
    final Object? encoded;
    try {
      encoded = _encodeValue(next);
      _payloadKey(encoded);
    } on MemoryNotSerializable catch (e) {
      _reportError(e);
      return null;
    } catch (e) {
      _reportError(
          MemoryCorrupt('incoming value cannot be encoded as $T: $e'));
      return null;
    }
    runtime.pulseCounter++;
    runtime.touched = true;
    final emitted = memoryApplied<T>(
      source: this,
      value: next,
      revision: runtime.revision,
    );
    runtime.lastEmitted = emitted;
    _scheduleWrite();
    return emitted;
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

  // -- load --

  void _loadAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _loadTurn(),
      future: future,
      token: token,
    );
  }

  Future<LoadResult<T>> _loadTurn() async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    final before = runtime.pulseCounter;
    final envelope = await slots.store.read(memoryId);
    if (runtime.closing) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    runtime.loaded = true;
    runtime.lastError = null;
    if (envelope == null) {
      return LoadResult<T>(restored: null, applied: false);
    }
    if (envelope.codec != slots.codec.name) {
      throw MemoryCorrupt(
          'stored codec ${envelope.codec} does not match ${slots.codec.name}');
    }
    final T restored;
    try {
      restored = slots.codec.decode(
        envelope.payload,
        fromVersion: envelope.codecVersion,
      );
    } catch (e) {
      throw MemoryCorrupt('cannot decode stored payload for $memoryId: $e');
    }
    // Adopt the baseline before hydration: even when the live value
    // wins, the store holds this row and every later write must count
    // from here.
    runtime.revision = envelope.revision;
    runtime.generation = envelope.generation;
    runtime.baselineKey = _payloadKey(envelope.payload);
    runtime.pendingGeneration = null;
    runtime.touched = false;
    final restoredAsT = restored as T?;
    if (runtime.pulseCounter != before) {
      return LoadResult<T>(restored: restoredAsT, applied: false);
    }
    var applied = false;
    if (slots.hydrate != null) {
      final accepted = await slots.hydrate!(restored);
      if (!accepted) {
        throw MemoryCorrupt(
            'hydrate refused the stored value of $memoryId');
      }
      applied = true;
    }
    final emitted = memoryLoaded<T>(
      source: this,
      value: restoredAsT,
      revision: envelope.revision,
    );
    runtime.lastEmitted = emitted;
    _emit(emitted);
    return LoadResult<T>(restored: restoredAsT, applied: applied);
  }

  // -- save / flush --

  void _saveAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _writeTurn(),
      future: future,
      token: token,
    );
  }

  /// One flush: read the live domain value, encode it, compare the
  /// canonical payload key against the baseline, and write when they
  /// differ.
  ///
  /// [allowCreate] permits a create on a cell with no baseline and no
  /// touched pulse — only `open(persistInitial: true)` uses it. A
  /// plain `save()` on a fresh cell is a no-op.
  Future<MemoryEnvelope?> _writeTurn({bool allowCreate = false}) async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    if (runtime.closed) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    if (runtime.saveSuspended) return null;
    final before = runtime.pulseCounter;
    final T? current;
    try {
      current = slots.read!();
    } catch (e) {
      _reportError(MemoryCorrupt('domain read failed for $memoryId: $e'));
      return null;
    }
    if (current == null && !slots.codec.acceptsNull) {
      _reportError(MemoryNotSerializable(
          'null is not serializable by ${slots.codec.name}'));
      return null;
    }
    final Object? encoded;
    try {
      encoded = _encodeValue(current);
    } on MemoryNotSerializable catch (e) {
      _reportError(e);
      return null;
    } catch (e) {
      _reportError(MemoryCorrupt('value cannot be encoded as $T: $e'));
      return null;
    }
    final key = _payloadKey(encoded);
    if (key == runtime.baselineKey) {
      runtime.touched = false;
      runtime.lastError = null;
      return null;
    }
    if (runtime.baselineKey == null && !runtime.touched && !allowCreate) {
      return null;
    }
    final generation = runtime.generation ??
        (runtime.pendingGeneration ??= _mintGeneration());
    final draft = MemoryDraft(
      id: memoryId,
      payload: encoded,
      codec: slots.codec.name,
      codecVersion: slots.codec.version,
      generation: generation,
      expiresAt: slots.ttl == null
          ? null
          : slots.clock.now().add(slots.ttl!),
    );
    final expected = runtime.revision == 0
        ? null
        : (revision: runtime.revision, generation: runtime.generation!);
    final epoch = runtime.writeEpoch;
    var attempt = 0;
    while (true) {
      if (runtime.writeEpoch != epoch) return null;
      try {
        final committed = await slots.store.write(
          draft,
          expected: expected,
        );
        if (runtime.writeEpoch != epoch) return null;
        _adoptCommitted(committed, key: key, before: before);
        return committed;
      } on MemoryConflict catch (conflict) {
        if (runtime.writeEpoch != epoch) return null;
        final handled = await _handleConflict(
          conflict,
          draft: draft,
          key: key,
          before: before,
          local: current,
        );
        if (handled == null) return null; // policy suspended the save
        if (handled is MemoryEnvelope) return handled;
        // The policy rebased and wants another attempt.
        continue;
      } on MemoryIoException catch (e) {
        if (runtime.writeEpoch != epoch) return null;
        if (e.retryable &&
            slots.policy.retry.attempts > 0 &&
            attempt < slots.policy.retry.attempts) {
          attempt++;
          await Future<void>.delayed(slots.policy.retry.interval);
          continue;
        }
        _reportError(e);
        _emit(memoryFailed<T>(
          source: this,
          value: current,
          revision: runtime.revision,
        ));
        Error.throwWithStackTrace(e, StackTrace.current);
      }
    }
  }

  /// Commits [envelope] as the new baseline and emits `stored`.
  ///
  /// When the pulse counter moved while the write was in flight, the
  /// live value wins: the baseline is still adopted, no `stored` is
  /// emitted, and another flush is scheduled.
  void _adoptCommitted(
    MemoryEnvelope envelope, {
    required String key,
    required int before,
  }) {
    final runtime = _nucleus.runtime;
    runtime.revision = envelope.revision;
    runtime.generation = envelope.generation;
    runtime.baselineKey = key;
    runtime.pendingGeneration = null;
    runtime.lastError = null;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    final current = _nucleus.slots.read;
    if (runtime.pulseCounter == before) {
      runtime.touched = false;
      final emitted = memoryStored<T>(
        source: this,
        value: current != null ? current() : null,
        revision: envelope.revision,
      );
      runtime.lastEmitted = emitted;
      _emit(emitted);
    } else {
      _scheduleWrite();
    }
  }

  /// Routes a [MemoryConflict] through the conflict policy.
  ///
  /// Returns the committed envelope when the policy already resolved
  /// the race; `'retry'` when the baseline was rebased and the caller
  /// should attempt the write again; `null` when autosave is suspended
  /// (the `fail` policy, or a refused adopt).
  Future<Object?> _handleConflict(
    MemoryConflict conflict, {
    required MemoryDraft draft,
    required String key,
    required int before,
    required T? local,
  }) async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    final stored = conflict.stored;
    // Vanished row: a TTL-swept record is recreated once, never
    // resurrected forever.
    if (stored == null && runtime.revision > 0 && slots.ttl != null) {
      runtime.revision = 0;
      runtime.generation = null;
      runtime.baselineKey = null;
      runtime.pendingGeneration = null;
      return 'retry';
    }
    if (stored == null) {
      return _suspendConflict(conflict);
    }
    final policy = slots.onConflict;
    switch (policy) {
      case FailConflictPolicy():
        return _suspendConflict(conflict);
      case OverwriteConflictPolicy():
        runtime.revision = stored.revision;
        runtime.generation = stored.generation;
        runtime.baselineKey = _payloadKey(stored.payload);
        runtime.pendingGeneration = null;
        runtime.conflict = null;
        runtime.saveSuspended = false;
        return 'retry';
      case AdoptConflictPolicy():
        return _adoptRemote(stored, before: before, local: local);
      case MergeConflictPolicy(:final merge):
        final T remote;
        try {
          remote = slots.codec.decode(
            stored.payload,
            fromVersion: stored.codecVersion,
          );
        } catch (e) {
          _reportError(
              MemoryCorrupt('cannot decode the stored row of $memoryId: $e'));
          return _suspendConflict(conflict);
        }
        final Object? merged;
        try {
          merged = merge(local, remote);
        } catch (e) {
          _reportError(MemoryCorrupt('merge failed for $memoryId: $e'));
          return _suspendConflict(conflict);
        }
        final accepted = await slots.hydrate!(merged as T);
        if (!accepted) {
          _reportError(
              MemoryCorrupt('hydrate refused the merged value of $memoryId'));
          return _suspendConflict(conflict);
        }
        runtime.revision = stored.revision;
        runtime.generation = stored.generation;
        runtime.baselineKey = _payloadKey(stored.payload);
        runtime.conflict = null;
        runtime.saveSuspended = false;
        return 'retry';
    }
  }

  /// Suspends autosave, reports the conflict, and completes the
  /// caller with the [MemoryConflict].
  Future<Object?> _suspendConflict(MemoryConflict conflict) {
    final runtime = _nucleus.runtime;
    runtime.conflict = conflict.stored;
    runtime.saveSuspended = true;
    _reportError(conflict);
    final local = _nucleus.slots.read != null
        ? _nucleus.slots.read!()
        : null;
    _emit(memoryConflicted<T>(
      source: this,
      value: local,
      revision: runtime.revision,
    ));
    return Future<Object?>.error(conflict);
  }

  /// Decodes the stored row, hydrates the domain with it, and adopts
  /// the stored baseline (the adopt conflict policy and
  /// `resolve(takeRemote:)`).
  Future<Object?> _adoptRemote(
    MemoryEnvelope stored, {
    required int before,
    required T? local,
  }) async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    final T remote;
    try {
      remote = slots.codec.decode(
        stored.payload,
        fromVersion: stored.codecVersion,
      );
    } catch (e) {
      _reportError(
          MemoryCorrupt('cannot decode the stored row of $memoryId: $e'));
      return _suspendConflict(MemoryConflict(expected: null, stored: stored));
    }
    final accepted = await slots.hydrate!(remote);
    if (!accepted) {
      _reportError(
          MemoryCorrupt('hydrate refused the stored value of $memoryId'));
      return _suspendConflict(MemoryConflict(expected: null, stored: stored));
    }
    runtime.revision = stored.revision;
    runtime.generation = stored.generation;
    runtime.baselineKey = _payloadKey(stored.payload);
    runtime.pendingGeneration = null;
    runtime.touched = false;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    runtime.lastError = null;
    _emit(memoryResolved<T>(
      source: this,
      value: remote,
      revision: stored.revision,
    ));
    if (runtime.pulseCounter != before) {
      _scheduleWrite();
    }
    return null;
  }

  // -- resolve --

  void _resolveAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _resolveTurn(command.resolution!),
      future: future,
      token: token,
    );
  }

  Future<void> _resolveTurn(MemoryResolution resolution) async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    final stored = runtime.conflict;
    if (stored == null) return;
    switch (resolution) {
      case KeepLocalResolution():
        runtime.conflict = null;
        runtime.saveSuspended = false;
        await _writeTurn();
      case TakeRemoteResolution():
        await _adoptRemote(
          stored,
          before: runtime.pulseCounter,
          local: slots.read != null ? slots.read!() : null,
        );
      case MergeResolution(:final merge):
        final T? local =
            slots.read != null ? slots.read!() : null;
        final T remote;
        try {
          remote = slots.codec.decode(
            stored.payload,
            fromVersion: stored.codecVersion,
          );
        } catch (e) {
          throw MemoryCorrupt(
              'cannot decode the stored row of $memoryId: $e');
        }
        final Object? merged;
        try {
          merged = merge(local, remote);
        } catch (e) {
          throw MemoryCorrupt('merge failed for $memoryId: $e');
        }
        final accepted = await slots.hydrate!(merged as T);
        if (!accepted) {
          throw MemoryCorrupt('hydrate refused the merged value of $memoryId');
        }
        runtime.conflict = null;
        runtime.saveSuspended = false;
        await _writeTurn();
    }
  }

  // -- attach / detach --

  void _attachAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _attachTurn(command.source!, command.project),
      future: future,
      token: token,
    );
  }

  Future<void> _attachTurn(
    Cell upstream,
    T? Function(Pulse pulse)? project,
  ) async {
    final runtime = _nucleus.runtime;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    if (runtime.attached) {
      throw StateError('MemoryCell $memoryId is already attached');
    }
    final token = Object();
    runtime.attachToken = token;
    final project_ = project ?? _nucleus.slots.project ?? _defaultProject;
    final observer = Cell.observe<Pulse<dynamic>>(
      source: upstream,
      effect: (pulse) {
        if (!identical(runtime.attachToken, token)) return;
        final adopted = _adopt(pulse, project_);
        if (adopted != null) _emit(adopted);
      },
    );
    runtime.observer = observer;
    runtime.attached = true;
  }

  void _detachAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _detachTurn(),
      future: future,
      token: token,
    );
  }

  Future<void> _detachTurn() async {
    final runtime = _nucleus.runtime;
    runtime.attachToken = null;
    final observer = runtime.observer;
    runtime.observer = null;
    runtime.attached = false;
    if (observer != null) {
      try {
        observer.stop();
      } catch (_) {
        // An already-stopped observer is fine; the wiring is gone
        // either way.
      }
    }
  }

  // -- unload / close / remove --

  void _unloadAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _unloadTurn(),
      future: future,
      token: token,
    );
  }

  Future<void> _unloadTurn() async {
    final runtime = _nucleus.runtime;
    if (runtime.closed) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    if (runtime.closing) return;
    runtime.closing = true;
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    try {
      if (runtime.loaded && runtime.touched) {
        await _writeTurn();
      }
    } catch (e) {
      runtime.flushError = e;
    }
    await _detachTurn();
    runtime.loaded = false;
    _emit(memoryUnloaded<T>(
      source: this,
      value: runtime.lastEmitted?.payload,
      revision: runtime.revision,
    ));
    runtime.closed = true;
    final flushError = runtime.flushError;
    if (flushError != null) {
      Error.throwWithStackTrace(flushError, StackTrace.current);
    }
  }

  void _closeAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _closeTurn(),
      future: future,
      token: token,
    );
  }

  Future<void> _closeTurn() async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    if (runtime.closed && runtime.storeReleased) return;
    runtime.closing = true;
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    try {
      if (!runtime.closed && runtime.loaded && runtime.touched) {
        await _writeTurn();
      }
    } catch (e) {
      runtime.flushError ??= e;
    }
    await _detachTurn();
    runtime.closed = true;
    if (slots.ownsStore) {
      await slots.store.close();
    }
    await runtime.releaseStore();
    final flushError = runtime.flushError;
    if (flushError != null) {
      runtime.flushError = null;
      Error.throwWithStackTrace(flushError, StackTrace.current);
    }
  }

  void _removeAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as MemoryCommand<T>;
    _enqueue(
      command: command,
      turn: () async => _removeTurn(
        detach: command.detach,
        ifVersion: command.ifVersion,
      ),
      future: future,
      token: token,
    );
  }

  Future<void> _removeTurn({
    required bool detach,
    MemoryVersion? ifVersion,
  }) async {
    final runtime = _nucleus.runtime;
    final slots = _nucleus.slots;
    if (runtime.closed) {
      throw StateError('MemoryCell $memoryId is closed');
    }
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    if (detach) await _detachTurn();
    final guard = ifVersion ??
        (runtime.revision > 0
            ? (revision: runtime.revision, generation: runtime.generation!)
            : null);
    await slots.store.remove(memoryId, ifVersion: guard);
    runtime.revision = 0;
    runtime.generation = null;
    runtime.baselineKey = null;
    runtime.pendingGeneration = null;
    runtime.touched = false;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    runtime.lastError = null;
    _emit(memoryRemoved<T>(
      source: this,
      value: runtime.lastEmitted?.payload,
    ));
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
    synapses.call(pulse);
    final root = _rootCell;
    if (!identical(this, root)) root.synapses.call(pulse);
  }

  void _reportError(Object error) {
    final runtime = _nucleus.runtime;
    runtime.lastError = error;
    if (!runtime.errors.isClosed) runtime.errors.add(error);
  }

}
