// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The durability context handed to a [SaveInstruction.writeTurn]
/// override.
///
/// This is the deep-replacement seam: everything one flush needs to own
/// the persistence contract — the record identity, the backend, the
/// codec, the durability rules, the live-source handles, the baseline
/// state, and the commit/adopt/suspend toolkit — without exposing the
/// cell's internals beyond this purpose-built façade.
///
/// ### How it works
/// The context is a live view: its state getters and setters read and
/// write the cell's [MemoryRuntime] directly, [emit]/[reportError]/
/// [scheduleWrite] are the cell's egress and scheduling plumbing, and
/// [adoptCommitted]/[adoptRemote]/[suspendConflict] are the standard
/// commit behaviors a custom flush can reuse.
///
/// ### Non-obvious
/// - **The context is per-turn and host-bound.** It is created around
///   the cell that runs the turn; on a deputy it still resolves the
///   shared runtime through the principal chain.
/// - **A custom flush owns the baseline.** If it does not call
///   [adoptCommitted] (or set the state handles itself), the cell
///   reports the record as unchanged.
/// - **The context stays behind the governance gate** — it is only
///   reachable from a [SaveInstruction] the catalog already vetted.
final class MemoryFlushContext<T> {
  MemoryFlushContext._(MemoryCell<T> cell) : _cell = cell;

  final MemoryCell<T> _cell;

  MemoryRuntime<T> get _runtime => _cell._nucleus.runtime;

  MemoryCellSlots<T> get _slots => _cell._nucleus.slots;

  /// The stable storage identity of the record.
  String get memoryId => _cell.memoryId;

  /// The persistence backend.
  MemoryStore get store => _slots.store;

  /// The value codec.
  MemoryCodec<T> get codec => _slots.codec;

  /// The write-through configuration.
  MemoryWritePolicy get policy => _slots.policy;

  /// The conflict strategy.
  MemoryConflictPolicy get onConflict => _slots.onConflict;

  /// The record's time-to-live, when set.
  Duration? get ttl => _slots.ttl;

  /// The metadata and expiry clock.
  MemoryClock get clock => _slots.clock;

  /// The live source read, when provided.
  T? Function()? get read => _slots.read;

  /// The hydrate callback, when provided.
  FutureOr<bool> Function(T value)? get hydrate => _slots.hydrate;

  /// The stored baseline revision; 0 before the first write.
  int get revision => _runtime.revision;

  set revision(int value) => _runtime.revision = value;

  /// The stored baseline generation; null before the first create.
  String? get generation => _runtime.generation;

  set generation(String? value) => _runtime.generation = value;

  /// The canonical payload key of the stored baseline.
  String? get baselineKey => _runtime.baselineKey;

  set baselineKey(String? value) => _runtime.baselineKey = value;

  /// Minted for a create that has not landed yet.
  String? get pendingGeneration => _runtime.pendingGeneration;

  set pendingGeneration(String? value) => _runtime.pendingGeneration = value;

  /// Counts accepted pulses; captured around reads, compared after.
  int get pulseCounter => _runtime.pulseCounter;

  set pulseCounter(int value) => _runtime.pulseCounter = value;

  /// Whether a pulse arrived since the last flush decision.
  bool get touched => _runtime.touched;

  set touched(bool value) => _runtime.touched = value;

  /// The stored row held while conflicted, when known.
  MemoryEnvelope? get conflict => _runtime.conflict;

  set conflict(MemoryEnvelope? value) => _runtime.conflict = value;

  /// The autosave latch: a fail conflict suspends scheduled writes.
  bool get saveSuspended => _runtime.saveSuspended;

  set saveSuspended(bool value) => _runtime.saveSuspended = value;

  /// The last failed write or ingress encoding; null after a success.
  Object? get lastError => _runtime.lastError;

  set lastError(Object? value) => _runtime.lastError = value;

  /// Encodes [value] with the record's codec.
  Object? encode(T? value) => _cell._encodeValue(value);

  /// The canonical payload key of [encoded].
  String payloadKey(Object? encoded) => _cell._payloadKey(encoded);

  /// Mints a fresh record generation.
  String mintGeneration() => _cell._mintGeneration();

  /// Reports [error] on the cell's error stream.
  void reportError(Object error) => _cell._reportError(error);

  /// Broadcasts [pulse] from the write engine.
  void emit(MemoryPulse<T> pulse) => _cell._emit(pulse);

  /// Schedules a write per the write policy.
  void scheduleWrite() => _cell._scheduleWrite();

  /// Commits [envelope] as the new baseline and emits `stored`.
  ///
  /// When the pulse counter moved while the write was in flight, the
  /// live value wins: the baseline is still adopted, no `stored` is
  /// emitted, and another flush is scheduled.
  void adoptCommitted(
    MemoryEnvelope envelope, {
    required String key,
    required int before,
  }) {
    final runtime = _runtime;
    runtime.revision = envelope.revision;
    runtime.generation = envelope.generation;
    runtime.baselineKey = key;
    runtime.pendingGeneration = null;
    runtime.lastError = null;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    final current = _slots.read;
    if (runtime.pulseCounter == before) {
      runtime.touched = false;
      final emitted = memoryStored<T>(
        source: _cell,
        value: current != null ? current() : null,
        revision: envelope.revision,
      );
      runtime.lastEmitted = emitted;
      _cell._emit(emitted);
    } else {
      _cell._scheduleWrite();
    }
  }

  /// Decodes the stored row, hydrates the source with it, and adopts
  /// the stored baseline (the adopt conflict policy and
  /// `resolve(takeRemote:)`).
  Future<Object?> adoptRemote(
    MemoryEnvelope stored, {
    required int before,
    required T? local,
  }) async {
    final runtime = _runtime;
    final slots = _slots;
    final T remote;
    try {
      remote = slots.codec.decode(
        stored.payload,
        fromVersion: stored.codecVersion,
      );
    } catch (e) {
      _cell._reportError(
          MemoryCorrupt('cannot decode the stored row of $memoryId: $e'));
      return suspendConflict(
          MemoryConflict(expected: null, stored: stored));
    }
    final accepted = await slots.hydrate!(remote);
    if (!accepted) {
      _cell._reportError(
          MemoryCorrupt('hydrate refused the stored value of $memoryId'));
      return suspendConflict(
          MemoryConflict(expected: null, stored: stored));
    }
    runtime.revision = stored.revision;
    runtime.generation = stored.generation;
    runtime.baselineKey = _cell._payloadKey(stored.payload);
    runtime.pendingGeneration = null;
    runtime.touched = false;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    runtime.lastError = null;
    _cell._emit(memoryResolved<T>(
      source: _cell,
      value: remote,
      revision: stored.revision,
    ));
    if (runtime.pulseCounter != before) {
      _cell._scheduleWrite();
    }
    return null;
  }

  /// Suspends autosave, reports the conflict, and completes the
  /// caller with the [MemoryConflict].
  Future<Object?> suspendConflict(MemoryConflict conflict) {
    final runtime = _runtime;
    runtime.conflict = conflict.stored;
    runtime.saveSuspended = true;
    _cell._reportError(conflict);
    final local = _slots.read != null ? _slots.read!() : null;
    _cell._emit(memoryConflicted<T>(
      source: _cell,
      value: local,
      revision: runtime.revision,
    ));
    return Future<Object?>.error(conflict);
  }
}
