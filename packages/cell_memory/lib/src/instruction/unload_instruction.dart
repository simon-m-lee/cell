// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.unload] capability: flush, detach, stop emitting.
///
/// ### When to use
/// - **Standard Teardown**: the default handler — flushes a dirty value,
///   detaches the upstream wiring, and stops emitting while the durable
///   record remains.
/// - **Interposition**: subclass and override [handle] to observe or
///   gate unload commands.
/// - **Replacement**: override [unloadTurn] to own the teardown
///   contract.
///
/// ### How it works
/// [handle] enqueues [unloadTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes. The
/// flush barrier routes through the catalog's save capability, and the
/// unwiring through its detach capability.
///
/// ### Non-obvious
/// - **The flush runs even under the explicit policy** — unload is a
///   barrier, not a scheduled write.
class UnloadInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default unload instruction.
  UnloadInstruction();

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
      turn: () async => unloadTurn(host),
      future: future,
      token: token,
    );
    return null;
  }

  /// One teardown turn: flush-if-dirty, detach, stop emitting.
  Future<void> unloadTurn(MemoryCell<T> cell) async {
    final runtime = cell._nucleus.runtime;
    if (runtime.closed) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    if (runtime.closing) return;
    runtime.closing = true;
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    try {
      if (runtime.loaded && runtime.touched) {
        await cell._writeTurn();
      }
    } catch (e) {
      runtime.flushError = e;
    }
    await cell._detachTurn();
    runtime.loaded = false;
    cell._emit(memoryUnloaded<T>(
      source: cell,
      value: runtime.lastEmitted?.payload,
      revision: runtime.revision,
    ));
    runtime.closed = true;
    final flushError = runtime.flushError;
    if (flushError != null) {
      Error.throwWithStackTrace(flushError, StackTrace.current);
    }
  }
}
