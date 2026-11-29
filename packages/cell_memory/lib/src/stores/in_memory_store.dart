// Copyright (c)2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';

import '../envelope.dart';
import '../id.dart';
import '../store.dart';
import '../store_lifecycle.dart';

/// A volatile, in-memory implementation of [MemoryStore] using an internal [Map].
///
/// This store provides a fully compliant implementation of the storage interface,
/// including optimistic concurrency control (CAS) and idempotent retries,
/// without requiring persistent disk access.
///
/// ### When to use
/// - **Testing**: The primary test double used for verifying cell behavior and
///   storage logic.
/// - **Ephemeral State**: Suitable for application state that does not need to
///   persist across process restarts.
/// - **Replay Hosts**: Used in environments where history is replayed from a
///   master ledger into a volatile state to ensure backends remain synchronized.
///
/// ### How it works
/// - **Data Isolation**: Uses [jsonEncode] and [jsonDecode] to perform defensive
///   deep copies of every envelope. This ensures that the store never aliases
///   caller state; mutating an object after writing it has no effect on the store.
/// - **Per-ID Serialization**: Maintains a separate execution chain for every
///   unique ID. This ensures that concurrent writes to the same record are
///   processed serially, preventing race conditions.
/// - **Lifecycle Management**: Uses [StoreLifecycle] to manage admission control.
///   New operations are rejected immediately if the store is closed, while
///   in-flight operations are allowed to complete.
final class InMemoryMemoryStore implements MemoryStore {
  /// The internal table of stored envelopes, indexed by their unique ID.
  final Map<String, MemoryEnvelope> _entries = {};

  /// A map of futures representing the execution tail for each record ID.
  final Map<String, Future<void>> _chains = {};

  /// Manages the operational state (open/closed) of the store.
  final StoreLifecycle _lifecycle = StoreLifecycle('InMemoryMemoryStore is closed');

  /// Schedules a function to run at the end of the execution chain for a
  /// specific ID.
  ///
  /// ### How it works
  /// This method ensures serial access to a specific record. If multiple
  /// operations (e.g., two concurrent writes) target the same ID, they are
  /// queued. The execution chain itself is designed to never reject; errors
  /// are passed to the individual caller's future while allowing the next
  /// item in the chain to proceed.
  Future<T> _perId<T>(String id, Future<T> Function() run) {
    final previous = _chains[id] ?? Future<void>.value();
    final completer = previous.then((_) => run());

    // The chain itself must never reject or later work on the id would be
    // skipped; the returned future carries the error to the caller.
    final chain = completer.then<void>((_) {}, onError: (_) {});
    _chains[id] = chain;

    // Drop the entry once this link is the tail, so long-lived stores do
    // not grow a map entry per id touched.
    chain.whenComplete(() {
      if (identical(_chains[id], chain)) _chains.remove(id);
    });
    return completer;
  }

  /// Creates a defensive deep copy of an envelope.
  ///
  /// ### How it works
  /// Converts the envelope to JSON and back to a new object. This ensures that
  /// the store and the caller do not share references to the same underlying
  /// maps or lists, preserving data integrity.
  static MemoryEnvelope _copyOf(MemoryEnvelope envelope) =>
      MemoryEnvelope.fromJson(
          jsonDecode(jsonEncode(envelope.toJson())) as Map<String, Object?>);

  /// Retrieves a record from the store by its ID.
  ///
  /// ### How it works
  /// 1. Validates the ID structure via [MemoryIdGrammar].
  /// 2. Verifies the store is open via the lifecycle manager.
  /// 3. Accesses the record within the ID's serialized execution chain.
  /// 4. Returns a deep copy of the envelope to prevent external mutation.
  @override
  Future<MemoryEnvelope?> read(String id) async {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() => _perId(id, () async {
      final stored = _entries[id];
      return stored == null ? null : _copyOf(stored);
    }));
  }

  /// Writes an envelope to the store using optimistic concurrency control.
  ///
  /// ### How it works
  /// 1. **Idempotency Check**: If the provided envelope is identical to the
  ///    existing record, the write succeeds without performing any logic.
  /// 2. **CAS Validation**: Verifies that the `expectedRevision` matches the
  ///    current revision in the store.
  /// 3. **Generation Check**: Ensures that the record's lifecycle ID
  ///    (generation) has not changed unexpectedly.
  /// 4. **Commit**: Stores a deep copy of the envelope in the internal map.
  ///
  /// ### Errors
  /// Throws [MemoryConflict] if the revisions do not match or if a
  /// generation mismatch occurs.
  @override
  Future<void> write(MemoryEnvelope envelope,
      {required int expectedRevision}) async {
    MemoryIdGrammar.check(envelope.id);
    return _lifecycle.run(() => _perId(envelope.id, () async {
      final existing = _entries[envelope.id];
      if (MemoryStoreCas.isIdempotentRetry(
          existing, envelope, expectedRevision)) {
        return;
      }
      final storedRevision = existing?.revision ?? 0;
      MemoryStoreCas.checkRevision(storedRevision, expectedRevision,
          stored: existing);
      MemoryStoreCas.checkGeneration(existing, envelope, expectedRevision);
      MemoryStoreCas.checkNumbering(envelope, expectedRevision);
      _entries[envelope.id] = _copyOf(envelope);
    }));
  }

  /// Removes a record from the store.
  ///
  /// ### How it works
  /// Deletes the entry from the internal map within the record's serialized
  /// execution chain. This operation is idempotent; removing a non-existent
  /// ID does nothing and returns successfully.
  @override
  Future<void> remove(String id) async {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() => _perId(id, () async {
      _entries.remove(id);
    }));
  }

  /// Returns a snapshot list of all IDs currently stored in the memory store.
  ///
  /// ### How it works
  /// To ensure a settled snapshot, this method captures all currently in-flight
  /// operations and waits for them to complete before returning the list of keys.
  /// This guarantees that writes initiated before [list] are reflected in the result.
  @override
  Future<List<String>> list() async {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      // A settled snapshot: operations that entered before list() finish
      // first, so records are included or excluded as whole writes.
      await Future.wait(prior);
      return _entries.keys.toList(growable: false);
    });
  }

  /// Closes the store and prevents further operations.
  ///
  /// ### How it works
  /// Transitions the internal lifecycle state to closed. Subsequent calls to
  /// [read], [write], [remove], or [list] will throw a [StateError].
  @override
  Future<void> close() async => _lifecycle.close();
}