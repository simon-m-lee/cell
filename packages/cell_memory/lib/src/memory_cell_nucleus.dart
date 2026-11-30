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
/// ### When to use
/// Read [MemoryCellSlots] when inspecting a [MemoryCellNucleus] — its
/// public accessors [MemoryCellNucleus.slots] and
/// [MemoryCellNucleus.runtime] expose these fields. Do not construct one
/// directly; [MemoryCellNucleus]'s constructor builds it from the
/// [MemoryCell.open] parameters.
///
/// ### How it works
/// Six immutable fields captured at open time:
/// 1. **[memoryId]** — the stable memory id (see [MemoryIdGrammar]).
/// 2. **[store]** — the durable backend.
/// 3. **[codec]** — the value codec.
/// 4. **[policy]** — the write-through configuration.
/// 5. **[scheduler]** — the debounce scheduler.
/// 6. **[ownsStore]** — whether [MemoryCell.close] closes [store].
///
/// The seventh field, **[runtime]**, is the single mutable holder — every
/// value that changes after open lives inside it, never on this record.
/// That split is what keeps the nucleus record immutable while the cell's
/// state still evolves.
///
/// ### Non-obvious
/// - **A [clone] or [evolve] of the nucleus has no local slots.** The
///   getter on [MemoryCellNucleus] walks the principal chain to the
///   original, so two opens never share one runtime, but a deputy always
///   does.
/// - **The record shape is a compile-time contract.** Adding a field
///   changes the record type; every construction site must be updated.
///   Nothing outside this library constructs one, so the blast radius is
///   contained.
///
/// ### See also
/// - [MemoryCellNucleus] — the blueprint that carries a slots record.
/// - [MemoryRuntime] — the single mutable holder inside a slots record.
/// - [MemoryCell.open] — where the slots fields are supplied.
typedef MemoryCellSlots<T> = ({
String memoryId,
MemoryStore store,
MemoryCodec<T> codec,
MemoryWritePolicy policy,
MemoryScheduler scheduler,
bool ownsStore,
MemoryRuntime<T> runtime,
});

