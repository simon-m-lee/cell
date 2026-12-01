// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The five configuration objects of [MemoryCell.open].
///
/// The flat 19-parameter `open` signature is decomposed along the
/// framework's own seams: what is stored ([MemoryRecord]), how writes
/// and conflicts behave ([MemoryStrategy]), how the cell couples to the
/// live value ([MemoryLifecycle] plus [MemoryOpenMode]), which system
/// resources it runs on ([MemoryInfrastructure]), and how it is
/// governed ([MemoryGovernance]).
///
/// Every object is immutable. The four optional objects have `const`
/// default instances; [MemoryRecord] is not `const` because its
/// constructor validates the id against [MemoryIdGrammar] immediately.
library;

import 'dart:async';

import 'package:cell/cell.dart';

import 'clock.dart';
import 'codec.dart';
import 'id.dart';
import 'memory_action.dart';
import 'memory_snapshot.dart';
import 'policy.dart';
import 'scheduler.dart';
import 'store.dart';

/// The durable record a [MemoryCell] is opened around.
///
/// The record is the cell's identity: the stable [id] that locates the
/// row inside the [store], and the [codec] that translates between `T`
/// and the stored payload.
///
/// ### How it works
/// The constructor validates [id] with [MemoryIdGrammar], so an invalid
/// id fails where the record is built, not when `open` is awaited.
/// [MemoryCell.memoryId] exposes [id] after the open.
///
/// ### See also
/// - [MemoryCell.open] — consumes this record.
/// - [MemoryIdGrammar] — the stable-id law shared by every backend.
final class MemoryRecord<T> {
  /// Creates the durable record.
  ///
  /// ### Throws
  /// - [ArgumentError] if [id] violates [MemoryIdGrammar].
  MemoryRecord({
    required this.id,
    required this.store,
    required this.codec,
  }) {
    MemoryIdGrammar.check(id);
  }

  /// The stable, unique identifier used to locate the record within
  /// the [store]. Distinct from the cell's reactive `id`.
  final String id;

  /// The persistence backend the record lives in.
  final MemoryStore store;

  /// The translation layer used to serialize and deserialize [T].
  final MemoryCodec<T> codec;
}

/// The durability rules of a [MemoryCell]: when writes happen, how
/// conflicts resolve, and how long a stored record lives.
///
/// ### See also
/// - [MemoryWritePolicy] — the write-through timing rules.
/// - [MemoryConflictPolicy] — the compare-and-swap conflict strategy.
final class MemoryStrategy {
  /// Creates the strategy.
  ///
  /// [write] defaults to `const MemoryWritePolicy()` — the
  /// [MemoryWriteMode.immediate] mode — and [conflict] to the adopt
  /// policy.
  const MemoryStrategy({
    this.write = const MemoryWritePolicy(),
    this.conflict = const MemoryConflictPolicy.adopt(),
    this.ttl,
  });

  /// Defines how and when writes are flushed to the store.
  final MemoryWritePolicy write;

  /// The strategy used when the store's revision differs from the
  /// cell's local revision.
  final MemoryConflictPolicy conflict;

  /// An optional duration after which the stored record is considered
  /// expired.
  final Duration? ttl;
}

/// How a [MemoryCell] couples to the live value and to the store at
/// open time.
///
/// The three callbacks are the source coupling: [read] samples the live
/// value, [hydrate] applies a restored value back to the source cell,
/// and [project] selects what an incoming [Pulse] contributes. [mode]
/// is the open-time synchronization contract.
///
/// ### See also
/// - [MemoryCell.open] — consumes this object.
/// - [MemoryCell.attach] — the same coupling for a later upstream.
final class MemoryLifecycle<T> {
  /// Creates the lifecycle.
  ///
  /// [mode] defaults to [MemoryOpenMode.load].
  const MemoryLifecycle({
    this.read,
    this.hydrate,
    this.project,
    this.mode = MemoryOpenMode.load,
  });

  /// A function to retrieve the current value from the source cell.
  /// Required at [MemoryCell.open] when the source is not a [ValueCell].
  final T? Function()? read;

