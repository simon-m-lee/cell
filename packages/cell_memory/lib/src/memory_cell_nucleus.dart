// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The immutable per-open configuration of a [MemoryCell], plus the single
/// mutable holder.
///
/// Dart records are immutable and the nucleus record is `final`, so
/// mutable state cannot be a record field. [MemoryCellSlots] mirrors
/// [ValueNucleus]'s `others: (value: Box<V>())` split: the immutable
/// constructor arguments stay record fields, while the one [MemoryRuntime]
/// they point at holds everything that moves.
///
/// ### Non-obvious
/// - **A [MemoryCellNucleus.clone] or [MemoryCellNucleus.evolve] has no
///   local slots.** The getter walks the principal chain to the original,
///   so two opens never share one runtime, but a deputy always does.
/// - **The record shape is a compile-time contract.** Adding a field
///   changes the record type; every construction site must be updated.
typedef MemoryCellSlots<T> = ({
  String memoryId,
  MemoryStore store,
  MemoryCodec<T> codec,
  MemoryWritePolicy policy,
  MemoryScheduler scheduler,
  MemoryClock clock,
  Cell source,
  T? Function()? read,
  FutureOr<bool> Function(T value)? hydrate,
  T? Function(Pulse pulse)? project,
  MemoryConflictPolicy onConflict,
  Duration? ttl,
  bool ownsStore,
  MemoryRuntime<T> runtime,
  Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>> catalog,
});

/// The one mutable holder of a [MemoryCell]'s durability state.
///
/// One instance per [MemoryCell.open]. A [MemoryCellNucleus.clone] or
/// [MemoryCellNucleus.evolve] has no local runtime: it walks the
/// principal chain to this holder, so two opens never share one and a
/// deputy always does.
///
/// ### How it works
/// 1. **Baseline** — [revision], [generation], [baselineKey]: the row
///    the runtime believes is stored. Dirtiness compares the current
///    encoded payload key against [baselineKey].
/// 2. **Live-value markers** — [pulseCounter], [touched]: a pulse
///    increments the counter and sets touched; a flush that writes the
///    current value clears touched.
/// 3. **Conflict** — [conflict], [saveSuspended]: the held stored row
///    while conflicted, and the autosave latch.
/// 4. **Lifecycle** — [closed], [closing], [storeReleased],
///    [flushError], [lastError], [loaded], [attached].
/// 5. **Serialisation** — [mailbox]: the single FIFO queue every
///    durability command runs on; created here and never replaced.
/// 6. **Write scheduling** — the scheduler handles and the in-flight
///    write future for the immediate/debounced flush loop.
///
/// ### Non-obvious
/// - **The mailbox is created in the constructor, not lazily.** A
///   getter that did `??=` would build a new queue on every read and
///   serialise nothing.
/// - **`revision` advances only when a write succeeds**, never when a
///   pulse is accepted.
/// - **`pendingGeneration` survives a retryable failure.** A create
///   that may have landed must resend the same generation; re-minting
///   would conflict with the row it actually wrote.
class MemoryRuntime<T> {
  /// Creates the holder; every queue starts already-complete.
  MemoryRuntime();

  /// The revision of the stored baseline; 0 before the first write.
  int revision = 0;

  /// The generation of the stored baseline; null before the first
  /// create is attempted.
  String? generation;

  /// The canonical payload key of the stored baseline.
  String? baselineKey;

  /// Minted for a create that has not landed yet; kept across a
  /// retryable failure so a retry resends the same generation.
  String? pendingGeneration;

  /// Counts accepted pulses; captured around reads, compared after.
  int pulseCounter = 0;

  /// Whether a pulse arrived since the last flush decision.
  bool touched = false;

  /// The stored row held while conflicted, when known.
  MemoryEnvelope? conflict;

  /// Autosave latch: a `fail` conflict suspends scheduled writes until
  /// [MemoryCell.resolve] lands.
  bool saveSuspended = false;

  /// Whether the cell has been closed by `unload` or `close`.
  bool closed = false;

  /// Latched synchronously by `unload` / `close` before either returns.
  bool closing = false;

  /// Whether `close` has asked an owned store to close.
  bool storeReleased = false;

  /// The flush error held between the flush completing and the caller
  /// observing it.
  Object? flushError;

  /// The last failed write or ingress encoding; null after success.
  Object? lastError;

  /// Whether a load has finished (hit or miss).
  bool loaded = false;

  /// Whether an upstream observer is installed.
  bool attached = false;

  /// The current `attach` observer handle; cleared by `detach`.
  EgressHandle? observer;

  /// Token for the current `attach`; cleared by `detach`.
  Object? attachToken;

  /// Fenced in `remove` / `unload` / `close` so a late write never
  /// lands.
  int writeEpoch = 0;

  /// Broadcast stream of write failures and ingress encoding failures.
  final StreamController<Object> errors = StreamController<Object>.broadcast();

  /// The single FIFO mailbox every durability command runs on.
  Future<void> mailbox = Future<void>.value();

  /// The debounce timer handle, when a debounced write is pending.
  MemoryTimerHandle? debounce;

