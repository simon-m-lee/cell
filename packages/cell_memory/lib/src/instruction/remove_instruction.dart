// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.remove] capability: delete the durable record.
///
/// ### When to use
/// - **Standard Deletion**: the default handler — deletes the stored row
///   (optionally guarded by an expected version), clears the baseline,
///   and detaches the upstream wiring.
/// - **Interposition**: subclass and override [handle] to observe
///   deletions, audit them, or rewrite the `ifVersion` guard before the
///   turn runs.
/// - **Replacement**: override [removeTurn] to own the deletion
///   contract.
///
/// ### How it works
/// [handle] enqueues [removeTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes. The
/// unwiring routes through the catalog's detach capability.
///
/// ### Non-obvious
/// - **Removing does not close the cell** — a later load may hydrate it
///   again under a fresh generation.
class RemoveInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default remove instruction.
  RemoveInstruction();

  @override
  Pulse? handle(
    Pulse pulse, {
    MemoryCell<T>? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) {
    final host = cell!;
    final command = pulse.type as MemoryCommand<T>;
    host._enqueue(
      command: command,
      turn: () async => removeTurn(
        host,
        detach: command.detach,
        ifVersion: command.ifVersion,
      ),
      future: future,
      token: token,
    );
    return null;
  }

  /// One deletion turn: detach, delete the row, clear the baseline.
  Future<void> removeTurn(
    MemoryCell<T> cell, {
    required bool detach,
    MemoryVersion? ifVersion,
  }) async {
    final runtime = cell._nucleus.runtime;
    final slots = cell._nucleus.slots;
    if (runtime.closed) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    if (detach) await cell._detachTurn();
    final guard = ifVersion ??
        (runtime.revision > 0
            ? (revision: runtime.revision, generation: runtime.generation!)
            : null);
    await slots.store.remove(cell.memoryId, ifVersion: guard);
    runtime.revision = 0;
    runtime.generation = null;
    runtime.baselineKey = null;
    runtime.pendingGeneration = null;
    runtime.touched = false;
    runtime.conflict = null;
    runtime.saveSuspended = false;
    runtime.lastError = null;
    cell._emit(memoryRemoved<T>(
      source: cell,
      value: runtime.lastEmitted?.payload,
    ));
  }
}
