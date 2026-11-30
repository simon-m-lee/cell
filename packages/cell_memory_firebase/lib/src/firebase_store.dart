// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';

import 'package:cell_memory/cell_memory.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// ignore: implementation_imports
import 'package:cell_memory/src/store_lifecycle.dart';

/// A [MemoryStore] over Cloud Firestore documents.
///
/// The path is fixed per signed-in user:
///
/// ```text
/// users / {uid} / cell_memory / {id}
/// ```
///
/// The app calls `Firebase.initializeApp` and resolves the signed-in user
/// before constructing this store; the store does neither, and it does not
/// read `FirebaseAuth.instance`. The uid is the Firebase Auth uid the
/// caller already has — rules still require the request token's uid to
/// equal that path segment. One store per session: the uid is fixed at
/// construction, so close the store (and its cells) on sign-out and build
/// a fresh one after the next sign-in.
///
/// Connectivity is load-bearing: reads use [Source.server] by default (no
/// silent stale-cache load; an offline read surfaces as
/// [MemoryIoException]), and writes are `runTransaction` calls that always
/// need the server. Offline edits are not queued — the caller decides what
/// to retry — and a transaction aborts after the configured timeout.
///
/// The store implements the shared store contract: every `write` sends a
/// [MemoryDraft] with an optional expected [MemoryVersion], the
/// compare-and-swap decision is the shared [MemoryCas.decide] rule engine
/// (run inside the transaction callback, so a blind `set` can never win a
/// lost race), and the committed [MemoryEnvelope] is returned — the
/// revision is assigned here, never by the caller.
///
/// v1 is request/response only: no snapshot listener (a listener would
/// echo), no `collectionGroup` query, and no offline-persistence toggling.
///
/// Firestore limits are load-bearing too: documents are capped at 1 MiB
/// (enforced here with a clear error), and one document sustains roughly
/// one write per second — prefer [firestoreWritePolicy] for cells fed by
/// fast pulse streams. `updatedAt` is the server timestamp on the wire;
/// the envelope returned to the caller carries the client-side stamp.
final class FirebaseMemoryStore implements MemoryStore {
  /// Creates a store for [uid] over [firestore].
  ///
  /// [uid] must be a non-empty Firebase Auth uid without `/`. An empty uid
  /// or one containing `/` throws [ArgumentError] before any request;
  /// other uid grammars are the auth provider's business and surface at
  /// request time.
  ///
  /// [readSource] selects the get source ([Source.server] by default: a
  /// load never silently returns stale cached state; pass [Source.cache] to
  /// opt back into cache reads).
  ///
  /// [transactionTimeout] and [transactionMaxAttempts] tune
  /// `runTransaction` (SDK defaults: 30 s, 5 attempts).
  FirebaseMemoryStore({
    required FirebaseFirestore firestore,
    required String uid,
    Source readSource = Source.server,
    Duration transactionTimeout = const Duration(seconds: 30),
    int transactionMaxAttempts = 5,
  })  : _firestore = firestore,
        _uid = uid,
        _readSource = readSource,
        _transactionTimeout = transactionTimeout,
        _transactionMaxAttempts = transactionMaxAttempts {
    if (uid.isEmpty || uid.contains('/')) {
      throw ArgumentError.value(
        uid,
        'uid',
        'uid must be a non-empty Firebase Auth uid without "/"',
      );
    }
  }

  /// The shared memory id grammar: `^[A-Za-z0-9._-]{1,128}$`, neither `.`
  /// nor `..`. Rejected before a request is sent.
  static final RegExp idPattern = MemoryIdGrammar.pattern;

  /// Firestore's maximum document size.
  static const int maxDocumentBytes = 1024 * 1024;

  final FirebaseFirestore _firestore;

  final String _uid;

  final Source _readSource;

  final Duration _transactionTimeout;

  final int _transactionMaxAttempts;

  final StoreLifecycle _lifecycle =
      StoreLifecycle('FirebaseMemoryStore is closed');

  @override
  String get name => 'firebase';

  @override
  MemoryStoreCapabilities get capabilities => const MemoryStoreCapabilities(
    crossProcessCas: true,
    serverClock: true,
    nativeTtl: false,
    recommendedPolicy: firestoreWritePolicy,
  );

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('users').doc(_uid).collection('cell_memory');

  DocumentReference<Map<String, dynamic>> _doc(String id) {
    MemoryIdGrammar.check(id);
    return _collection.doc(id);
  }

