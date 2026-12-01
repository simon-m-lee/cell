// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';

import 'memory_cell.dart';

/// What a [MemoryCell] just did. One event per emitted pulse.
///
/// Not a bitmask: memory operations do not combine the way `TissueEvent`
/// flags do (`elementAdded | elementUpdated`).
///
/// ### When to use
/// Read [MemoryEvent] when a listener on a [MemoryCell]'s synapses needs to
/// react to *what kind* of memory operation happened — load vs. update vs.
/// successful write vs. unload vs. delete. A listener that only cares about
/// the value ignores [MemoryPulse.event] and reads
/// [MemoryPulse.payload]; a listener that only reacts to successful
/// persistence reads [stored]; a listener that cleans up on shutdown reads
/// [unloaded].
///
/// ### How it works
/// A [MemoryCell] emits exactly one [MemoryPulse] per event, in the order
/// the event happened:
/// 1. **[loaded]** — the store returned an envelope on
///    [MemoryCell.load] or a [MemoryOpenMode.load]/[MemoryOpenMode.loadOrSeed]
///    open.
/// 2. **[applied]** — an accepted pulse became the retained value.
/// 3. **[stored]** — a scheduled write completed successfully.
/// 4. **[unloaded]** — [MemoryCell.unload] flushed and is about to stop
///    emitting.
/// 5. **[removed]** — [MemoryCell.remove] deleted the durable record.
///
/// ### Non-obvious
/// - **Not a bitmask.** Each event is one pulse, in order. `TissueEvent`
///   flags combine (`elementAdded | elementUpdated`); [MemoryEvent] does
///   not. A listener that needs "the value was updated AND written"
///   observes two pulses, not one combined pulse.
/// - **`applied` fires per accepted pulse, `stored` fires per successful
///   write.** Under [MemoryWriteMode.debounced] a burst of N accepted
///   pulses emits N `applied` pulses but only one `stored` pulse (the
///   settled value). Under [MemoryWriteMode.immediate] the two counts
///   usually match — but not always, because a failed write is retried
///   and emits no `stored` until it lands.
/// - **`loaded` fires only on a store hit.** A miss (empty store) emits
///   nothing; the domain keeps its current value. A listener
///   that needs "load finished, hit or miss" reads [MemoryCell.loaded]
///   after `await MemoryCell.load()`.
/// - **`removed` always carries revision 0.** After a delete there is no
///   stored revision to report; 0 means "absent", matching the
///   `expectedRevision` convention of [MemoryStore.write].
///
/// ### See also
/// - [MemoryPulse] — the signal that carries one of these events.
/// - [MemoryCell.load] — emits [loaded].
/// - [MemoryCell.save] — emits [stored] on success.
/// - [MemoryCell.unload] — emits [unloaded].
/// - [MemoryCell.remove] — emits [removed].
///
/// ### AI Agent Guide
/// **Layer:** Memory — event kind. Not a Cell, not a Flow, not a Tissue
/// book.
/// **When to use:** a listener on a [MemoryCell] needs to branch on what
/// happened. Switch on `pulse.event` to handle the five cases.
/// **When NOT to use:** as a state — [MemoryEvent] describes an operation,
/// not a value. The value is on [MemoryPulse.payload].
/// **Live signature:** `enum MemoryEvent` — pinned at `cell_memory: 1.0.1`.
/// **Do NOT confuse with:** `TissueEvent` (a bitmask flag set, a different
/// shape) or [MemoryWriteMode] (a configuration choice, not an event).
/// **Guide:** see the memory HowTo for "listening to a memory cell".
/// **Example:** `example/memory_example.dart`.
/// **Cross-layer:** a `Cell.observe` effect that switches on
/// `pulse.event` is the Memory → Flow glue; the *decision* about what to
/// do on each event stays in a `cell_flow` instruction.
/// **Minimal compilable example**
/// ```dart
/// final store = InMemoryMemoryStore();
/// final domain = Cell.state<int>(initial: 0);
/// final cell = await MemoryCell.open<int>(
///   domain.cell,
///   record: MemoryRecord<int>(
///     id: 'k',
///     store: store,
///     codec: JsonMemoryCodec<int>.identity(),
///   ),
/// );
/// final seen = <MemoryEvent>[];
/// final obs = Cell.observe<MemoryPulse<int>>(
///   source: cell,
///   effect: (p) => seen.add(p.event),
/// );
/// await cell.save();
/// obs.stop();
/// await cell.close();
/// print(seen); // [stored]
/// ```
enum MemoryEvent {
  /// `load()` restored an envelope and is notifying listeners.
  ///
  /// Emitted once per store hit. A miss (empty store) emits nothing and
  /// leaves the domain at its current value. Under a race with
  /// an in-flight pulse, the loaded value is dropped but the envelope's
  /// revision is still adopted; no `loaded` pulse is emitted in that case.
  loaded,