/// The one mutable holder of a [MemoryCell]'s durability state.
///
/// One instance per [MemoryCell.open]. The three serialisation chains —
/// turns, writes, and ingress validations — are created here, in the
/// constructor, so the cell has exactly one queue per concern and those
/// queues are shared across the deputy chain. A [MemoryCellNucleus.clone]
/// or [MemoryCellNucleus.evolve] has no local runtime: it walks the
/// principal chain to this holder, so two opens never share one and a
/// deputy always does.
///
/// ### When to use
/// Read [MemoryRuntime] when inspecting or debugging a [MemoryCell]'s
/// internal state, or when extending the memory cell with a new durability
/// operation that needs to participate in the existing serialisation
/// chains. Application code interacts with [MemoryCell]'s public getters
/// ([MemoryCell.value], [MemoryCell.dirty], [MemoryCell.lastError],
/// [MemoryCell.loaded], [MemoryCell.closed]), not with a runtime directly.
///
/// ### How it works
/// Every field on a [MemoryRuntime] belongs to one of four categories:
/// 1. **Committed value state** — [value], [storedRevision],
///    [storedPayload], [generation], [pendingGeneration], [dirty],
///    [loaded].
/// 2. **Lifecycle flags** — [closed], [closing], [storeReleased],
///    [flushError], [lastError].
/// 3. **Concurrency fences** — [commitGeneration], [writeEpoch] guard
///    against a stale write landing after a newer commit, a remove, an
///    unload, or a close.
/// 4. **Serialisation chains** — [turnChain], [writeChain],
///    [ingressChain] serialise the three concurrent paths. Created in the
///    constructor and never replaced, so a queued operation cannot be
///    silently dropped by a later assign.
///
/// The [errors] stream and the [observer]/[attachToken] pair belong to
/// the cell's egress path: the first is what [MemoryCell.errors] exposes,
/// the second is what [MemoryCell.attach]/[MemoryCell.detach] manipulate.
///
/// ### Non-obvious
/// - **The chains are created in the constructor, not lazily.** A getter
///   that did `??=` would build a new queue on every read before the
///   first turn ran and would serialise nothing. The invariant is that
///   each chain field is one future, forever — every turn appends to it.
/// - **`commitGeneration` is not the store's `revision`.** It advances on
///   every accepted pulse, before a write is scheduled. A write captures
///   it at start and compares it at settle to detect "a newer value
///   arrived while the store was being written". The store's `revision`
///   advances only when a write succeeds.
/// - **`writeEpoch` is not `commitGeneration`.** `commitGeneration` detects
///   staleness within one logical cell lifetime. `writeEpoch` fences the
///   store itself: `remove` / `unload` / `close` advance it, and any write
///   that queued before that advancement is discarded when it runs, so it
///   cannot resurrect a record that was just deleted or overwrite one that
///   was just unloaded.
/// - **`generation` and `pendingGeneration` are not interchangeable.**
///   `generation` is the generation the store confirmed on the last
///   successful write. `pendingGeneration` is minted for a create that has
///   not landed yet and must survive an `IoException` or a
///   `MemoryNotSerializable` so a retry resends the same generation. A
///   retry that re-minted a generation would conflict with the row it
///   actually wrote.
/// - **`lastEmitted` exists only for echo suppression.** A pulse identical
///   to the last emission is dropped on ingress; a `MemoryPulse` whose
///   `source` is this cell is also dropped, which catches a relay that
///   derived a pulse with `withStep`/`evolve` and changed its identity.
///
/// ### See also
/// - [MemoryCellSlots] — the immutable record that holds this runtime.
/// - [MemoryCellNucleus] — the blueprint that exposes it through
///   [MemoryCellNucleus.runtime].
/// - [MemoryCell] — the cell whose durability state this runtime holds.
/// - [MemoryPulse] — the signal this runtime's [lastEmitted] and
///   [errors] fields feed.
///
/// ### AI Agent Guide
/// **Layer:** Memory — the mutable state of one open. Not a Cell, not a
/// Flow, not a Tissue book.
/// **When to use:** inspecting a [MemoryCell]'s internal state during
/// debugging, or extending the memory cell with a new durability
/// operation.
/// **When NOT to use:** application code — a caller reads [MemoryCell]'s
/// public getters ([MemoryCell.value], [MemoryCell.dirty],
/// [MemoryCell.lastError], [MemoryCell.loaded], [MemoryCell.closed]),
/// never a runtime directly.
/// **Live signature:** `class MemoryRuntime<T>` — pinned at
/// `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryCellSlots] (the immutable record that
/// holds it) or [MemoryCell] (the Cell wrapper). [MemoryRuntime] is the
/// state; [MemoryCellSlots] is where it lives; [MemoryCell] is what a
/// caller sees.
/// **Guide:** see the memory HowTo for "the two-queue runtime".
/// **Cross-layer:** none — memory-internal. A Cell or Flow never sees a
/// runtime.
class MemoryRuntime<T> {
  /// Creates the holder and seeds [value] with the cell's initial value.
  ///
  /// The three serialisation chains are initialised to already-complete
  /// futures here; every subsequent operation appends to them.
  MemoryRuntime(T? initial) : value = initial;

  /// The committed in-process value.
  ///
  /// `null` before the first load and after [MemoryCell.unload]. After an
  /// unload, read [MemoryCell.loaded] before trusting this: the durable
  /// record, not the in-memory value, is the retained copy.
  T? value;

  /// The revision of the last successful store write.
  ///
  /// 0 when nothing has been stored. Advances only when a write succeeds,
  /// not when an ingress pulse is accepted.
  int storedRevision = 0;