  /// One in-process serialisation chain per id, like the other stores:
  /// server transactions cover write/write and write/remove, and this
  /// chain covers the rest of the `MemoryStore` contract (reads and lists
  /// are ordered against the operations that started before them).
  final Map<String, Future<void>> _chains = {};

  Future<T> _perId<T>(String id, Future<T> Function() run) {
    final previous = _chains[id] ?? Future<void>.value();
    final completer = previous.then((_) => run());
    final chain = completer.then<void>((_) {}, onError: (_) {});
    _chains[id] = chain;
    chain.whenComplete(() {
      if (identical(_chains[id], chain)) _chains.remove(id);
    });
    return completer;
  }

  /// Whether [envelope] has expired at [now].
  bool _expired(MemoryEnvelope envelope, DateTime now) {
    final expiresAt = envelope.expiresAt;
    if (expiresAt == null) return false;
    return !expiresAt.isAfter(now);
  }

  @override
  Future<MemoryEnvelope?> read(String id) async {
    return _lifecycle.run(() => _perId(id, () async {
      try {
        final snapshot = await _doc(id).get(GetOptions(source: _readSource));
        if (!snapshot.exists) return null;
        final data = snapshot.data();
        if (data == null) {
          // A document that exists but has no data is corrupt, not absent:
          // treating it as absent would let the next write overwrite it.
          throw MemoryCorrupt('document for "$id" exists with null data');
        }
        final envelope = decodeDocument(id, data);
        if (_expired(envelope, DateTime.now().toUtc())) return null;
        return envelope;
      } on FirebaseException catch (e) {
        throw MemoryIoException(
          'firestore read failed (${e.code}): ${e.message}',
          cause: e,
          retryable: _retryable(e.code),
        );
      }
    }));
  }

  bool _retryable(String code) =>
      code == 'unavailable' || code == 'deadline-exceeded';

  @override
  Future<MemoryEnvelope> write(
    MemoryDraft draft, {
    MemoryVersion? expected,
  }) async {
    return _lifecycle.run(() => _perId(draft.id, () async {
      final ref = _doc(draft.id);
      // Encode exactly once, before any I/O: an unencodable payload (for
      // example a NaN) is a MemoryNotSerializable, never a raw
      // JsonUnsupportedObjectError from inside the transaction callback,
      // and the size guard fails with a clear error instead of a generic
      // invalid-argument from Firestore.
      final document = _encodeGuarded(draft);
      // Size guard: `FieldValue.serverTimestamp` and `Timestamp` are
      // not JSON-encodable, so measure with numeric placeholders —
      // accurate to within the few bytes of a timestamp's digits, which
      // is plenty for a guard whose purpose is a clear error instead of
      // a generic invalid-argument.
      final bytes = utf8.encode(jsonEncode({
        ...document,
        'updatedAt': 0,
        if (document.containsKey('expiresAt')) 'expiresAt': 0,
      })).length;
      if (bytes > maxDocumentBytes) {
        throw MemoryNotSerializable(
          'encoded document for "${draft.id}" is $bytes bytes; '
          'Firestore caps documents at $maxDocumentBytes bytes (1 MiB)',
        );
      }
      final now = DateTime.now().toUtc();
      try {
        // The handler reports every outcome as a plain return value —
        // success, MemoryConflict, or MemoryCorrupt — never as a thrown
        // Dart exception: `runTransaction` may run the callback more than
        // once, platform channels may wrap callback failures, and an
        // exception is not a clean "do not retry" signal. Outcomes are
        // translated back outside the transaction, so the failure type
        // survives.
        final outcome = await _firestore.runTransaction<Object?>(
          (transaction) async {
            final snapshot = await transaction.get(ref);
            MemoryEnvelope? stored;
            if (snapshot.exists) {
              final data = snapshot.data();
              if (data == null) {
                return MemoryCorrupt(
                    'document for "${draft.id}" exists with null data');
              }
              try {
                stored = decodeDocument(draft.id, data);
              } on MemoryCorrupt catch (error) {
                return error;
              }
              if (_expired(stored, now)) {
                // An expired row behaves as absent: the create wins and
                // the stale document is removed.
                transaction.delete(ref);
                stored = null;
              }
            }
            final decision = MemoryCas.decide(
              stored: stored,
              draft: draft,
              expected: expected,
              updatedAt: now,
            );
            switch (decision) {
              case MemoryCasCommit(:final nextRevision):
                final committed = MemoryEnvelope(
                  id: draft.id,
                  revision: nextRevision,
                  generation:
                      draft.generation ?? MemoryEnvelope.mintGeneration(),
                  updatedAt: now,
                  expiresAt: draft.expiresAt,
                  codec: draft.codec,
                  codecVersion: draft.codecVersion,
                  payload: draft.payload,
                  sourceCellId: draft.sourceCellId,
                  meta: draft.meta,
                );
                transaction.set(ref, encodeDocument(committed));
                return committed;
              case MemoryCasAlreadyApplied(:final stored):
                return stored;
              case MemoryCasConflict(:final stored):
                return MemoryConflict(expected: expected, stored: stored);
            }
          },
          timeout: _transactionTimeout,
          maxAttempts: _transactionMaxAttempts,
        );
        if (outcome is MemoryEnvelope) return outcome;
        if (outcome is MemoryConflict) {
          // ignore: only_throw_errors
          throw outcome;
        }
        if (outcome is MemoryCorrupt) {
          // ignore: only_throw_errors
          throw outcome;
        }
        throw MemoryCorrupt(
            'firestore transaction returned an unknown outcome: $outcome');
      } on FirebaseException catch (e) {
        // permission-denied, unavailable, offline, deadline-exceeded, or
        // attempts exhausted. None of them is a conflict; none is retried
        // here.
        throw MemoryIoException(
          'firestore transaction failed (${e.code}): ${e.message}',
          cause: e,
          retryable: _retryable(e.code),
        );
      }
    }));
  }

