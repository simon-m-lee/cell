// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.detach] capability: stop the upstream wiring.
///
/// ### When to use
/// - **Standard Unwiring**: the default handler — stops the observer
///   installed by `attach` and clears the wiring token.
/// - **Interposition**: subclass and override [handle] to observe or
///   gate detach commands.
/// - **Replacement**: override [detachTurn] to own the unwiring
///   contract.
///
/// ### How it works
/// [handle] enqueues [detachTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes.
/// `unload` and `close` route their unwiring through the catalog's
/// detach capability too.
///
/// ### Non-obvious
/// - **Detach is idempotent** — stopping an already-stopped observer is
///   not an error.
class DetachInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default detach instruction.
  DetachInstruction();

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
      turn: () async => detachTurn(host),
      future: future,
      token: token,
    );
    return null;
  }

  /// One unwiring turn: stop the observer and clear the wiring token.
  Future<void> detachTurn(MemoryCell<T> cell) async {
    final runtime = cell._nucleus.runtime;
    runtime.attachToken = null;
    final observer = runtime.observer;
    runtime.observer = null;
    runtime.attached = false;
    if (observer != null) {
      try {
        observer.stop();
      } catch (_) {
        // An already-stopped observer is fine; the wiring is gone
        // either way.
      }
    }
  }
}