  /// The encoded payload last known to be stored.
  ///
  /// Kept so that the dirty check can compare the current encoded value
  /// against the last successfully written payload without a round-trip to
  /// the store.
  Object? storedPayload;

  /// The last generation known to be stored.
  ///
  /// Null until a load hits or the first create is attempted. Once set, it
  /// is copied onto every later revision; a create after a delete mints a
  /// new one.
  String? generation;

  /// Minted for a create that has not landed yet.
  ///
  /// Cleared on success, on remove, and on a real conflict. Kept across an
  /// [MemoryIoException] and a [MemoryNotSerializable] so a retry of a
  /// create that might have landed sends the same generation.
  String? pendingGeneration;

  /// Whether a load has finished (hit or miss).
  ///
  /// `false` before the first load and after [MemoryCell.unload].
  bool loaded = false;

  /// Whether a newer in-memory value is still unwritten.
  ///
  /// This is the only way a caller can see that [MemoryCell.save] persisted
  /// an older value and left a newer one pending. Decided by the codec's
  /// encoded payload, not by [T.==].
  bool dirty = false;

  /// Whether the cell has been closed by `unload` or `close`.
  bool closed = false;

  /// Latched synchronously by `unload` / `close` before either returns.
  ///
  /// Ingress and scheduling stop immediately; the flush owns the last
  /// write.
  bool closing = false;

  /// Whether `close` has asked an owned store to close.
  ///
  /// Ensures the store is closed exactly once even when the cell was
  /// already unloaded and even when the flush threw.
  bool storeReleased = false;

  /// The flush error held between the flush completing and the caller
  /// observing it.
  ///
  /// Held here so [MemoryCell.close] after a failed [MemoryCell.unload]
  /// still releases the store without replacing the caller's original
  /// error.
  Object? flushError;

  /// The last failed write or failed ingress encoding.
  ///
  /// `null` after a success. Exposed publicly via [MemoryCell.lastError].
  Object? lastError;

  /// Advances on every accepted commit; used to detect stale writes.
  ///
  /// Not the store's revision — see the class-level docs.
  int commitGeneration = 0;

  /// Fenced in `remove` / `unload` / `close` so a late write never lands.
  ///
  /// Not the commit generation — see the class-level docs.
  int writeEpoch = 0;

  /// The last pulse this cell emitted, for echo suppression.
  MemoryPulse<T>? lastEmitted;

  /// The current `attach` observer handle; cleared by `detach`.
  EgressHandle? observer;

  /// Token for the current `attach`; cleared by `detach`.
  ///
  /// An async validation in flight must not adopt after the observer is
  /// gone; comparing this token at adoption time is what prevents it.
  Object? attachToken;

  /// Whether an accepted pulse from the attached upstream calls
  /// [MemoryCell.save].
  ///
  /// Set for the current [MemoryCell.attach] wiring. [remember] turns it
  /// on unless `skipSaveOnUpdate` is true. [MemoryCell.detach] clears it.
  /// The policy schedule still runs either way; this flag adds the
  /// explicit save.
  bool saveOnUpdate = false;

  /// Broadcast stream of write failures and ingress encoding failures.
  ///
  /// Exposed publicly via [MemoryCell.errors]. Neither failure rolls back
  /// [value] — the in-memory value stays, and the error is reported here.
  final StreamController<Object> errors = StreamController<Object>.broadcast();

  /// Serialises turns (load, save, unload, attach, detach, close, remove).
  ///
  /// One chain per runtime; created here and never replaced, so a queued
  /// turn cannot be silently dropped by a later assign.
  Future<void> turnChain = Future<void>.value();

  /// Serialises store writes.
  ///
  /// Separate from [turnChain] so a slow write does not block a `save` or
  /// `load` that is not waiting for it.
  Future<void> writeChain = Future<void>.value();

  /// Serialises asynchronous ingress validations in arrival order.
  ///
  /// A synchronous validator adopts inline (delivery stays synchronous); an
  /// asynchronous one is queued here so pulses are adopted in arrival
  /// order, never completion order.
  Future<void> ingressChain = Future<void>.value();