  /// A pulse was accepted and became the retained value.
  ///
  /// Emitted once per accepted pulse, whether the pulse came from an
  /// attached upstream cell, from direct ingress, or from a transaction
  /// commit. The pulse carries the new value on [MemoryPulse.payload]; the
  /// write (if any) is scheduled per the cell's write policy and is
  /// reported separately by [stored].
  applied,

  /// `save()` wrote an envelope. Emitted only after the write succeeds.
  ///
  /// A failed write emits no `stored`; the failure is reported on
  /// [MemoryCell.errors] and [MemoryCell.lastError]. A lost-response retry
  /// that turns out to have already committed emits `stored` when the
  /// recovery read confirms the row matches this attempt.
  stored,

  /// `unload()` flushed and is about to stop emitting.
  ///
  /// Emitted once, after the final flush (if the policy allowed one) and
  /// before [MemoryCell.unload]'s future completes. A listener that needs
  /// to save derived state can react to this pulse; the durable record
  /// remains — `unloaded` is not [removed].
  unloaded,

  /// `remove()` deleted the durable record.
  ///
  /// Emitted once, after the store's delete succeeds. [MemoryPulse.revision]
  /// is always 0 on this event, because there is no stored revision to
  /// report. The in-memory value is also cleared; a subsequent
  /// [MemoryCell.load] may hydrate the cell again (a fresh record with a
  /// new generation).
  removed,

  /// A write lost the compare-and-swap race and the conflict policy
  /// decided to drop the local change (or `resolve` was called).
  ///
  /// The pulse carries the local value that was dropped.
  conflicted,

  /// A conflict was resolved: the adopted remote value was hydrated
  /// into the domain cell (or `resolve(keepLocal | takeRemote | merge)`
  /// landed).
  resolved,

  /// A write failed with a non-conflict error and the cell entered
  /// the failed state. Reported on `errors` as well.
  failed,
}

