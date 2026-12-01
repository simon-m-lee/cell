// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'envelope.dart';

/// The lifecycle state of a memory cell's record.
///
/// [MemoryCell.snapshot] is a [MemorySnapshot]; this enum is the
/// snapshot's status axis.
enum MemoryStatus {
  /// No baseline: nothing stored and nothing loaded yet.
  unloaded,

  /// The stored record and the domain value agree.
  clean,

  /// A pulse was accepted and the write is still pending.
  dirty,

  /// A write is in flight.
  saving,

  /// The last write lost the compare-and-swap race and the conflict
  /// policy is `fail` (or hydration refused an adopt).
  conflicted,

  /// The last write failed with a non-conflict error.
  failed,

  /// The cell is closed.
  closed,
}

/// A point-in-time view of the record a [MemoryCell] owns.
///
/// Never a `T`: the domain cell owns the value. This snapshot carries
/// exactly the durable metadata — status, revision, generation, and
/// the flags the runtime maintains.
final class MemorySnapshot {
  /// Creates a snapshot.
  const MemorySnapshot({
    required this.status,
    this.revision = 0,
    this.generation,
    this.loaded = false,
    this.dirty = false,
    this.attached = false,
    this.lastError,
    this.conflict,
  });

  /// The lifecycle status.
  final MemoryStatus status;

  /// The stored revision; 0 until a write lands.
  final int revision;

  /// The stored generation; null until the first create.
  final String? generation;

  /// Whether `load()` has completed at least once.
  final bool loaded;

  /// Whether an accepted pulse is waiting to be written.
  final bool dirty;

  /// Whether an upstream observer is installed.
  final bool attached;

  /// The most recent error reported on `errors`, if any.
  final Object? lastError;

  /// The stored row held while conflicted, when known.
  final MemoryEnvelope? conflict;

  /// A snapshot with [status] and every field copied from this one.
  MemorySnapshot withStatus(MemoryStatus status) => MemorySnapshot(
    status: status,
    revision: revision,
    generation: generation,
    loaded: loaded,
    dirty: dirty,
    attached: attached,
    lastError: lastError,
    conflict: conflict,
  );

  @override
  bool operator ==(Object other) =>
      other is MemorySnapshot &&
          other.status == status &&
          other.revision == revision &&
          other.generation == generation &&
          other.loaded == loaded &&
          other.dirty == dirty &&
          other.attached == attached &&
          other.lastError == lastError &&
          identical(other.conflict, conflict);

  @override
  int get hashCode => Object.hash(
    status,
    revision,
    generation,
    loaded,
    dirty,
    attached,
    lastError,
    conflict,
  );

  @override
  String toString() =>
      'MemorySnapshot($status, revision: $revision, generation: $generation, '
      'loaded: $loaded, dirty: $dirty, attached: $attached)';
}

/// How a memory cell reacts when its write loses the compare-and-swap
/// race.
///
/// The default is [adopt] — but `adopt` needs a `hydrate` callback; a
/// cell constructed with `adopt` and no `hydrate` fails at
/// construction. Without `hydrate` the default is [fail].
sealed class MemoryConflictPolicy {
  /// Creates a conflict policy.
  const MemoryConflictPolicy();

  /// Report the conflict and suspend autosave until `resolve`.
  const factory MemoryConflictPolicy.fail() = FailConflictPolicy;

  /// Rebase onto the stored row and retry, at most three attempts.
  const factory MemoryConflictPolicy.overwrite() = OverwriteConflictPolicy;

  /// Decode the stored payload, hydrate the domain cell with it, and
  /// drop the local change (the default).
  const factory MemoryConflictPolicy.adopt() = AdoptConflictPolicy;

  /// Compute [merge](local, remote), hydrate, rebase, write.
  const factory MemoryConflictPolicy.merge(
    Object? Function(Object? local, Object? remote) merge,
  ) = MergeConflictPolicy;
}

/// The `fail` conflict policy.
final class FailConflictPolicy extends MemoryConflictPolicy {
  /// Creates the policy.
  const FailConflictPolicy();
}

/// The `overwrite` conflict policy.
final class OverwriteConflictPolicy extends MemoryConflictPolicy {
  /// Creates the policy.
  const OverwriteConflictPolicy();
}

/// The `adopt` conflict policy.
final class AdoptConflictPolicy extends MemoryConflictPolicy {
  /// Creates the policy.
  const AdoptConflictPolicy();
}

/// The `merge` conflict policy.
final class MergeConflictPolicy extends MemoryConflictPolicy {
  /// Creates the policy with the merge function.
  const MergeConflictPolicy(this.merge);

  /// Computes the merged value from the local and stored payloads.
  final Object? Function(Object? local, Object? remote) merge;
}

/// A manual conflict resolution: the same actions the conflict rules
/// take, performed by the caller through `resolve`.
sealed class MemoryResolution {
  /// Creates a resolution.
  const MemoryResolution();

  /// Keep the local value: rebase the baseline onto the stored row and
  /// write again.
  const factory MemoryResolution.keepLocal() = KeepLocalResolution;

  /// Drop the local value: hydrate the domain with the stored payload.
  const factory MemoryResolution.takeRemote() = TakeRemoteResolution;

  /// Hydrate the domain with [merge](local, remote) and write again.
  const factory MemoryResolution.merge(
    Object? Function(Object? local, Object? remote) merge,
  ) = MergeResolution;
}

/// Keep the local value and write it again.
final class KeepLocalResolution extends MemoryResolution {
  /// Creates the resolution.
  const KeepLocalResolution();
}

/// Drop the local value and hydrate the stored row.
final class TakeRemoteResolution extends MemoryResolution {
  /// Creates the resolution.
  const TakeRemoteResolution();
}

/// Hydrate the merged value and write it.
final class MergeResolution extends MemoryResolution {
  /// Creates the resolution with the merge function.
  const MergeResolution(this.merge);

  /// Computes the merged value from the local and stored payloads.
  final Object? Function(Object? local, Object? remote) merge;
}

/// The result of `MemoryCell.load()`.
final class LoadResult<T> {
  /// Creates a load result.
  const LoadResult({required this.restored, required this.applied});

  /// The value decoded from the store, when a record existed.
  final T? restored;

  /// Whether [restored] was hydrated into the domain cell.
  final bool applied;
}