  Map<String, dynamic> _encodeGuarded(MemoryDraft draft) {
    try {
      // A draft always encodes as a full document shape; the committed
      // envelope's revision is what the transaction assigns. Use a
      // placeholder revision of 0 for the wire shape — the transaction
      // re-encodes the committed envelope before `set`.
      return _encodeDocumentShape(
        id: draft.id,
        generation: draft.generation ?? MemoryEnvelope.mintGeneration(),
        revision: 0,
        expiresAt: draft.expiresAt,
        codec: draft.codec,
        codecVersion: draft.codecVersion,
        payload: draft.payload,
        sourceCellId: draft.sourceCellId,
        meta: draft.meta,
      );
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryNotSerializable(
        'payload of ${draft.payload.runtimeType} is not JSON-encodable: $e',
      );
    }
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) async {
    return _lifecycle.run(() => _perId(id, () async {
      final ref = _doc(id);
      try {
        final outcome = await _firestore.runTransaction<Object?>(
          (transaction) async {
            final snapshot = await transaction.get(ref);
            if (!snapshot.exists) return null;
            final data = snapshot.data();
            if (data == null) {
              return MemoryCorrupt(
                  'document for "$id" exists with null data');
            }
            final MemoryEnvelope stored;
            try {
              stored = decodeDocument(id, data);
            } on MemoryCorrupt catch (error) {
              return error;
            }
            if (_expired(stored, DateTime.now().toUtc())) {
              // An expired row is already logically absent; delete the
              // stale document and report success.
              transaction.delete(ref);
              return null;
            }
            if (ifVersion != null &&
                (stored.revision != ifVersion.revision ||
                    stored.generation != ifVersion.generation)) {
              return MemoryConflict(expected: ifVersion, stored: stored);
            }
            transaction.delete(ref);
            return null;
          },
          timeout: _transactionTimeout,
          maxAttempts: _transactionMaxAttempts,
        );
        if (outcome is MemoryConflict) {
          // ignore: only_throw_errors
          throw outcome;
        }
        if (outcome is MemoryCorrupt) {
          // ignore: only_throw_errors
          throw outcome;
        }
      } on FirebaseException catch (e) {
        throw MemoryIoException(
          'firestore transaction failed (${e.code}): ${e.message}',
          cause: e,
          retryable: _retryable(e.code),
        );
      }
    }));
  }