  // ── snapshot-era state (the rebuild's mailbox shape) ─────────────────

  /// The canonical payload key of the stored baseline.
  ///
  /// Dirtiness is decided by comparing the current encoded payload's
  /// key against this one — the codec, never `T.==`.
  String? baselineKey;

  /// Counts accepted pulses.
  ///
  /// Captured before a flush or load reads the store, and compared
  /// after: a counter that moved means the live value wins.
  int pulseCounter = 0;

  /// Whether a pulse arrived since the last flush decision.
  ///
  /// A pulse sets it; a flush that writes the current domain value
  /// clears it.
  bool touched = false;

  /// The stored row held while the cell is conflicted, when known.
  MemoryEnvelope? conflict;

  /// The single FIFO mailbox every durability command runs on.
  ///
  /// One chain per runtime, created here and never replaced.
  Future<void> mailbox = Future<void>.value();
}

/// The [Nucleus] blueprint of a [MemoryCell].
///
/// Constructed like [ValueNucleus]: the immutable slots live in the `others`
/// overflow slot and are inherited by walking [principal]. [clone] and
/// [evolve] allocate no runtime — [runtime] resolves through the principal
/// chain, which is what the deputy pattern needs.
///
/// ### When to use
/// Read [MemoryCellNucleus] when inspecting a [MemoryCell]'s underlying
/// blueprint, or when extending the memory cell with a new blueprint
/// variant (a `clone` used by a deputy, an `evolve` used by a derived
/// read-only view). Application code opens a [MemoryCell]; it does not
/// construct a nucleus.
///
/// ### How it works
/// 1. **[MemoryCellNucleus]** — the primary constructor takes a
///    [MemoryCellSlots] record and the usual nucleus parameters (`bind`,
///    `context`, `receptor`, `testRule`, `synapses`, `ephemeralPolicy`,
///    `user`, `forceLock`). It folds them into the nucleus record, with
///    the slots in the `others` overflow slot.
/// 2. **[runtime]** and **[slots]** — both resolve through the principal
///    chain. On a primary nucleus the local record holds them; on a clone
///    or evolve the local record has no `others`, so the getter walks to
///    [principal] and returns *that* nucleus's runtime and slots. Two
///    opens therefore never share a runtime, but a deputy always does.
/// 3. **[clone]** — allocates a peer blueprint with a fresh local record,
///    a cloned receptor, and a real [synapses] registry unless the
///    principal was disabled. No local `others`, deliberately — a local
///    `others` would allocate a second runtime, which is exactly what a
///    peer must not do.
/// 4. **[evolve]** — the named constructor. Same shape as
///    [ValueNucleus.evolve]: a derivative blueprint sharing [principal]'s
///    runtime and slots. `synapses` defaults to the enabled flyweight so
///    the derivative keeps a working egress registry instead of falling
///    through the mask to [Synapses.disabled].
///
/// ### Non-obvious
/// - **[synapses] is materialized once, on first access.** The stored
///   value is the [Synapses.enabled] flyweight by default; the real
///   [Synapses] instance is created the first time the getter is read and
///   cached. Repeated reads return the same registry — a fresh one per
///   read would silently drop every observer that was linked before.
/// - **A [clone] and an [evolve] both omit local `others`.** This is what
///   makes the principal walk work: without it, the getter would find a
///   local (empty) slots record and return that instead of the principal's.
/// - **`forceLock` defaults to `true` on the primary constructor.** A
///   [MemoryCell] is created with its own lock so that concurrent writes
///   are serialised per cell; the default is intentionally different from
///   the general-purpose [Cell] factory's `false`.
/// - **Do not change the primary constructor's defaults.** They mirror what
///   [MemoryCell.open] passes to [CellBase] today. The framework may rely
///   on them; changing one here would change the open behaviour of every
///   existing cell.
/// - **A `bind` here is the upstream cell, not the durability binding.**
///   The upstream the memory cell *persists* is installed by
///   [MemoryCell.attach], not by the nucleus `bind`. A nucleus `bind` is a
///   secondary upstream; most memory cells do not need one.
///
/// ### See also
/// - [MemoryCellSlots] — the immutable record this nucleus carries.
/// - [MemoryRuntime] — the single mutable holder that record points at.
/// - [ValueNucleus] — the state-cell analogue this blueprint follows.
/// - [MemoryCell.open] — where a nucleus is created and activated.
///
/// ### AI Agent Guide
/// **Layer:** Memory — the blueprint of a [MemoryCell]. Not a Cell, not a
/// Flow, not a Tissue book.
/// **When to use:** inspecting a [MemoryCell]'s underlying blueprint, or
/// extending the memory cell with a new blueprint variant (a `clone` used
/// by a deputy, an `evolve` used by a derived read-only view).
/// **When NOT to use:** application code — a caller opens a [MemoryCell];
/// the nucleus is internal to the open path.
/// **Live signature:** `class MemoryCellNucleus<T> extends NucleusBase` —
/// pinned at `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryCellSlots] (the immutable record the
/// nucleus carries) or [MemoryRuntime] (the mutable state that record
/// points at). [MemoryCellNucleus] is the blueprint; [MemoryCellSlots] is
/// its immutable configuration; [MemoryRuntime] is its mutable state.
/// **Guide:** see the memory HowTo for "the two-holds split".
/// **Cross-layer:** none — memory-internal. A Cell or Flow never sees a
/// [MemoryCellNucleus] directly.
class MemoryCellNucleus<T> extends NucleusBase {
  MemoryCellNucleus._(super.record) : super.fromRecord();