/// The structural signal emitted by a [MemoryCell].
///
/// A [MemoryPulse] is a [Pulse]: downstream cells linked on the memory
/// cell's synapses observe it as an ordinary signal. [payload] carries the
/// retained value [T], exactly like [Pulse.payload]. The envelope is not
/// the payload — a listener on a counter receives `Pulse<int>`, not a
/// document with `schema` and `codec`.
///
/// ### When to use
/// Read [MemoryPulse] when writing a listener on a [MemoryCell]'s
/// synapses: a `Cell.observe` or a downstream `Cell` bound to the memory
/// cell receives one per [MemoryEvent]. A listener that only wants the
/// value reads [payload]; a listener that wants to branch on what happened
/// reads [event]; a listener that wants the store's revision reads
/// [revision].
///
/// Do **not** construct a [MemoryPulse] directly. Every pulse originates
/// from a [MemoryCell]'s operations; the factory helpers
/// ([memoryLoaded], [memoryApplied], [memoryStored], [memoryUnloaded],
/// [memoryRemoved]) exist for the cell and for tests, not for application
/// code.
///
/// ### How it works
/// A [MemoryPulse] wraps three pieces of durable metadata around a
/// standard [Pulse.payload]:
/// 1. **[event]** — which [MemoryEvent] this pulse reports.
/// 2. **[memoryId]** — the stable id of the cell that emitted it.
/// 3. **[revision]** — the store revision at the moment of emission (0 for
///    [MemoryEvent.removed]).
///
/// The three narrowing overrides — [withStep], [evolve], [unmodifiable] —
/// preserve the memory metadata across a pulse's lifecycle. A relayed
/// pulse derived with [withStep] still reports the same [event],
/// [memoryId], and [revision]; a relayed pulse's `source` still points at
/// the emitting cell, so echo suppression works across relays.
///
/// ### Non-obvious
/// - **The payload is the value, not the envelope.** A listener on a
///   counter receives `Pulse<int>`, not a `MemoryEnvelope`. The envelope's
///   `schema`, `codec`, and `generation` fields never appear on a pulse;
///   only the payload (and the three metadata fields above) are visible.
/// - **`revision` is the store's, not the cell's.** For
///   [MemoryEvent.applied] and [MemoryEvent.unloaded], the pulse carries
///   the *last successful* store revision, which may lag the value: an
///   applied pulse that has not yet been written reports the previous
///   write's revision. For [MemoryEvent.loaded] and [MemoryEvent.stored]
///   it is the current envelope's revision.
/// - **`withStep` and `evolve` preserve the source.** The narrowed pulses
///   they return still have the emitting cell as their `source`, which is
///   how [MemoryCell] suppresses its own echoes after a relay. Do not
///   strip the source unless you also accept losing echo suppression.
/// - **`unmodifiable` throws on `evolve`.** An unmodifiable pulse is a
///   read-only projection: [withStep] returns a new modifiable pulse, but
///   [evolve] on the unmodifiable view throws [UnsupportedError]. Evolve
///   the source, not the unmodifiable view.
///
/// ### See also
/// - [MemoryEvent] — the five events a pulse can report.
/// - [MemoryCell] — the emitting cell.
/// - [Pulse] — the framework base this interface narrows.
/// - [CollectiveMemoryPulse] — a bundle of memory pulses as one wave.
///
/// ### AI Agent Guide
/// **Layer:** Memory — the egress signal. Not a Cell factory, not a Flow
/// operator, not a Tissue book.
/// **When to use:** observe a [MemoryCell]'s synapses; branch on
/// [event]; read [payload] for the value; read [revision] for the store
/// revision.
/// **When NOT to use:** as a construction target — every pulse comes from
/// a [MemoryCell] operation; do not `new MemoryPulse(...)`.
/// **Live signature:** `abstract interface class MemoryPulse<T>` implements
/// `Pulse<T>` — pinned at `cell_memory: 1.0.1`.
/// **Do NOT confuse with:** [MemoryEnvelope] (the stored document, not
/// the signal) or `Pulse` (the framework base, no memory metadata).
/// **Guide:** see the memory HowTo for "listening to a memory cell".
/// **Example:** `example/memory_example.dart`.
/// **Cross-layer:** a `Cell.observe` effect that reacts to a
/// [MemoryPulse] is the Memory → Flow glue; the *decision* about what to
/// do on each event stays in a `cell_flow` instruction.
/// **Minimal compilable example**
/// ```dart
/// final store = InMemoryMemoryStore();
/// final domain = Cell.state<int>(initial: 0);
/// final cell = await MemoryCell.open<int>(
///   domain.cell,
///   record: MemoryRecord<int>(
///     id: 'k',
///     store: store,
///     codec: JsonMemoryCodec<int>.identity(),
///   ),
/// );
/// final obs = Cell.observe<MemoryPulse<int>>(
///   source: cell,
///   effect: (p) => print('${p.event} rev=${p.revision} val=${p.payload}'),
/// );
/// await cell.save();
/// obs.stop();
/// await cell.close();
/// ```
abstract interface class MemoryPulse<T> implements Pulse<T> {
  /// The durability event this pulse reports.
  ///
  /// One of the five [MemoryEvent] values. Determines which operation the
  /// pulse describes: a load, an update, a successful write, an unload, or
  /// a delete.
  MemoryEvent get event;

