// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.attach] capability: wire the upstream domain.
///
/// ### When to use
/// - **Standard Wiring**: the default handler — installs a
///   `Cell.observe` on the upstream cell so every accepted domain pulse
///   is projected and adopted.
/// - **Interposition**: subclass and override [handle] to observe or
///   transform attach commands before they reach the turn.
/// - **Replacement**: override [attachTurn] to own the wiring contract.
///
/// ### How it works
/// [handle] enqueues [attachTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes. The
/// observer routes every domain pulse through the catalog's apply
/// capability — a custom [ApplyInstruction] also governs attached
/// ingress.
///
/// ### Non-obvious
/// - **Attaching twice throws `StateError`** — the turn latches the
///   wiring token.
class AttachInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default attach instruction.
  AttachInstruction();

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
      turn: () async => attachTurn(host, command.source!, command.project),
      future: future,
      token: token,
    );
    return null;
  }

  /// One wiring turn: install the upstream observer.
  Future<void> attachTurn(
    MemoryCell<T> cell,
    Cell upstream,
    T? Function(Pulse pulse)? project,
  ) async {
    final runtime = cell._nucleus.runtime;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    if (runtime.attached) {
      throw StateError('MemoryCell ${cell.memoryId} is already attached');
    }
    final token = Object();
    runtime.attachToken = token;
    final project_ =
        project ?? cell._nucleus.slots.project ?? cell._defaultProject;
    final observer = Cell.observe<Pulse<dynamic>>(
      source: upstream,
      effect: (pulse) {
        if (!identical(runtime.attachToken, token)) return;
        final adopted = cell._adopt(pulse, project_);
        if (adopted != null) cell._emit(adopted);
      },
    );
    runtime.observer = observer;
    runtime.attached = true;
  }
}
