// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.load] capability: recovery and hydration.
///
/// ### When to use
/// - **Standard Recovery**: the default handler — reads the stored
///   envelope, adopts the baseline, and hydrates the domain cell.
/// - **Interposition**: subclass and override [handle] to observe loads,
///   rewrite the command, or run a side effect (e.g., telemetry) around
///   recovery.
/// - **Replacement**: override [loadTurn] to own the recovery contract.
///
/// ### How it works
/// [handle] enqueues [loadTurn] on the runtime's FIFO mailbox and
/// resumes the receptor continuation exactly once when the turn
/// completes. The turn reads the stored row, adopts its revision and
/// generation as the baseline, and hydrates the domain through the
/// cell's hydrate callback.
///
/// ### Non-obvious
/// - **A codec mismatch or an undecodable payload is `MemoryCorrupt`**;
///   a refused hydrate is reported the same way.
class LoadInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default load instruction.
  LoadInstruction();

  @override
  Pulse? handle(
    Pulse pulse, {
    MemoryCell<T>? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) {
    final host = cell!;
    host._enqueue(
      command: pulse.type as MemoryCommand<T>,
      turn: () async => loadTurn(host),
      future: future,
      token: token,
    );
    return null;
  }

  /// One recovery turn: read the store, adopt the baseline, and
  /// hydrate the domain.
  Future<LoadResult<T>> loadTurn(MemoryCell<T> cell) async {
    final runtime = cell._nucleus.runtime;
    final slots = cell._nucleus.slots;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    final before = runtime.pulseCounter;
    final envelope = await slots.store.read(cell.memoryId);
    if (runtime.closing) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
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
      throw MemoryCorrupt(
          'cannot decode stored payload for ${cell.memoryId}: $e');
    }
    // Adopt the baseline before hydration: even when the live value
    // wins, the store holds this row and every later write must count
    // from here.
    runtime.revision = envelope.revision;
    runtime.generation = envelope.generation;
    runtime.baselineKey = cell._payloadKey(envelope.payload);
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
            'hydrate refused the stored value of ${cell.memoryId}');
      }
      applied = true;
    }
    final emitted = memoryLoaded<T>(
      source: cell,
      value: restoredAsT,
      revision: envelope.revision,
    );
    runtime.lastEmitted = emitted;
    cell._emit(emitted);
    return LoadResult<T>(restored: restoredAsT, applied: applied);
  }
}