  /// The stable memory id of the emitting cell.
  ///
  /// Equal to [MemoryCell.memoryId]. Names the durable record the pulse
  /// belongs to; useful for routing or logging when several memory cells
  /// feed one downstream listener.
  String get memoryId;

  /// The store revision at the moment of emission.
  ///
  /// For [MemoryEvent.loaded] and [MemoryEvent.stored] it is the
  /// envelope's revision; for [MemoryEvent.applied] and
  /// [MemoryEvent.unloaded] it is the last successful store revision; for
  /// [MemoryEvent.removed] it is 0.
  int get revision;

  @override
  MemoryCell<T>? get source;

  @override
  MemoryPulse<T> withStep(String step);

  @override
  MemoryPulse evolve({Pulse? pulse, String? step, PulseContext? context});

  @override
  MemoryPulse<T> get unmodifiable;
}

/// A bundle of memory pulses travelling as one wave.
///
/// The `+` operator is inherited from [Pulse] unchanged: at cell 2.2.0 a
/// cross-library interface cannot narrow `operator +` while also
/// implementing [CollectivePulse] — the two inherited `+` signatures form
/// an unsatisfiable diamond. `memoryPulse1 + memoryPulse2` still yields a
/// framework [CollectivePulse].
///
/// ### When to use
/// Read [CollectiveMemoryPulse] when several memory pulses arrive at one
/// listener as a single wave — typically because a `CollectivePulse`
/// built from them is being delivered. A listener that wants to iterate
/// the individual pulses reads [payload] (an `Iterable<Pulse<T>>`); a
/// listener that wants the aggregate state reads [event] and [revision],
/// which carry a single value only when every member pulse agrees.
///
/// ### How it works
/// [CollectiveMemoryPulse.from] takes an iterable of [MemoryPulse]s and
/// produces one collective. The aggregate fields are computed from the
/// member pulses:
/// 1. **[event]** — the shared [MemoryEvent] when every member agrees;
///    [MemoryEvent.applied] otherwise (the neutral default).
/// 2. **[memoryId]** — the shared id when every member agrees; empty
///    string otherwise.
/// 3. **[revision]** — the shared revision when every member agrees; 0
///    otherwise.
/// 4. **[payload]** — the iterable of member pulses themselves.
///
/// The members are exposed via the inherited [Pulse.iterator], which
/// yields each member pulse in order.
///
/// ### Non-obvious
/// - **Disagreement is silent, not an error.** A collective built from
///   pulses with different events is valid; its [event] falls back to
///   [MemoryEvent.applied] and its [memoryId] and [revision] fall back to
///   empty/0. A caller that needs per-member discrimination iterates
///   [payload], not the aggregate fields.
/// - **`payload` is a live iterable, not a copy.** The collective holds
///   the members; do not mutate them in place. A collective is intended
///   to be read, not to be a mutable list.
/// - **`+` produces a framework collective, not a memory one.** Because
///   of the diamond at cell 2.2.0, `memoryPulse1 + memoryPulse2` yields a
///   `CollectivePulse<T>` and not a [CollectiveMemoryPulse<T>]. If you
///   need a memory collective, use [CollectiveMemoryPulse.from].
///
/// ### See also
/// - [MemoryPulse] — the individual pulse type.
/// - [CollectivePulse] — the framework's collective base.
/// - [MemoryEvent] — the aggregate field's possible values.
///
/// ### AI Agent Guide
/// **Layer:** Memory — a bundle of memory pulses. Not a Cell, not a Flow.
/// **When to use:** a listener receives a collective and needs to iterate
/// memory pulses; use [CollectiveMemoryPulse.from] to build one from a
/// set of pulses.
/// **When NOT to use:** as a single-pulse handle — read [MemoryPulse]
/// directly for one event; use this only when several pulses arrive
/// together.
/// **Live signature:** `abstract interface class CollectiveMemoryPulse<T>`
/// implements `MemoryPulse<Iterable<Pulse<T>>>`, `CollectivePulse<T>` —
/// pinned at `cell_memory: 1.0.1`.
/// **Do NOT confuse with:** `CollectivePulse` (the framework base, no
/// memory metadata) or [MemoryPulse] (a single pulse, not a bundle).
/// **Guide:** see the memory HowTo for "aggregating memory pulses".
/// **Example:** `test/memory_pulse_test.dart`.
/// **Cross-layer:** a collective is a Memory concept; a Flow that fans
/// several memory cells into one input should be expressed as a
/// `cell_flow` Combine operator, not by relying on `+`.
abstract interface class CollectiveMemoryPulse<T>
    implements MemoryPulse<Iterable<Pulse<T>>>, CollectivePulse<T> {
  /// Bundles [pulses] into one collective.
  ///
  /// The aggregate [event], [memoryId], and [revision] are computed from
  /// the members: the shared value when every member agrees, the neutral
  /// default otherwise. [payload] exposes the members; the inherited
  /// iterator walks them in input order.
  ///
  /// ### Parameters:
  /// * [pulses]: The individual [MemoryPulse]s to bundle. Empty is legal
  ///   and produces an aggregate with the neutral defaults.
  ///
  /// ### Returns:
  /// A [CollectiveMemoryPulse] whose aggregate fields reflect the
  /// members' agreement.
  factory CollectiveMemoryPulse.from(Iterable<MemoryPulse<T>> pulses) =
  _CollectiveMemoryPulse<T>;
}

