// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.save] capability: persistence and CAS logic.
///
/// ### When to use
/// - **Standard Persistence**: the default handler — reads the live
///   domain value, encodes it, and writes one compare-and-swap attempt
///   to the store.
/// - **Interposition**: subclass and override [handle] to add pre-save
///   validation, auditing, or transformations around the standard
///   flush.
/// - **Replacement**: override [writeTurn] to own the flush contract —
///   read, encode, CAS write, conflict routing, and retry. The
///   [MemoryFlushContext] hands the override the complete durability
///   toolkit: store, codec, rules, baseline handles, and the
///   commit/adopt/suspend behaviors.
///
/// ### How it works
/// [handle] builds one [MemoryFlushContext] for the host and enqueues
/// [writeTurn] on the runtime's mailbox, resuming the receptor
/// continuation exactly once when the turn completes. [writeTurn]
/// performs the codec round trip, the baseline comparison, and the CAS
/// write; a revision mismatch routes through the configured conflict
/// policy, and retryable IO failures retry per the write policy.
///
/// ### Non-obvious
/// - **The flush reads the domain now**, never the value from the pulse
///   that scheduled it.
/// - **Equal payload keys mean clean**: the same encoded value is never
///   rewritten.
/// - **A custom save instruction also owns the barrier flushes.** If
///   the catalog's save entry is not a [SaveInstruction], the cell's
///   internal flush paths skip the write.
class SaveInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default save instruction.
  SaveInstruction();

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
      turn: () async => writeTurn(
        host,
        MemoryFlushContext<T>._(host),
      ),
      future: future,
      token: token,
    );
    return null;
  }

  /// One flush: read the live source value, encode it, compare the
  /// canonical payload key against the baseline, and write when they
  /// differ.
  ///
  /// [cell] is the host running the turn; [flush] is the per-turn
  /// durability context — the complete toolkit for a custom
  /// implementation. [allowCreate] permits a create on a cell with no
  /// baseline and no touched pulse — only the [MemoryOpenMode.seed] and
  /// [MemoryOpenMode.loadOrSeed] open modes use it. A plain `save()` on
  /// a fresh cell is a no-op.
  Future<MemoryEnvelope?> writeTurn(
    MemoryCell<T> cell,
    MemoryFlushContext<T> flush, {
    bool allowCreate = false,
  }) async {
    final runtime = cell._nucleus.runtime;
    if (runtime.closed) {
      throw StateError('MemoryCell ${cell.memoryId} is closed');
    }
    if (runtime.saveSuspended) return null;
    final before = runtime.pulseCounter;
    final T? current;
    try {
      current = flush.read!();
    } catch (e) {
      flush.reportError(
          MemoryCorrupt('source read failed for ${cell.memoryId}: $e'));
      return null;
    }
    if (current == null && !flush.codec.acceptsNull) {
      flush.reportError(MemoryNotSerializable(
          'null is not serializable by ${flush.codec.name}'));
      return null;
    }
    final Object? encoded;
    try {
      encoded = flush.encode(current);
    } on MemoryNotSerializable catch (e) {
      flush.reportError(e);
      return null;
    } catch (e) {
      flush.reportError(MemoryCorrupt('value cannot be encoded as $T: $e'));
      return null;
    }
    final key = flush.payloadKey(encoded);
    if (key == runtime.baselineKey) {
      runtime.touched = false;
      runtime.lastError = null;
      return null;
    }
    if (runtime.baselineKey == null && !runtime.touched && !allowCreate) {
      return null;
    }
    final generation = runtime.generation ??
        (runtime.pendingGeneration ??= flush.mintGeneration());
    final draft = MemoryDraft(
      id: cell.memoryId,
      payload: encoded,
      codec: flush.codec.name,
      codecVersion: flush.codec.version,
      generation: generation,
      expiresAt: flush.ttl == null
          ? null
          : flush.clock.now().add(flush.ttl!),
    );
    final expected = runtime.revision == 0
        ? null
        : (revision: runtime.revision, generation: runtime.generation!);
    final epoch = runtime.writeEpoch;
    var attempt = 0;
    while (true) {
      if (runtime.writeEpoch != epoch) return null;
      try {
        final committed = await flush.store.write(
          draft,
          expected: expected,
        );
        if (runtime.writeEpoch != epoch) return null;
        flush.adoptCommitted(committed, key: key, before: before);
        return committed;
      } on MemoryConflict catch (conflict) {
        if (runtime.writeEpoch != epoch) return null;
        final handled = await _handleConflict(
          cell,
          flush,
          conflict,
          key: key,
          before: before,
          local: current,
        );
        if (handled == null) return null; // policy suspended the save
        if (handled is MemoryEnvelope) return handled;
        // The policy rebased and wants another attempt.
        continue;
      } on MemoryIoException catch (e) {
        if (runtime.writeEpoch != epoch) return null;
        if (e.retryable &&
            flush.policy.retry.attempts > 0 &&
            attempt < flush.policy.retry.attempts) {
          attempt++;
          await Future<void>.delayed(flush.policy.retry.interval);
          continue;
        }
        flush.reportError(e);
        flush.emit(memoryFailed<T>(
          source: cell,
          value: current,
          revision: runtime.revision,
        ));
        Error.throwWithStackTrace(e, StackTrace.current);
      }
    }
  }

  /// Routes a [MemoryConflict] through the conflict policy.
  ///
  /// Returns the committed envelope when the policy already resolved
  /// the race; `'retry'` when the baseline was rebased and the caller
  /// should attempt the write again; `null` when autosave is suspended
  /// (the `fail` policy, or a refused adopt).
  Future<Object?> _handleConflict(
    MemoryCell<T> cell,
    MemoryFlushContext<T> flush,
    MemoryConflict conflict, {
    required String key,
    required int before,
    required T? local,
  }) async {
    final runtime = cell._nucleus.runtime;
    final stored = conflict.stored;
    // Vanished row: a TTL-swept record is recreated once, never
    // resurrected forever.
    if (stored == null && runtime.revision > 0 && flush.ttl != null) {
      runtime.revision = 0;
      runtime.generation = null;
      runtime.baselineKey = null;
      runtime.pendingGeneration = null;
      return 'retry';
    }
    if (stored == null) {
      return flush.suspendConflict(conflict);
    }
    final policy = flush.onConflict;
    switch (policy) {
      case FailConflictPolicy():
        return flush.suspendConflict(conflict);
      case OverwriteConflictPolicy():
        runtime.revision = stored.revision;
        runtime.generation = stored.generation;
        runtime.baselineKey = flush.payloadKey(stored.payload);
        runtime.pendingGeneration = null;
        runtime.conflict = null;
        runtime.saveSuspended = false;
        return 'retry';
      case AdoptConflictPolicy():
        return flush.adoptRemote(stored, before: before, local: local);
      case MergeConflictPolicy(:final merge):
        final T remote;
        try {
          remote = flush.codec.decode(
            stored.payload,
            fromVersion: stored.codecVersion,
          );
        } catch (e) {
          flush.reportError(MemoryCorrupt(
              'cannot decode the stored row of ${cell.memoryId}: $e'));
          return flush.suspendConflict(conflict);
        }
        final Object? merged;
        try {
          merged = merge(local, remote);
        } catch (e) {
          flush.reportError(
              MemoryCorrupt('merge failed for ${cell.memoryId}: $e'));
          return flush.suspendConflict(conflict);
        }
        final accepted = await flush.hydrate!(merged as T);
        if (!accepted) {
          flush.reportError(MemoryCorrupt(
              'hydrate refused the merged value of ${cell.memoryId}'));
          return flush.suspendConflict(conflict);
        }
        runtime.revision = stored.revision;
        runtime.generation = stored.generation;
        runtime.baselineKey = flush.payloadKey(stored.payload);
        runtime.conflict = null;
        runtime.saveSuspended = false;
        return 'retry';
    }
  }
}
