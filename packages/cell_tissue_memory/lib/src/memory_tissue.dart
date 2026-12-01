// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The durable anchors of the Tissue layer.
///
/// [MemoryTissue] persists a governed collection ([TissueList],
/// [TissueSet], [TissueQueue]) as one durable snapshot; [MemoryTissueValue]
/// persists a scalar [TissueValue]; [MemoryTissueMap] persists a keyed
/// [TissueMap] without losing its keys. Each wrapper **is** its underlying
/// [MemoryCell] (it implements the interface) and forwards every member to
/// the delegate, adding a tissue-typed [source] and entity-aware lifecycle
/// factories on top.
library;

import 'dart:async';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_tissue/cell_tissue.dart';

/// Forwards the complete [MemoryCell] surface to one delegate.
///
/// The three tissue wrappers share this boilerplate. The delegate getter is
/// library-private, so the public surface stays exactly the [MemoryCell]
/// interface plus each wrapper's own additions.
mixin _MemoryForwarder<P> implements MemoryCell<P> {
  /// The wrapped memory cell every member forwards to.
  MemoryCell<P> get _delegate;

  @override
  String get memoryId => _delegate.memoryId;

  @override
  bool get ownsStore => _delegate.ownsStore;

  @override
  MemorySnapshot get snapshot => _delegate.snapshot;

  @override
  bool get loaded => _delegate.loaded;

  @override
  bool get attached => _delegate.attached;

  @override
  bool get dirty => _delegate.dirty;

  @override
  bool get closed => _delegate.closed;

  @override
  Object? get lastError => _delegate.lastError;

  @override
  Stream<Object> get errors => _delegate.errors;

  @override
  MemoryEnvelope? get conflict => _delegate.conflict;

  @override
  Future<LoadResult<P>> load() => _delegate.load();

  @override
  Future<MemoryEnvelope?> save() => _delegate.save();

  @override
  Future<void> resolve(MemoryResolution resolution) =>
      _delegate.resolve(resolution);

  @override
  Future<void> unload() => _delegate.unload();

  @override
  Future<void> attach(Cell upstream, {P? Function(Pulse pulse)? project}) =>
      _delegate.attach(upstream, project: project);

  @override
  Future<void> detach() => _delegate.detach();

  @override
  Future<void> close() => _delegate.close();

  @override
  Future<void> remove({bool detach = true, MemoryVersion? ifVersion}) =>
      _delegate.remove(detach: detach, ifVersion: ifVersion);

  @override
  String get id => _delegate.id;

  @override
  FutureOr<ApplyOutcome<R>> apply<R>(
    ApplyCommand command, {
    ApplyTransactionScope? tx,
  }) =>
      _delegate.apply<R>(command, tx: tx);

  @override
  Iterable<Function> get modifiable => _delegate.modifiable;

  @override
  TestCell get validate => _delegate.validate;

  @override
  Context get context => _delegate.context;

  @override
  bool get isTerminal => _delegate.isTerminal;

  @override
  bool get isInvalidated => _delegate.isInvalidated;

  @override
  bool get isGoverned => _delegate.isGoverned;

  @override
  ModifiableAsync<Cell> get async => _delegate.async;

  @override
  Lock? get lock => _delegate.lock;
}