  @override
  Future<List<String>> list() async {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      // A settled snapshot: operations that entered before list() finish
      // first, so records are included or excluded as whole writes.
      await Future.wait(prior);
      return _listBody(includeExpired: false);
    });
  }

  /// Fail-closed list body: one id that fails the memory id grammar fails
  /// the whole call, returns nothing, and deletes nothing. Rules stop a
  /// normal client from creating such an id; they do not stop the Admin
  /// SDK or a document written before the rules were deployed, which is
  /// why list throws instead of filtering.
  Future<List<String>> _listBody({required bool includeExpired}) async {
    try {
      // v1 accepts the cost: a collection get downloads every document,
      // payloads included, and bills a read each. Expected cardinality
      // is small (one document per memory id per user); for large
      // catalogs, prefer a separate index collection. Rules are not
      // filters, so the query stays under `users/{uid}/cell_memory` and
      // never becomes a collection group.
      final snapshot =
          await _collection.get(GetOptions(source: _readSource));
      final bad = <String>[
        for (final doc in snapshot.docs)
          if (!MemoryIdGrammar.isValid(doc.id)) doc.id
      ]..sort();
      if (bad.isNotEmpty) {
        throw MemoryCorrupt('bad ids: ${bad.join(', ')}');
      }
      final ids = <String>[];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final envelope = decodeDocument(doc.id, data);
        if (!includeExpired && _expired(envelope, DateTime.now().toUtc())) {
          continue;
        }
        ids.add(doc.id);
      }
      return ids;
    } on FirebaseException catch (e) {
      throw MemoryIoException(
        'firestore list failed (${e.code}): ${e.message}',
        cause: e,
        retryable: _retryable(e.code),
      );
    }
  }

  @override
  Future<int> purgeExpired({DateTime? now}) async {
    final instant = (now ?? DateTime.now()).toUtc();
    // Captured before entering the run: waiting on the in-flight set
    // from inside the run would deadlock on this very operation.
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      try {
        final snapshot =
            await _collection.get(GetOptions(source: _readSource));
        var deleted = 0;
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final envelope = decodeDocument(doc.id, data);
          if (_expired(envelope, instant)) {
            await doc.reference.delete();
            deleted++;
          }
        }
        return deleted;
      } on FirebaseException catch (e) {
        throw MemoryIoException(
          'firestore purgeExpired failed (${e.code}): ${e.message}',
          cause: e,
          retryable: _retryable(e.code),
        );
      }
    });
  }

  @override
  Future<void> close() async => _lifecycle.close();

  @override
  String toString() =>
      'FirebaseMemoryStore(accepting: ${_lifecycle.accepting})';
}

/// A [MemoryWritePolicy] tuned for Cloud Firestore's per-document write
/// budget (roughly one sustained write per second): debounced at one
/// second, so a fast pulse stream coalesces into one transaction per quiet
/// period instead of contending on the same document.
const MemoryWritePolicy firestoreWritePolicy = MemoryWritePolicy(
  mode: MemoryWriteMode.debounced,
  debounce: Duration(seconds: 1),
);

/// Encodes an envelope into the Firestore document shape.
///
/// `payload` is **always** a JSON string on the wire — including `null`,
/// `[]`, and `{}` — so one rule covers every payload shape and a string
/// payload whose characters are `[1, 2]` cannot be confused with a list.
/// `updatedAt` is [FieldValue.serverTimestamp] on write: the envelope's
/// client-side `updatedAt` is discarded in favour of the server timestamp
/// (the file store keeps the client value; this backend does not). Null
/// `expiresAt`, `sourceCellId`, and `meta` are omitted.
Map<String, dynamic> encodeDocument(MemoryEnvelope envelope) =>
    _encodeDocumentShape(
      id: envelope.id,
      generation: envelope.generation,
      revision: envelope.revision,
      expiresAt: envelope.expiresAt,
      codec: envelope.codec,
      codecVersion: envelope.codecVersion,
      payload: envelope.payload,
      sourceCellId: envelope.sourceCellId,
      meta: envelope.meta,
    );

Map<String, dynamic> _encodeDocumentShape({
  required String id,
  required String generation,
  required int revision,
  DateTime? expiresAt,
  required String codec,
  required int codecVersion,
  required Object? payload,
  String? sourceCellId,
  Map<String, Object?>? meta,
}) =>
    {
      'schema': MemoryEnvelope.schemaVersion,
      'id': id,
      'revision': revision,
      'generation': generation,
      'updatedAt': FieldValue.serverTimestamp(),
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt),
      'codec': codec,
      'codecVersion': codecVersion,
      'payload': jsonEncode(JsonPayloadKey.canonical(payload)),
      if (sourceCellId != null) 'sourceCellId': sourceCellId,
      if (meta != null) 'meta': meta,
    };