  /// A callback that applies a restored value from storage back to the
  /// source cell. Required by the adopt and merge conflict policies.
  final FutureOr<bool> Function(T value)? hydrate;

  /// A function that determines what data from an incoming [Pulse]
  /// should be stored.
  final T? Function(Pulse pulse)? project;

  /// The open-time synchronization mode.
  final MemoryOpenMode mode;
}

/// What [MemoryCell.open] does about the store before the returned
/// future completes.
///
/// The former `restore` × `persistInitial` boolean pair is replaced by
/// one closed set: every meaningful combination is one value, and the
/// invalid combinations do not exist.
enum MemoryOpenMode {
  /// Load the stored record first (`restore: true`); do not write when
  /// the store is empty (`persistInitial: false`). The default.
  load,

  /// Write the source's current state without loading
  /// (`restore: false`, `persistInitial: true`).
  seed,

  /// Load the stored record, and seed the initial state when the store
  /// is empty (`restore: true`, `persistInitial: true`).
  loadOrSeed,

  /// Perform no initial I/O (`restore: false`, `persistInitial: false`).
  /// Use with a later [MemoryCell.attach], or when the first write is
  /// driven entirely by ingress.
  dormant,
}

/// The system-level resources a [MemoryCell] runs on.
///
/// [scheduler] and [clock] are the test seams: `open` falls back to
/// [TimerScheduler] and [SystemMemoryClock] when either is null.
/// [ownsStore] transfers the [MemoryRecord.store]'s close to the cell.
final class MemoryInfrastructure {
  /// Creates the infrastructure.
  const MemoryInfrastructure({
    this.scheduler,
    this.clock,
    this.ownsStore = false,
    this.customCatalog,
  });

  /// Manages the timing of debounced or delayed writes; null selects
  /// the [TimerScheduler] default.
  final MemoryScheduler? scheduler;

  /// Provides the timestamps for metadata and expiration checks; null
  /// selects the [SystemMemoryClock] default.
  final MemoryClock? clock;

  /// If true, calling `close()` on the resulting cell also closes the
  /// [MemoryRecord.store].
  final bool ownsStore;

  /// Per-action instruction overrides merged over the default catalog
  /// at `MemoryCell.open`.
  ///
  /// Each entry replaces the default instruction for that
  /// [MemoryAction]; the other actions keep their defaults. The value
  /// type is the [Cell]-hosted [Instruction] shape, so an instruction
  /// built for any `MemoryCell<T>` — such as `MemoryInstructionBase`
  /// and its nine subclasses — slots in via covariance.
  ///
  /// ### Non-obvious
  /// - **Custom instructions stay behind the governance gate.** The
  ///   cell's test rule vets the command before the catalog runs, so an
  ///   override cannot bypass `deputy` narrowing.
  /// - **Entries must be memory-hosted.** `MemoryCell.open` casts each
  ///   entry back to its typed form at dispatch time; an [Instruction]
  ///   built for a plain [Cell] host fails that cast.
  final Map<MemoryAction, Instruction<Cell, Pulse, Pulse>>? customCatalog;
}

/// The governance surface of a [MemoryCell]: the quartet [MemoryCell.open]
/// and [MemoryCell.deputy] both declare.
///
/// The quartet constrains who acts ([context]), what is permitted
/// ([testRule]), how save completions propagate ([synapses]), and how
/// long emitted signals may live ([ephemeralPolicy]).
final class MemoryGovernance {
  /// Creates the governance; every field defaults to the framework's
  /// permissive production values.
  const MemoryGovernance({
    this.context = Context.system,
    this.testRule = TestCell.allowAll,
    this.synapses = Synapses.enabled,
    this.ephemeralPolicy,
  });

  /// The security authority and operational metadata.
  final Context context;

  /// A governance policy used to intercept or override behavior during
  /// testing.
  final TestCell testRule;

  /// The connectivity registry for the resulting cell, determining how
  /// signals (such as save completions) are propagated to downstream
  /// listeners.
  final Synapses synapses;

  /// Lifecycle constraints, such as Time-to-Live (TTL) or hop limits,
  /// for signals originating from this cell.
  final EphemeralPolicy? ephemeralPolicy;
}