/// A specialized [MemoryCell] that persists the state of a collection
/// [Tissue].
///
/// [MemoryTissue] provides a durable anchor for application-level
/// components: the entities managed by a [Tissue] are automatically
/// synchronized with a [MemoryStore] as **one snapshot**, handling the
/// complex lifecycle of hydration and optimistic concurrency
/// transparently. The wrapper implements [MemoryCell] of the snapshot
/// type `List<E>`, so a [MemoryTissue] can be passed anywhere a
/// `MemoryCell<List<E>>` is expected — the durable record *is* the
/// whole collection, never a single entity.
///
/// ### When to use
/// - **Application State Durability**: Use this to persist complex domain
///   models or entity collections managed by a [Tissue].
/// - **Type-Safe Persistence**: Use this when the durability link should
///   stay aware of the [Tissue] implementation class (`C`).
///
/// ### How it works
/// [MemoryTissue] wraps a [Tissue] instance and establishes a
/// connection to a [MemoryStore] through an internal [MemoryCell]
/// (the surface itself *is* that `MemoryCell<List<E>>` — assign it to
/// a `MemoryCell<List<E>>` variable when plumbing expects one). The
/// [openList], [openSet], and [openQueue] factories prebuild an entity
/// lifecycle: `read` samples the current snapshot, `hydrate` replaces
/// the collection through the tissue's own governance gates, and
/// `project` snapshots on every pulse. The generic [open] accepts an
/// explicit [MemoryLifecycle] for tissue shapes without a prebuilt
/// one.
///
/// ### Non-obvious
/// - **A stored row that violates the tissue's [TestTissue] fails the
///   open.** Hydration mutates through `clear()` + `addAll`, which run
///   the same governance gates as any other mutation.
/// - **No escape hatches.** The wrapped tissue and the delegate cell
///   are private: the caller already holds the tissue it passed in,
///   and the wrapper is itself the `MemoryCell` surface — no getter
///   can bypass the tissue-typed projection.
/// - **Governance identity resolves through the delegate.** `deputy`
///   and `unmodifiable` return tissue-typed wrappers around the
///   delegate's projections, so narrowing permissions never strips the
///   `C` type.
final class MemoryTissue<E, C extends Tissue<E>>
    with _MemoryForwarder<List<E>>
    implements MemoryCell<List<E>> {
  /// The specific tissue instance being persisted. Private: the
  /// caller keeps its own typed reference.
  final C _source;

  /// The underlying memory cell handling the durability logic.
  /// Private: the wrapper itself implements [MemoryCell].
  final MemoryCell<List<E>> _memory;

  MemoryTissue._(this._source, this._memory);

  @override
  MemoryCell<List<E>> get _delegate => _memory;

  /// Creates a [MemoryTissue] surface from an existing
  /// [MemoryCellNucleus], mirroring [MemoryCell.fromNucleus].
  ///
  /// ### When to use
  /// - **Capability Hiding**: Use this to wrap a persistence nucleus in
  ///   a standard [Cell] interface when providing it to downstream
  ///   components that should not see the durability actions. The
  ///   static type does the hiding; the caller keeps its own typed
  ///   tissue reference.
  /// - **Surface Reconstruction**: Use this to create additional
  ///   tissue-typed handles over the same link — every view shares the
  ///   nucleus's runtime, so their snapshots report the same revision.
  /// - **Mix-and-match views**: Pass [catalog] to rebuild the receptor
  ///   with a different instruction set for this surface only. A
  ///   partial catalog is fail-closed: an action whose entry is missing
  ///   completes with [StateError] instead of running.
  ///
  /// ### How it works
  /// The factory wraps the surface [MemoryCell.fromNucleus] builds
  /// around [nucleus] — same-link view without [catalog], derivative
  /// nucleus with it. The wrapper owns no public handles back to the
  /// tissue or the delegate cell.
  ///
  /// ### Non-obvious
  /// - **Forensic symmetry**: the original tissue link and every
  ///   [fromNucleus] view report the same nucleus identity — lenses on
  ///   one persistent link, not copies.
  /// - **Governance still applies**: [fromNucleus] never bypasses the
  ///   nucleus's test rule; a catalog override is a capability change
  ///   *under* the existing gate.
  factory MemoryTissue.fromNucleus(
    C source,
    MemoryCellNucleus<List<E>> nucleus, {
    Map<MemoryAction, Instruction<MemoryCell<List<E>>, Pulse, Pulse>>?
        catalog,
  }) =>
      MemoryTissue._(
        source,
        MemoryCell<List<E>>.fromNucleus(nucleus, catalog: catalog),
      );

  /// Creates and initializes a [MemoryTissue] for a specific [Tissue].
  ///
  /// This is the generic door: because [Tissue] itself declares no
  /// bulk-mutation members, the caller supplies the entity lifecycle.
  /// Prefer [openList], [openSet], or [openQueue] for the standard
  /// collection shapes.
  ///
  /// ### Parameters
  /// - [source]: The tissue whose entity state is being persisted.
  /// - [record]: The durable record — id, store, and codec for the
  ///   `List<E>` snapshot.
  /// - [strategy]: The durability rules (write, conflict, ttl).
  /// - [lifecycle]: The synchronization logic — how to read the
  ///   snapshot, hydrate restored entities, and project pulses.
  /// - [infrastructure]: System-level resources (scheduler, clock,
  ///   store ownership).
  /// - [governance]: The governance quartet.
  static Future<MemoryTissue<E, C>> open<E, C extends Tissue<E>>(
    C source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryLifecycle<List<E>> lifecycle = const MemoryLifecycle<Never>(),
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final memory = await MemoryCell.open<List<E>>(
      source,
      record: record,
      strategy: strategy,
      lifecycle: lifecycle,
      infrastructure: infrastructure,
      governance: governance,
    );
    return MemoryTissue._(source, memory);
  }

  /// Opens a [MemoryTissue] around a [TissueList] with the prebuilt
  /// entity lifecycle.
  ///
  /// `read` samples `source.toList()`, `hydrate` replaces the list
  /// through `clear()` + `addAll()` (governance-gated), and `project`
  /// snapshots the current list on every tissue pulse.
  static Future<MemoryTissue<E, TissueList<E>>> openList<E>(
    TissueList<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) =>
      open<E, TissueList<E>>(
        source,
        record: record,
        strategy: strategy,
        lifecycle: _listLifecycle(source, mode: mode),
        infrastructure: infrastructure,
        governance: governance,
      );

  /// Opens a [MemoryTissue] around a [TissueSet] with the prebuilt
  /// entity lifecycle.
  static Future<MemoryTissue<E, TissueSet<E>>> openSet<E>(
    TissueSet<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) =>
      open<E, TissueSet<E>>(
        source,
        record: record,
        strategy: strategy,
        lifecycle: _setLifecycle(source, mode: mode),
        infrastructure: infrastructure,
        governance: governance,
      );

  /// Opens a [MemoryTissue] around a [TissueQueue] with the prebuilt
  /// entity lifecycle.
  static Future<MemoryTissue<E, TissueQueue<E>>> openQueue<E>(
    TissueQueue<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) =>
      open<E, TissueQueue<E>>(
        source,
        record: record,
        strategy: strategy,
        lifecycle: _queueLifecycle(source, mode: mode),
        infrastructure: infrastructure,
        governance: governance,
      );

  /// Opens and attaches in one call — the tissue mirror of `remember()`.
  ///
  /// Every tissue mutation after the open is projected as a snapshot and
  /// persisted per [MemoryStrategy].
  static Future<MemoryTissue<E, C>> remember<E, C extends Tissue<E>>(
    C source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryLifecycle<List<E>> lifecycle = const MemoryLifecycle<Never>(),
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await open<E, C>(
      source,
      record: record,
      strategy: strategy,
      lifecycle: lifecycle,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => source.toList());
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// [openList] plus [MemoryCell.attach]: mutations persist automatically.
  static Future<MemoryTissue<E, TissueList<E>>> rememberList<E>(
    TissueList<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await openList<E>(
      source,
      record: record,
      strategy: strategy,
      mode: mode,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => source.toList());
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// [openSet] plus [MemoryCell.attach]: mutations persist automatically.
  static Future<MemoryTissue<E, TissueSet<E>>> rememberSet<E>(
    TissueSet<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await openSet<E>(
      source,
      record: record,
      strategy: strategy,
      mode: mode,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => source.toList());
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// [openQueue] plus [MemoryCell.attach]: mutations persist automatically.
  static Future<MemoryTissue<E, TissueQueue<E>>> rememberQueue<E>(
    TissueQueue<E> source, {
    required MemoryRecord<List<E>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await openQueue<E>(
      source,
      record: record,
      strategy: strategy,
      mode: mode,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => source.toList());
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// Creates a governed projection of this tissue that shares the
  /// delegate's runtime and keeps the `C` type.
  @override
  FutureOr<MemoryTissue<E, C>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    final result = _memory.deputy(
      ephemeralPolicy: ephemeralPolicy,
      context: context,
      testRule: testRule,
      synapses: synapses,
    );
    if (result is MemoryCell<List<E>>) {
      return MemoryTissue._(_source, result);
    }
    return result.then((cell) => MemoryTissue._(_source, cell));
  }

  /// A read-only tissue view sharing the delegate's runtime.
  @override
  MemoryTissue<E, C> get unmodifiable =>
      MemoryTissue._(_source, _memory.unmodifiable);
}

/// The prebuilt [TissueList] lifecycle: snapshot, replace, snapshot.
MemoryLifecycle<List<E>> _listLifecycle<E>(
  TissueList<E> source, {
  required MemoryOpenMode mode,
}) =>
    MemoryLifecycle<List<E>>(
      read: () => source.toList(),
      hydrate: (stored) {
        source
          ..clear()
          ..addAll(stored);
        // A refused element aborts the batch: the tissue ends up
        // shorter than the stored snapshot. Refusing the open (false)
        // makes a governed restore fail loudly as MemoryCorrupt
        // instead of silently dropping rows.
        return source.length == stored.length;
      },
      project: (_) => source.toList(),
      mode: mode,
    );

/// The prebuilt [TissueSet] lifecycle: snapshot, replace, snapshot.
MemoryLifecycle<List<E>> _setLifecycle<E>(
  TissueSet<E> source, {
  required MemoryOpenMode mode,
}) =>
    MemoryLifecycle<List<E>>(
      read: () => source.toList(),
      hydrate: (stored) {
        source
          ..clear()
          ..addAll(stored);
        return source.length == stored.length;
      },
      project: (_) => source.toList(),
      mode: mode,
    );

/// The prebuilt [TissueQueue] lifecycle: snapshot, replace, snapshot.
MemoryLifecycle<List<E>> _queueLifecycle<E>(
  TissueQueue<E> source, {
  required MemoryOpenMode mode,
}) =>
    MemoryLifecycle<List<E>>(
      read: () => source.toList(),
      hydrate: (stored) {
        source
          ..clear()
          ..addAll(stored);
        return source.length == stored.length;
      },
      project: (_) => source.toList(),
      mode: mode,
    );

/// A specialized [MemoryCell] that persists the state of a scalar
/// [TissueValue].
///
/// The value itself is the durable record: `read` samples
/// [TissueValue.value], `hydrate` writes a restored value through
/// [TissueValue.set] (a refused set fails the open, exactly like a
/// refused `hydrate`), and every value pulse projects to the current
/// value.
final class MemoryTissueValue<V> with _MemoryForwarder<V>
    implements MemoryCell<V> {
  /// The specific tissue value being persisted. Private: the caller
  /// keeps its own typed reference.
  final TissueValue<V> _source;

  /// The underlying memory cell handling the durability logic.
  /// Private: the wrapper itself implements [MemoryCell].
  final MemoryCell<V> _memory;

  MemoryTissueValue._(this._source, this._memory);

  @override
  MemoryCell<V> get _delegate => _memory;

  /// Creates a [MemoryTissueValue] surface from an existing
  /// [MemoryCellNucleus], mirroring [MemoryCell.fromNucleus].
  ///
  /// Same discipline as [MemoryTissue.fromNucleus]: same-link views
  /// without [catalog], mix-and-match derivative views with it, and a
  /// partial catalog is fail-closed. The caller keeps its own typed
  /// [TissueValue] reference; the wrapper owns no public handles.
  factory MemoryTissueValue.fromNucleus(
    TissueValue<V> source,
    MemoryCellNucleus<V> nucleus, {
    Map<MemoryAction, Instruction<MemoryCell<V>, Pulse, Pulse>>? catalog,
  }) =>
      MemoryTissueValue._(
        source,
        MemoryCell<V>.fromNucleus(nucleus, catalog: catalog),
      );

  /// Creates and initializes a [MemoryTissueValue] with the prebuilt
  /// scalar lifecycle.
  static Future<MemoryTissueValue<V>> open<V>(
    TissueValue<V> source, {
    required MemoryRecord<V> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final memory = await MemoryCell.open<V>(
      source,
      record: record,
      strategy: strategy,
      lifecycle: MemoryLifecycle<V>(
        read: () => source.value,
        hydrate: source.set,
        project: (_) => source.value,
        mode: mode,
      ),
      infrastructure: infrastructure,
      governance: governance,
    );
    return MemoryTissueValue._(source, memory);
  }

  /// Opens and attaches in one call: value mutations persist
  /// automatically.
  static Future<MemoryTissueValue<V>> remember<V>(
    TissueValue<V> source, {
    required MemoryRecord<V> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await open<V>(
      source,
      record: record,
      strategy: strategy,
      mode: mode,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => source.value);
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// Creates a governed projection that keeps the [TissueValue] type.
  @override
  FutureOr<MemoryTissueValue<V>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    final result = _memory.deputy(
      ephemeralPolicy: ephemeralPolicy,
      context: context,
      testRule: testRule,
      synapses: synapses,
    );
    if (result is MemoryCell<V>) {
      return MemoryTissueValue._(_source, result);
    }
    return result.then((cell) => MemoryTissueValue._(_source, cell));
  }

  /// A read-only view sharing the delegate's runtime.
  @override
  MemoryTissueValue<V> get unmodifiable =>
      MemoryTissueValue._(_source, _memory.unmodifiable);
}

/// A specialized [MemoryCell] that persists a keyed [TissueMap] without
/// losing its keys.
///
/// [TissueMap] implements `Tissue<V>` — a plain `MemoryCell<V>` would
/// store only the values. This wrapper instead persists the whole
/// `Map<K, V>` snapshot as the durable record: `read` builds a map from
/// the tissue's keys, `hydrate` replaces the map through `clear()` +
/// `addAll()` (governance-gated), and `project` snapshots on every
/// tissue pulse.
final class MemoryTissueMap<K, V> with _MemoryForwarder<Map<K, V>>
    implements MemoryCell<Map<K, V>> {
  /// The specific tissue map being persisted. Private: the caller
  /// keeps its own typed reference.
  final TissueMap<K, V> _source;

  /// The underlying memory cell handling the durability logic.
  /// Private: the wrapper itself implements [MemoryCell].
  final MemoryCell<Map<K, V>> _memory;

  MemoryTissueMap._(this._source, this._memory);

  @override
  MemoryCell<Map<K, V>> get _delegate => _memory;

  /// Creates a [MemoryTissueMap] surface from an existing
  /// [MemoryCellNucleus], mirroring [MemoryCell.fromNucleus].
  ///
  /// Same discipline as [MemoryTissue.fromNucleus]: same-link views
  /// without [catalog], mix-and-match derivative views with it, and a
  /// partial catalog is fail-closed. The caller keeps its own typed
  /// [TissueMap] reference; the wrapper owns no public handles.
  factory MemoryTissueMap.fromNucleus(
    TissueMap<K, V> source,
    MemoryCellNucleus<Map<K, V>> nucleus, {
    Map<MemoryAction, Instruction<MemoryCell<Map<K, V>>, Pulse, Pulse>>?
        catalog,
  }) =>
      MemoryTissueMap._(
        source,
        MemoryCell<Map<K, V>>.fromNucleus(nucleus, catalog: catalog),
      );

  /// Creates and initializes a [MemoryTissueMap] with the prebuilt
  /// key-preserving lifecycle.
  static Future<MemoryTissueMap<K, V>> open<K, V>(
    TissueMap<K, V> source, {
    required MemoryRecord<Map<K, V>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final memory = await MemoryCell.open<Map<K, V>>(
      source,
      record: record,
      strategy: strategy,
      lifecycle: MemoryLifecycle<Map<K, V>>(
        read: () => _mapSnapshot(source),
        hydrate: (stored) {
          source
            ..clear()
            ..addAll(Map<K, V>.from(stored));
          return source.length == stored.length;
        },
        project: (_) => _mapSnapshot(source),
        mode: mode,
      ),
      infrastructure: infrastructure,
      governance: governance,
    );
    return MemoryTissueMap._(source, memory);
  }

  /// Opens and attaches in one call: map mutations persist
  /// automatically.
  static Future<MemoryTissueMap<K, V>> remember<K, V>(
    TissueMap<K, V> source, {
    required MemoryRecord<Map<K, V>> record,
    MemoryStrategy strategy = const MemoryStrategy(),
    MemoryOpenMode mode = MemoryOpenMode.load,
    MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
    MemoryGovernance governance = const MemoryGovernance(),
  }) async {
    final tissue = await open<K, V>(
      source,
      record: record,
      strategy: strategy,
      mode: mode,
      infrastructure: infrastructure,
      governance: governance,
    );
    try {
      await tissue.attach(source, project: (_) => _mapSnapshot(source));
    } catch (_) {
      await tissue.close();
      rethrow;
    }
    return tissue;
  }

  /// Creates a governed projection that keeps the [TissueMap] type.
  @override
  FutureOr<MemoryTissueMap<K, V>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    final result = _memory.deputy(
      ephemeralPolicy: ephemeralPolicy,
      context: context,
      testRule: testRule,
      synapses: synapses,
    );
    if (result is MemoryCell<Map<K, V>>) {
      return MemoryTissueMap._(_source, result);
    }
    return result.then((cell) => MemoryTissueMap._(_source, cell));
  }

  /// A read-only view sharing the delegate's runtime.
  @override
  MemoryTissueMap<K, V> get unmodifiable =>
      MemoryTissueMap._(_source, _memory.unmodifiable);
}

/// Builds a plain snapshot map from the tissue's keys.
Map<K, V> _mapSnapshot<K, V>(TissueMap<K, V> source) => {
      for (final key in source.keys) key: source[key] as V,
    };