/// The concrete base of the memory pulse family: extends the framework's
/// [PulseBase] so `Synapses.call` can broadcast it, and implements the
/// [MemoryPulse] narrowing. Application code does not build these directly.
///
/// ### When to use
/// Use [MemoryPulseBase] only when implementing a new pulse type that must
/// satisfy [MemoryPulse] and be deliverable through the framework's
/// synapses. Application code observes [MemoryPulse]s emitted by a
/// [MemoryCell] and never constructs one.
///
/// ### How it works
/// A [MemoryPulseBase] carries the three memory metadata fields alongside
/// the framework's [PulseBase] payload, context, timestamp, parent, and
/// priority. The overrides of [withStep], [evolve], and [unmodifiable]
/// return narrowed memory pulses so the metadata survives a derived
/// pulse; the overrides of [iterator] and [source] satisfy the framework's
/// [PulseBase] contract.
///
/// ### Non-obvious
/// - **`withStep` and `evolve` preserve the metadata.** Every narrowed
///   pulse keeps the same [event], [memoryId], and [revision]; only the
///   trace step (or the evolved payload/context) changes.
/// - **`unmodifiable` is a read-only projection.** Its [withStep] returns
///   a new modifiable pulse, but its [evolve] throws
///   [UnsupportedError]. Evolve the source, not the unmodifiable view.
/// - **`iterator` yields exactly one pulse.** A non-collective memory
///   pulse is a singleton; the collective subclass overrides [iterator]
///   to walk its members.
///
/// ### See also
/// - [MemoryPulse] — the interface this base narrows.
/// - [PulseBase] — the framework base this extends.
/// - [CollectiveMemoryPulse] — the collective variant.
///
/// ### AI Agent Guide
/// **Layer:** Memory — pulse implementation base. Not a Cell, not a Flow.
/// **When to use:** implement a new memory pulse type (rare); every
/// existing memory pulse already extends this base.
/// **When NOT to use:** application code — a [MemoryCell] emits the pulses
/// a caller observes; nobody outside the package needs to build one.
/// **Live signature:** `abstract class MemoryPulseBase<T>` extends
/// `PulseBase<T>` implements `MemoryPulse<T>` — pinned at
/// `cell_memory: 1.0.1`.
/// **Do NOT confuse with:** [PulseBase] (the framework base without memory
/// metadata) or [MemoryPulse] (the interface).
abstract class MemoryPulseBase<T> extends PulseBase<T>
    implements MemoryPulse<T> {
  /// Creates a memory pulse.
  ///
  /// Every parameter except [event], [memoryId], and [revision] is
  /// forwarded to [PulseBase]. The [type] of the resulting pulse is set to
  /// [event] so that framework routing by pulse type sees the memory
  /// event.
  ///
  /// ### Parameters:
  /// * [event]: The [MemoryEvent] this pulse reports. Required.
  /// * [memoryId]: The stable memory id of the emitting cell. Required.
  /// * [revision]: The store revision at the moment of emission.
  ///   Required. Use 0 for [MemoryEvent.removed].
  /// * [payload]: The retained value [T]. Optional; `null` is a valid
  ///   value.
  /// * [source]: The emitting [MemoryCell]. Optional; a pulse without a
  ///   source is still deliverable but loses echo suppression.
  /// * [context]: The [PulseContext] of the pulse. Optional.
  /// * [timestamp]: The emission time. Optional; the framework supplies
  ///   one when omitted.
  /// * [step]: A trace step label. Optional.
  /// * [parent]: The parent pulse in a derived chain. Optional.
  /// * [pulse]: A wrapped pulse, when this one is derived from another.
  ///   Optional.
  /// * [priority]: The delivery priority. Optional.
  MemoryPulseBase({
    required this.event,
    required this.memoryId,
    required this.revision,
    super.payload,
    MemoryCell<T>? source,
    super.context,
    super.timestamp,
    super.step,
    super.parent,
    super.pulse,
    super.priority,
  }) : super(source: source, type: event);

  @override
  final MemoryEvent event;

  @override
  final String memoryId;

  @override
  final int revision;

  @override
  MemoryCell<T>? get source => super.source as MemoryCell<T>?;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;

  /// Appends [step] to the trace as a new memory pulse whose parent is this
  /// one.
  ///
  /// The returned pulse preserves [event], [memoryId], and [revision]; only
  /// the trace step is added and this pulse becomes its parent. Useful for
  /// tagging a pulse as it crosses a relay without losing the memory
  /// metadata.
  @override
  MemoryPulseBase<T> withStep(String step) => _MemoryPulse<T>(
    event: event,
    memoryId: memoryId,
    revision: revision,
    step: step,
    parent: this,
  );

  /// Evolves this pulse into a new memory pulse linked to it as parent.
  ///
  /// The returned pulse preserves [event], [memoryId], and [revision].
  /// [pulse], [step], and [context] are applied to the new pulse when
  /// provided; the parent link is always set to this pulse.
  @override
  MemoryPulseBase evolve({Pulse? pulse, String? step, PulseContext? context}) =>
      _MemoryPulse<T>(
        event: event,
        memoryId: memoryId,
        revision: revision,
        pulse: pulse,
        step: step,
        context: context,
        parent: this,
      );

  /// A read-only projection of this pulse.
  ///
  /// The projection preserves [event], [memoryId], [revision], [payload],
  /// [source], [context], [timestamp], and [priority]. Its [withStep]
  /// returns a new modifiable pulse; its [evolve] throws
  /// [UnsupportedError] — evolve the source, not the projection.
  @override
  MemoryPulseBase<T> get unmodifiable => _UnmodifiableMemoryPulse<T>(this);
}