  /// Creates the blueprint of one opened memory cell.
  ///
  /// The defaults mirror what [MemoryCell.open] passes to [CellBase] today:
  /// `forceLock: true`, [Context.system], [TestCell.allowAll], no `bind`,
  /// and no [EphemeralPolicy]. Do not change them here — a change to one
  /// of these defaults changes the open behaviour of every existing
  /// memory cell.
  ///
  /// ### Parameters:
  /// * [slots]: The immutable per-open configuration. Required. Carries
  ///   the [MemoryCellSlots] record that becomes the nucleus's `others`
  ///   overflow slot.
  /// * [bind]: An optional secondary upstream cell. Defaults to `null`.
  ///   This is *not* the durability binding — that is
  ///   [MemoryCell.attach].
  /// * [context]: The [Context] the cell runs under. Defaults to
  ///   [Context.system].
  /// * [receptor]: The transformation pipeline. Defaults to
  ///   [Receptor.passThrough].
  /// * [testRule]: The integrity gate. Defaults to [TestCell.allowAll].
  /// * [synapses]: The egress network. Defaults to [Synapses.enabled].
  /// * [ephemeralPolicy]: The lifecycle policy. Defaults to `null`
  ///   (infinite life).
  /// * [user]: Optional free-form user metadata on the nucleus. Defaults
  ///   to `null`.
  /// * [forceLock]: Whether to give the cell its own private lock.
  ///   Defaults to `true` for memory cells; see the class-level
  ///   non-obvious note.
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
  ///
  /// Copied from [ValueNucleus] so repeated reads never rebuild a
  /// registry — a fresh [Synapses] per read would silently drop every
  /// observer linked before the read.
  @override
  late final Synapses synapses = _resolveSynapses();

  Synapses _resolveSynapses() {
    final stored =
    get<Synapses>(() => record.local.synapses, orElse: Synapses.disabled);
    if (stored != Synapses.enabled) return stored;
    return Synapses();
  }