  /// The maxWait timer handle, when a debounced write is pending.
  MemoryTimerHandle? maxWait;

  /// The write currently in flight, when one is.
  Future<void>? writeFuture;

  /// The last pulse this cell emitted, for echo suppression.
  MemoryPulse<T>? lastEmitted;

  /// Releases the owned store once and closes the error stream.
  Future<void> releaseStore() async {
    if (storeReleased) return;
    storeReleased = true;
    if (!errors.isClosed) await errors.close();
  }
}

/// The [Nucleus] blueprint of a [MemoryCell].
///
/// Constructed like [ValueNucleus]: the immutable slots live in the
/// `others` overflow slot and are inherited by walking [principal].
/// [clone] and [evolve] allocate no runtime — [runtime] resolves through
/// the principal chain, which is what the deputy pattern needs.
///
/// ### Non-obvious
/// - **[synapses] is materialized once, on first access.**
/// - **A [clone] and an [evolve] both omit local `others`.** This is
///   what makes the principal walk work.
/// - **`forceLock` defaults to `true`**: concurrent writes are
///   serialised per cell.
/// - **A nucleus `bind` is the upstream cell, not the durability
///   binding** — that is [MemoryCell.attach].
class MemoryCellNucleus<T> extends NucleusBase {
  MemoryCellNucleus._(super.record) : super.fromRecord();

  /// Creates the blueprint of one opened memory cell.
  ///
  /// The defaults mirror what [MemoryCell.open] passes to [CellBase]:
  /// `forceLock: true`, [Context.system], [TestCell.allowAll], no
  /// `bind`, and no [EphemeralPolicy].
  MemoryCellNucleus({
    required MemoryCellSlots<T> slots,
    Cell? bind,
    Context context = Context.system,
    Receptor receptor = Receptor.passThrough,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
    EphemeralPolicy? ephemeralPolicy,
    Record? user,
    bool forceLock = true,
  }) : this._(((
  local: NucleusBase.mask(
    bind: bind,
    context: context,
    receptor: receptor,
    testRule: testRule,
    synapses: synapses,
    ephemeralPolicy: ephemeralPolicy,
    user: user,
    forceLock: forceLock,
    others: (slots: slots),
  ),
  )));

  /// Default-enabled records store the [Synapses.enabled] flyweight; the
  /// real set is materialized once on first access.
  @override
  late final Synapses synapses = _resolveSynapses();

  Synapses _resolveSynapses() {
    final stored =
    get<Synapses>(() => record.local.synapses, orElse: Synapses.disabled);
    if (stored != Synapses.enabled) return stored;
    return Synapses();
  }

  /// The mutable holder; walks to [principal] on a clone or evolve.
  MemoryRuntime<T> get runtime => get<MemoryRuntime<T>>(
        () => record.local.others.slots.runtime,
    fallback: () => principal!.runtime,
  );

  /// The immutable per-open configuration; walks to [principal].
  MemoryCellSlots<T> get slots => get<MemoryCellSlots<T>>(
        () => record.local.others.slots,
    fallback: () => principal!.slots,
  );

  @override
  MemoryCellNucleus<T>? get principal =>
      super.principal as MemoryCellNucleus<T>?;

  /// A peer blueprint sharing this nucleus's runtime.
  ///
  /// No local `others` — a local `others` would allocate a second
  /// runtime, which is exactly what a peer must not do.
  @override
  MemoryCellNucleus<T> get clone {
    final handle = inheritable;
    return MemoryCellNucleus<T>._(((
    local: NucleusBase.mask(
      bind: handle.bind,
      context: handle.context,
      receptor: handle.receptor.clone,
      testRule: handle.testRule,
      ephemeralPolicy: handle.ephemeralPolicy,
      synapses:
      synapses != Synapses.disabled ? Synapses() : Synapses.disabled,
      user: user,
      forceLock: lock != null,
    ),
    principal: this,
    )));
  }

  /// A derivative blueprint sharing [principal]'s runtime and slots.
  ///
  /// Same shape as [ValueNucleus.evolve]. `synapses` defaults to
  /// enabled so the derivative keeps a working egress registry.
  /// [slots] is normally omitted (the derivative walks to the
  /// principal's slots); [MemoryCell.fromNucleus] passes a full record
  /// when a surface must carry its own instruction catalog (see
  /// [MemoryCell.fromNucleus]).
  MemoryCellNucleus.evolve({
    Cell? bind,
    Context? context,
    Receptor? receptor,
    TestCell? testRule,
    Synapses? synapses,
    EphemeralPolicy? ephemeralPolicy,
    Record? user,
    MemoryCellSlots<T>? slots,
    MemoryCellNucleus<T>? overrideNucleus,
    required MemoryCellNucleus<T> principal,
  }) : this._(((
  local: overrideNucleus?.record.local ??
      NucleusBase.mask(
        bind: bind,
        context: context,
        receptor: receptor,
        testRule: testRule,
        synapses: synapses ?? Synapses.enabled,
        user: user,
        ephemeralPolicy: ephemeralPolicy,
        others: slots == null ? null : (slots: slots),
      ),
  principal: principal,
  )));
}
