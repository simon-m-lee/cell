// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.close] capability: final flush and shutdown.
///
/// ### When to use
/// - **Standard Shutdown**: the default handler — flushes once, releases
///   an owned store, and stops emitting.
/// - **Interposition**: subclass and override [handle] to observe or
///   gate close commands.
/// - **Replacement**: override [closeTurn] to own the shutdown
///   contract.
///
/// ### How it works
/// [handle] enqueues [closeTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes. The
/// flush barrier routes through the catalog's save capability, and the
/// unwiring through its detach capability.
///
/// ### Non-obvious
/// - **Close is idempotent**, including two calls made before the first
///   turn runs.
class CloseInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default close instruction.
  CloseInstruction();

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
      turn: () async => closeTurn(host),
      future: future,
      token: token,
    );
    return null;
  }

  /// One shutdown turn: flush, detach, release the store, stop.
  Future<void> closeTurn(MemoryCell<T> cell) async {
    final runtime = cell._nucleus.runtime;
    final slots = cell._nucleus.slots;
    if (runtime.closed && runtime.storeReleased) return;
    runtime.closing = true;
    runtime.writeEpoch++;
    runtime.debounce?.cancel();
    runtime.maxWait?.cancel();
    await (runtime.writeFuture ?? Future<void>.value());
    try {
      if (!runtime.closed && runtime.loaded && runtime.touched) {
        await cell._writeTurn();
      }
    } catch (e) {
      runtime.flushError ??= e;
    }
    await cell._detachTurn();
    runtime.closed = true;
    if (slots.ownsStore) {
      await slots.store.close();
    }
    await runtime.releaseStore();
    final flushError = runtime.flushError;
    if (flushError != null) {
      runtime.flushError = null;
      Error.throwWithStackTrace(flushError, StackTrace.current);
    }
  }
}