/// The concrete memory pulse. Constructed by the memory cell; application
/// code does not build it except in tests.
class _MemoryPulse<T> extends MemoryPulseBase<T> {
  _MemoryPulse({
    required super.event,
    required super.memoryId,
    required super.revision,
    super.payload,
    super.source,
    super.context,
    super.timestamp,
    super.step,
    super.parent,
    super.pulse,
  });
}

/// The collective memory pulse implementation. Constructed by
/// [CollectiveMemoryPulse.from] or [CollectivePulse] plumbing; application
/// code does not build it directly.
class _CollectiveMemoryPulse<T> extends MemoryPulseBase<Iterable<Pulse<T>>>
    implements CollectiveMemoryPulse<T> {
  _CollectiveMemoryPulse(Iterable<MemoryPulse<T>> pulses)
      : _pulses = List<MemoryPulse<T>>.unmodifiable(pulses),
        super(
        event: _collectiveEvent(pulses),
        memoryId: _collectiveMemoryId(pulses),
        revision: _collectiveRevision(pulses),
        payload: pulses.toList(growable: false),
        context: pulses.isEmpty ? null : pulses.first.context,
        timestamp: pulses.isEmpty ? null : pulses.first.timestamp,
        priority: pulses.isEmpty ? null : pulses.first.priority,
      );

  static MemoryEvent _collectiveEvent(Iterable<MemoryPulse> pulses) {
    final events = pulses.map((pulse) => pulse.event).toSet();
    return events.length == 1 ? events.first : MemoryEvent.applied;
  }

  static String _collectiveMemoryId(Iterable<MemoryPulse> pulses) {
    final ids = pulses.map((pulse) => pulse.memoryId).toSet();
    return ids.length == 1 ? ids.first : '';
  }

  static int _collectiveRevision(Iterable<MemoryPulse> pulses) {
    final revisions = pulses.map((pulse) => pulse.revision).toSet();
    return revisions.length == 1 ? revisions.first : 0;
  }

  final List<MemoryPulse<T>> _pulses;

  @override
  bool get isComposite => true;

  @override
  Iterable<Pulse<T>> get payload => _pulses.cast<Pulse<T>>();

  @override
  Iterator<PulseBase> get iterator =>
      _pulses.map((pulse) => pulse as PulseBase).iterator;

  @override
  MemoryCell<Iterable<Pulse<T>>>? get source => null;
}

