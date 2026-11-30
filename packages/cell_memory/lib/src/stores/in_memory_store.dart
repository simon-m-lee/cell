// Copyright (c)2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';

import '../clock.dart';
import '../envelope.dart';
import '../id.dart';
import '../keyed_serializer.dart';
import '../store.dart';
import '../store_lifecycle.dart';

/// A volatile, in-memory implementation of [MemoryStore].
///
/// The reference implementation of the store contract: the full
/// conformance battery runs against this store first, and a driver
/// that disagrees with it is wrong.
///
/// ### When to use
/// - **Testing**: the primary test double for cell behavior.
/// - **Ephemeral state**: application state that does not need to
///   survive a restart.
/// - **Replay hosts**: history replayed from a master ledger into a
///   volatile state.
///
/// ### How it works
/// - **Isolation**: every envelope is deep-copied through a JSON round
///   trip, so the store never aliases caller state.
/// - **Serialization**: per-id FIFO chains via [KeyedSerializer].
/// - **Expiry**: rows past their `expiresAt` read as absent, writes
///   create over them, and [purgeExpired] removes them.
/// - **Lifecycle**: [StoreLifecycle] gates admission; close is
///   idempotent and drains.
final class InMemoryMemoryStore implements MemoryStore {
  /// The internal table of stored envelopes, indexed by id.
  final Map<String, MemoryEnvelope> _entries = {};

  /// The per-id execution chains.
  final KeyedSerializer _serializer = KeyedSerializer();

  /// The store's clock, used to decide expiry.
  final MemoryClock _clock;

  /// The admission barrier.
  final StoreLifecycle _lifecycle =
      StoreLifecycle('InMemoryMemoryStore is closed');

  /// Creates an in-memory store.
  ///
  /// [clock] decides what "now" is for expiry; tests pass a
  /// [ManualMemoryClock], production takes the default.
  InMemoryMemoryStore({MemoryClock clock = const SystemMemoryClock()})
      : _clock = clock;

  @override
  String get name => 'in-memory';

  @override
  MemoryStoreCapabilities get capabilities =>
      const MemoryStoreCapabilities(crossProcessCas: false, nativeTtl: true);

  @override
  Future<MemoryEnvelope?> read(String id) {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() => _serializer.run(id, () async {
      final stored = _entries[id];
      if (stored == null) return null;
      if (_isExpired(stored, _clock.now())) return null;
      return _copyOf(stored);
    }));
  }

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    MemoryIdGrammar.check(draft.id);
    return _lifecycle.run(() => _serializer.run(draft.id, () async {
      final now = _clock.now();
      var existing = _entries[draft.id];
      if (existing != null && _isExpired(existing, now)) {
        existing = null; // expired is equivalent to absent (C3)
      }
      final decision = MemoryCas.decide(
        stored: existing,
        draft: draft,
        expected: expected,
        updatedAt: now,
      );
      switch (decision) {
        case MemoryCasCommit(:final nextRevision):
          final generation = draft.generation ?? MemoryEnvelope.mintGeneration();
          final committed = MemoryEnvelope(
            id: draft.id,
            revision: nextRevision,
            generation: generation,
            updatedAt: now,
            expiresAt: draft.expiresAt,
            codec: draft.codec,
            codecVersion: draft.codecVersion,
            payload: draft.payload,
            sourceCellId: draft.sourceCellId,
            meta: draft.meta,
          );
          _entries[draft.id] = _copyOf(committed);
          return committed;
        case MemoryCasAlreadyApplied(:final stored):
          return _copyOf(stored);
        case MemoryCasConflict(:final stored):
          throw MemoryConflict(expected: expected, stored: stored);
      }
    }));
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() => _serializer.run(id, () async {
      final stored = _entries[id];
      if (stored == null) return;
      if (_isExpired(stored, _clock.now())) {
        _entries.remove(id);
        return;
      }
      if (ifVersion != null &&
          (stored.revision != ifVersion.revision ||
              stored.generation != ifVersion.generation)) {
        throw MemoryConflict(expected: ifVersion, stored: stored);
      }
      _entries.remove(id);
    }));
  }

  @override
  Future<List<String>> list() {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      final now = _clock.now();
      return [
        for (final entry in _entries.entries)
          if (!_isExpired(entry.value, now)) entry.key,
      ];
    });
  }

  @override
  Future<int> purgeExpired({DateTime? now}) {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      final instant = now ?? _clock.now();
      final expired = [
        for (final entry in _entries.entries)
          if (_isExpired(entry.value, instant)) entry.key,
      ];
      for (final id in expired) {
        _entries.remove(id);
      }
      return expired.length;
    });
  }

  @override
  Future<void> close() async => _lifecycle.close();

  static bool _isExpired(MemoryEnvelope envelope, DateTime now) {
    final expiresAt = envelope.expiresAt;
    if (expiresAt == null) return false;
    return !now.isBefore(expiresAt);
  }

  /// Creates a defensive deep copy of an envelope.
  static MemoryEnvelope _copyOf(MemoryEnvelope envelope) =>
      MemoryEnvelope.fromJson(
          jsonDecode(jsonEncode(envelope.toJson())) as Map<String, Object?>);
}
