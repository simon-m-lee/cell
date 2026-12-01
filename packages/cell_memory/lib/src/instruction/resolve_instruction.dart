// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.resolve] capability: conflict resolution.
///
/// ### When to use
/// - **Standard Resolution**: the default handler — applies a
///   [MemoryResolution] to the held conflict row.
/// - **Interposition**: subclass and override [handle] to observe or
///   route resolution commands before they reach the turn.
/// - **Replacement**: override [resolveTurn] to own the resolution
///   contract.
///
/// ### How it works
/// [handle] enqueues [resolveTurn] on the runtime's mailbox and resumes
/// the receptor continuation exactly once when the turn completes. The
/// turn rebases (keep local), adopts the stored row (take remote), or
/// merges per the resolution; rebases and merges re-enter the flush
/// through the catalog's save capability.
///
/// ### Non-obvious
/// - **A resolution with no held conflict is a no-op turn.**
/// - **Take-remote adopts the stored row through the flush context's
///   standard toolkit**, independent of the catalog's save entry.
class ResolveInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default resolve instruction.
  ResolveInstruction();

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
      turn: () async => resolveTurn(host, command.resolution!),
      future: future,
      token: token,
    );
    return null;
  }

  /// One resolution turn: rebase, adopt the stored row, or merge.
  Future<void> resolveTurn(
    MemoryCell<T> cell,
    MemoryResolution resolution,
  ) async {
    final runtime = cell._nucleus.runtime;
    final slots = cell._nucleus.slots;
    if (runtime.closed || runtime.closing) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    final stored = runtime.conflict;
    if (stored == null) return;
    switch (resolution) {
      case KeepLocalResolution():
        runtime.conflict = null;
        runtime.saveSuspended = false;
        await cell._writeTurn();
      case TakeRemoteResolution():
        await MemoryFlushContext<T>._(cell).adoptRemote(
          stored,
          before: runtime.pulseCounter,
          local: slots.read != null ? slots.read!() : null,
        );
      case MergeResolution(:final merge):
        final T? local =
            slots.read != null ? slots.read!() : null;
        final T remote;
        try {
          remote = slots.codec.decode(
            stored.payload,
            fromVersion: stored.codecVersion,
          );
        } catch (e) {
          throw MemoryCorrupt(
              'cannot decode the stored row of ${cell.memoryId}: $e');
        }
        final Object? merged;
        try {
          merged = merge(local, remote);
        } catch (e) {
          throw MemoryCorrupt('merge failed for ${cell.memoryId}: $e');
        }
        final accepted = await slots.hydrate!(merged as T);
        if (!accepted) {
          throw MemoryCorrupt(
              'hydrate refused the merged value of ${cell.memoryId}');
        }
        runtime.conflict = null;
        runtime.saveSuspended = false;
        await cell._writeTurn();
    }
  }
}