/// A read-only projection of a memory pulse. Constructed by
/// [MemoryPulseBase.unmodifiable]; application code does not build it
/// directly.
class _UnmodifiableMemoryPulse<T> extends MemoryPulseBase<T> {
  _UnmodifiableMemoryPulse(MemoryPulse<T> source)
      : _source = source,
        super(
        event: source.event,
        memoryId: source.memoryId,
        revision: source.revision,
        payload: source.payload,
        source: source.source,
        context: source.context,
        timestamp: source.timestamp,
        priority: source.priority,
        parent: source is PulseBase ? source : null,
      );

  final MemoryPulse<T> _source;

  @override
  MemoryEvent get event => _source.event;

  @override
  String get memoryId => _source.memoryId;

  @override
  int get revision => _source.revision;

  @override
  MemoryCell<T>? get source => _source.source;

  @override
  MemoryPulseBase<T> withStep(String step) =>
      _source.withStep(step) as MemoryPulseBase<T>;

  @override
  MemoryPulseBase evolve({Pulse? pulse, String? step, PulseContext? context}) =>
      throw UnsupportedError(
          'cannot evolve an unmodifiable memory pulse; evolve the source');

  @override
  _UnmodifiableMemoryPulse<T> get unmodifiable => this;
}

/// Builds a [MemoryEvent.loaded] pulse for [source] carrying [value].
///
/// Used by [MemoryCell.load] (and by a [MemoryOpenMode.load] or
/// [MemoryOpenMode.loadOrSeed] open) when the store returns an envelope.
/// Application code observes this pulse; it does not build one. Tests
/// that need a hand-crafted pulse use this helper.
///
/// The returned pulse carries the emitting cell's [MemoryCell.memoryId]
/// and the supplied [revision]. Its [MemoryPulse.event] is
/// [MemoryEvent.loaded].
///
/// ### Parameters:
/// * [source]: The emitting cell. Required. Its [MemoryCell.memoryId]
///   becomes the pulse's [MemoryPulse.memoryId].
/// * [value]: The loaded value. Optional; `null` is a valid stored value.
/// * [revision]: The envelope's revision. Required.
/// * [timestamp]: The emission time. Optional; the framework supplies one
///   when omitted.
///
/// ### Returns:
/// A [MemoryPulse] of [MemoryEvent.loaded] for [source].
MemoryPulse<T> memoryLoaded<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.loaded,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.applied] pulse for [source] carrying [value].
///
/// Used by [MemoryCell] when an accepted pulse becomes the retained
/// value. Parameters, return shape, and behaviour match [memoryLoaded];
/// only the [MemoryPulse.event] differs ([MemoryEvent.applied] instead
/// of [MemoryEvent.loaded]).
///
/// The pulse is a fresh root: the framework delivers only fresh-root
/// pulses through a cell's own synapses (an in-wave descendant whose
/// root already visited the emitting cell is terminated silently).
/// Wiring memory events back into the domain cell is therefore
/// suppressed by the runtime's own echo guard — a memory pulse whose
/// [Pulse.source] is the memory cell is never adopted again — and by
/// the domain cell's gate, not by root ancestry.
MemoryPulse<T> memoryApplied<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.applied,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.stored] pulse for [source] carrying [value].
///
/// Used by [MemoryCell] after a successful store write. Parameters, return
/// shape, and behaviour match [memoryLoaded]; only the
/// [MemoryPulse.event] differs ([MemoryEvent.stored] instead of
/// [MemoryEvent.loaded]).
MemoryPulse<T> memoryStored<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.stored,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.unloaded] pulse for [source] carrying [value].
///
/// Used by [MemoryCell.unload] after the final flush. Parameters, return
/// shape, and behaviour match [memoryLoaded]; only the
/// [MemoryPulse.event] differs ([MemoryEvent.unloaded] instead of
/// [MemoryEvent.loaded]).
MemoryPulse<T> memoryUnloaded<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.unloaded,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.removed] pulse for [source] carrying [value].
///
/// Used by [MemoryCell.remove] after the store's delete succeeds. Unlike
/// the other factory helpers, there is no `revision` parameter: the pulse
/// always carries [MemoryPulse.revision] 0, because after a delete there
/// is no stored revision to report.
///
/// ### Parameters:
/// * [source]: The emitting cell. Required.
/// * [value]: The last value before the delete. Optional; `null` is a
///   valid value.
/// * [timestamp]: The emission time. Optional; the framework supplies one
///   when omitted.
///
/// ### Returns:
/// A [MemoryPulse] of [MemoryEvent.removed] for [source] with revision 0.
MemoryPulse<T> memoryRemoved<T>({
  required MemoryCell<T> source,
  required T? value,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.removed,
      memoryId: source.memoryId,
      revision: 0,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.conflicted] pulse for [source] carrying the
/// dropped local [value].
MemoryPulse<T> memoryConflicted<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.conflicted,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.resolved] pulse for [source] carrying the
/// adopted [value].
MemoryPulse<T> memoryResolved<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.resolved,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );

/// Builds a [MemoryEvent.failed] pulse for [source] carrying the
/// unsaved [value].
MemoryPulse<T> memoryFailed<T>({
  required MemoryCell<T> source,
  required T? value,
  required int revision,
  DateTime? timestamp,
}) =>
    _MemoryPulse<T>(
      event: MemoryEvent.failed,
      memoryId: source.memoryId,
      revision: revision,
      payload: value,
      source: source,
      timestamp: timestamp,
    );