/// Decodes a Firestore document back into a [MemoryEnvelope].
///
/// Strict, like the file envelope: unknown keys, a `schema` other than
/// the current one, an `id` that does not match the path segment, a
/// missing or non-string `payload`, a non-integer or non-positive
/// `revision`, a generation that does not match the 32-hex grammar, or
/// an invalid `updatedAt` throw [MemoryCorrupt] and do not delete the
/// document. A server [Timestamp] is converted to UTC; a [DateTime] is
/// accepted so test doubles may store one directly. `revision` accepts
/// only `int` (integral doubles are rejected) to match the file envelope
/// exactly.
MemoryEnvelope decodeDocument(String id, Map<String, dynamic> data) {
  const allowedKeys = {
    'schema',
    'id',
    'revision',
    'generation',
    'updatedAt',
    'expiresAt',
    'codec',
    'codecVersion',
    'payload',
    'sourceCellId',
    'meta',
  };
  final unknown =
      data.keys.where((key) => !allowedKeys.contains(key)).toList()..sort();
  if (unknown.isNotEmpty) {
    throw MemoryCorrupt(
        'document for "$id" has unknown keys: ${unknown.join(', ')}');
  }
  final schema = data['schema'];
  if (schema is! int || schema != MemoryEnvelope.schemaVersion) {
    throw MemoryCorrupt('document for "$id" has unsupported schema: $schema');
  }
  final docId = data['id'];
  if (docId != id) {
    throw MemoryCorrupt('document id "$docId" does not match path "$id"');
  }
  final revision = data['revision'];
  if (revision is! int || revision < 1) {
    throw MemoryCorrupt('document for "$id" has invalid revision: $revision');
  }
  final generation = data['generation'];
  if (generation is! String ||
      !MemoryEnvelope.generationPattern.hasMatch(generation)) {
    throw MemoryCorrupt(
        'document for "$id" generation must be 32 lowercase hex characters');
  }
  final codec = data['codec'];
  if (codec is! String || codec.isEmpty) {
    throw MemoryCorrupt('document for "$id" codec must be a non-empty string');
  }
  final codecVersion = data['codecVersion'];
  if (codecVersion is! int || codecVersion < 1) {
    throw MemoryCorrupt(
        'document for "$id" codecVersion must be a positive integer');
  }
  final payload = data['payload'];
  if (payload is! String) {
    throw MemoryCorrupt('document for "$id" payload must be a JSON string');
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(payload);
  } on FormatException catch (e) {
    throw MemoryCorrupt('document for "$id" payload is not JSON: $e');
  }
  final updatedAtRaw = data['updatedAt'];
  final DateTime updatedAt;
  if (updatedAtRaw is Timestamp) {
    updatedAt = updatedAtRaw.toDate().toUtc();
  } else if (updatedAtRaw is DateTime) {
    updatedAt = updatedAtRaw.toUtc();
  } else {
    throw MemoryCorrupt(
        'document for "$id" updatedAt must be a server timestamp, got '
        '${updatedAtRaw.runtimeType}');
  }
  final expiresAtRaw = data['expiresAt'];
  DateTime? expiresAt;
  if (expiresAtRaw is Timestamp) {
    expiresAt = expiresAtRaw.toDate().toUtc();
  } else if (expiresAtRaw is DateTime) {
    expiresAt = expiresAtRaw.toUtc();
  } else if (expiresAtRaw != null) {
    throw MemoryCorrupt(
        'document for "$id" expiresAt must be a server timestamp, got '
        '${expiresAtRaw.runtimeType}');
  }
  final sourceCellId = data['sourceCellId'];
  if (sourceCellId != null && sourceCellId is! String) {
    throw MemoryCorrupt('document for "$id" sourceCellId must be a string');
  }
  final meta = data['meta'];
  if (meta != null && meta is! Map) {
    throw MemoryCorrupt('document for "$id" meta must be a map');
  }
  Map<String, Object?>? typedMeta;
  if (meta != null) {
    typedMeta = <String, Object?>{};
    for (final entry in meta.entries) {
      final key = entry.key;
      if (key is! String) {
        throw MemoryCorrupt('document for "$id" meta keys must be strings');
      }
      typedMeta[key] = entry.value;
    }
  }

  return MemoryEnvelope(
    id: id,
    revision: revision,
    generation: generation,
    updatedAt: updatedAt,
    expiresAt: expiresAt,
    codec: codec,
    codecVersion: codecVersion,
    payload: decoded,
    sourceCellId: sourceCellId as String?,
    meta: typedMeta,
  );
}