  /// The mutable holder.
  ///
  /// Walks to [principal] when the local record has no slots — the exact
  /// [ValueNucleus.state] split, with a runtime instead of a box. A clone
  /// or an evolve therefore returns its principal's runtime; a primary
  /// nucleus returns its own.
  MemoryRuntime<T> get runtime => get<MemoryRuntime<T>>(
        () => record.local.others.slots.runtime,
    fallback: () => principal!.runtime,
  );

  /// The immutable per-open configuration.
  ///
  /// Same principal walk as [runtime]: a clone or an evolve has no local
  /// slots, so the getter returns its principal's. The returned record is
  /// the one the principal was constructed with — a caller reading through
  /// a deputy sees the principal's configuration, which is the intended
  /// aliasing.
  MemoryCellSlots<T> get slots => get<MemoryCellSlots<T>>(
        () => record.local.others.slots,
    fallback: () => principal!.slots,
  );

  @override
  MemoryCellNucleus<T>? get principal =>
      super.principal as MemoryCellNucleus<T>?;

  /// A peer blueprint sharing this nucleus's runtime: new local record,
  /// cloned receptor, a real registry unless the principal is disabled, and
  /// no local `others` (a local `others` would allocate a second runtime).
  ///
  /// Follows [ValueNucleus.clone]. The returned nucleus walks the principal
  /// chain for [runtime] and [slots], so a deputy built from this clone
  /// shares the principal's durability state.
  ///
  /// ### Non-obvious
  /// - **A clone with a disabled principal stays disabled.** The
  ///   conditional on `synapses` preserves the principal's disabled state
  ///   rather than silently re-enabling egress.
  /// - **`forceLock` follows the principal's lock, not the primary
  ///   default.** A clone keeps the same atomic-isolation posture as its
  ///   principal.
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
  /// Same shape as [ValueNucleus.evolve] — a named constructor, not a
  /// method — and also omits `others`. `synapses` defaults to the enabled
  /// flyweight so the derivative keeps a working egress registry instead
  /// of falling through the mask to [Synapses.disabled].
  ///
  /// ### Parameters:
  /// * [bind]: An optional new upstream cell. `null` keeps the principal's
  ///   `bind`.
  /// * [context]: A new [Context]. `null` keeps the principal's `context`.
  /// * [receptor]: A new receptor. `null` keeps the principal's receptor.
  /// * [testRule]: A new integrity gate. `null` keeps the principal's.
  /// * [synapses]: A new egress configuration. `null` defaults to
  ///   [Synapses.enabled] (not the principal's `synapses`, because a
  ///   derivative should not silently inherit an egress registry it may
  ///   not intend to observe).
  /// * [ephemeralPolicy]: A new lifecycle policy. `null` keeps the
  ///   principal's.
  /// * [user]: New user metadata. `null` keeps the principal's.
  /// * [overrideNucleus]: A complete overriding nucleus. When supplied,
  ///   the caller's other parameters are ignored and the supplied
  ///   nucleus's local record is used verbatim.
  /// * [principal]: The nucleus this one derives from. Required. Its
  ///   [runtime] and [slots] are the ones this derivative resolves to.
  ///
  /// ### Non-obvious
  /// - **The derivative has no local `runtime` or `slots`.** Both getters
  ///   walk to [principal]. A new value written through the derivative is
  ///   the principal's value.
  /// - **`overrideNucleus` is all-or-nothing.** When supplied, the other
  ///   parameters are not merged into it; the supplied nucleus's record is
  ///   used as-is.
  /// - **`synapses` defaults to enabled, not to the principal's.** This
  ///   differs from the other fields, which default to the principal's.
  ///   The intent is that a derivative starts with a working egress
  ///   registry unless the caller explicitly passes `Synapses.disabled`.
  MemoryCellNucleus.evolve({
    Cell? bind,
    Context? context,
    Receptor? receptor,
    TestCell? testRule,
    Synapses? synapses,
    EphemeralPolicy? ephemeralPolicy,
    Record? user,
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
      ),
  principal: principal,
  )));
}