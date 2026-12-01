// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';
import 'dart:convert';

import 'package:cell_memory/cell_memory.dart';
import 'package:sqflite/sqflite.dart';

/// The Flutter SQLite backend for `cell_memory`.
///
/// One row per id in a single `memory_entry` table; the row's columns
/// are the envelope's fields and the compare-and-swap runs inside one
/// `BEGIN IMMEDIATE` transaction (`db.transaction(exclusive: true)`),
/// so a bare update can never masquerade as a compare. The generation
/// column joins the CAS so a stale writer from a previous record life
/// can never install a revision into the recreated history — the same
/// guard the shipped stores apply. The store runs the shared
/// `MemoryCas.decide` rule engine, exactly like `InMemoryMemoryStore`
/// and `FileMemoryStore`.
///
/// **Ownership.** [open] owns the connection; [close] is the only
/// close and is idempotent (a second close returns the first close's
/// future, and late calls throw `StateError`). One store per path per
/// process: a second [open] of a live path throws [StateError] before
/// it calls `openDatabase` again. Do not open the same path with your
/// own `openDatabase` while a store owns it.
///
/// **Migration.** `user_version` 2 is the current schema. Version 0
/// creates the table and stamps 2 in one transaction; version 1 was
/// the unpublished 0.1.0 pre-release shape and is rejected with
/// [MemoryCorrupt] (delete the file or migrate it by hand); anything
/// else is [MemoryCorrupt] — the store never `ALTER`s.
///
/// **Flutter only.** This package is built on `sqflite`; it does not
/// pretend to open a database on a CLI host. The pure-Dart VM backend
/// is a later `cell_memory_sqlite3`.
final class SqliteMemoryStore implements MemoryStore {
  SqliteMemoryStore._(this._db, this.path, this._clock);

  static const String _table = 'memory_entry';

  static const List<String> _rowColumns = [
    'id',
    'schema',
    'revision',
    'generation',
    'updated_at',
    'expires_at',
    'codec',
    'codec_version',
    'source_cell',
    'payload',
    'meta',
  ];

  /// The live stores by path. `sqflite` caches a connection per path
  /// anyway; this registry enforces the single-owner rule with a clear
  /// [StateError] before a second `openDatabase` is ever issued.
  static final Map<String, SqliteMemoryStore> _openByPath = {};

  /// Opens (or creates) the database at [path], runs the
  /// `user_version` migration, and returns the store that owns the
  /// connection.
  ///
  /// [clock] decides what "now" is for expiry; tests pass a
  /// [ManualMemoryClock], production takes the default.
  ///
  /// Migration table:
  ///
  /// | `user_version` | Action |
  /// |---|---|
  /// | 0 | Create the table and the index; set the version to 2 — one transaction |
  /// | 1 | The unpublished pre-release schema — throw [MemoryCorrupt] |
  /// | 2 | Nothing |
  /// | anything else | Throw [MemoryCorrupt] — never `ALTER` |
  static Future<SqliteMemoryStore> open({
    required String path,
    MemoryClock clock = const SystemMemoryClock(),
  }) async {
    if (_openByPath.containsKey(path)) {
      throw StateError('SqliteMemoryStore: path is already open: $path');
    }
    final store = SqliteMemoryStore._(await openDatabase(path), path, clock);
    _openByPath[path] = store;
    try {
      await store._migrate();
      return store;
    } catch (_) {
      // The caller gets the original error; a half-open path must not
      // stay registered or leak the connection.
      await store._db.close();
      _openByPath.remove(path);
      rethrow;
    }
  }

  final Database _db;

  /// The path this store owns.
  final String path;

  /// The store's clock, used to decide expiry.
  final MemoryClock _clock;

  final _SqliteLifecycle _lifecycle =
      _SqliteLifecycle('SqliteMemoryStore is closed');

  Future<void>? _closeFuture;

  @override
  String get name => 'sqlite';

  @override
  MemoryStoreCapabilities get capabilities => const MemoryStoreCapabilities(
        crossProcessCas: true,
        nativeTtl: true,
      );

  /// Creates the schema and stamps `user_version = 2` in one
  /// transaction; later versions never `ALTER` here.
  Future<void> _migrate() async {
    await _db.transaction((txn) async {
      final version = await txn.getVersion();
      switch (version) {
        case 0:
          await txn.execute('''
            CREATE TABLE IF NOT EXISTS $_table (
              id            TEXT PRIMARY KEY,
              schema        INTEGER NOT NULL,
              revision      INTEGER NOT NULL,
              generation    TEXT NOT NULL,
              updated_at    TEXT NOT NULL,
              expires_at    TEXT,
              codec         TEXT,
              codec_version INTEGER,
              source_cell   TEXT,
              payload       TEXT NOT NULL,
              meta          TEXT
            )
          ''');
          await txn.execute('''
            CREATE INDEX IF NOT EXISTS memory_entry_updated
              ON $_table (updated_at)
          ''');
          await txn.setVersion(2);
        case 1:
          throw MemoryCorrupt(
              'unsupported database user_version: 1 (the unpublished '
              '0.1.0 pre-release schema); delete the file or migrate it '
              'by hand');
        case 2:
          return;
        default:
          throw MemoryCorrupt(
              'unsupported database user_version: $version (expected 2)');
      }
    });
  }

  @override
  Future<MemoryEnvelope?> read(String id) {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() async {
      final rows = await _db.query(
        _table,
        columns: _rowColumns,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (rows.isEmpty) return null;
      final envelope = _rowToEnvelope(rows.single, id);
      if (_isExpired(envelope, _clock.now())) return null;
      return envelope;
    });
  }

  /// Compare-and-swap in one `BEGIN IMMEDIATE` transaction: the read and
  /// the write are the same transaction, so a bare update can never
  /// masquerade as a compare. The decision is the shared
  /// [MemoryCas.decide]; a refused write throws [MemoryConflict]
  /// carrying the row the store holds, and the transaction rolls back,
  /// so the row stays the winner's.
  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    MemoryIdGrammar.check(draft.id);
    return _lifecycle.run(() async {
      return _db.transaction((txn) async {
        final rows = await txn.query(
          _table,
          columns: _rowColumns,
          where: 'id = ?',
          whereArgs: [draft.id],
        );
        var existing =
            rows.isEmpty ? null : _rowToEnvelope(rows.single, draft.id);
        final now = _clock.now();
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
            final generation =
                draft.generation ?? MemoryEnvelope.mintGeneration();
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
            await txn.insert(
              _table,
              _rowFromEnvelope(committed),
              // The row physically present but expired (or the update
              // case) is a replace; the decide step already ran inside
              // this IMMEDIATE transaction, so nothing else can move
              // underneath it.
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            return committed;
          case MemoryCasAlreadyApplied(:final stored):
            return stored;
          case MemoryCasConflict(:final stored):
            throw MemoryConflict(expected: expected, stored: stored);
        }
      });
    });
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) {
    MemoryIdGrammar.check(id);
    return _lifecycle.run(() async {
      await _db.transaction((txn) async {
        final rows = await txn.query(
          _table,
          columns: _rowColumns,
          where: 'id = ?',
          whereArgs: [id],
        );
        if (rows.isEmpty) return;
        final stored = _rowToEnvelope(rows.single, id);
        if (_isExpired(stored, _clock.now())) {
          await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
          return;
        }
        if (ifVersion != null &&
            (stored.revision != ifVersion.revision ||
                stored.generation != ifVersion.generation)) {
          throw MemoryConflict(expected: ifVersion, stored: stored);
        }
        await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
      });
    });
  }

  @override
  Future<List<String>> list() {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      final rows = await _db.query(_table, columns: _rowColumns);
      final now = _clock.now();
      return [
        for (final row in rows)
          if (!_isExpired(_rowToEnvelope(row, row['id'] as String), now))
            row['id'] as String,
      ];
    });
  }

  @override
  Future<int> purgeExpired({DateTime? now}) {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      final instant = now ?? _clock.now();
      return _db.transaction((txn) async {
        final rows = await txn.query(_table, columns: _rowColumns);
        final expired = [
          for (final row in rows)
            if (_isExpired(_rowToEnvelope(row, row['id'] as String), instant))
              row['id'] as String,
        ];
        for (final id in expired) {
          await txn.delete(_table, where: 'id = ?', whereArgs: [id]);
        }
        return expired.length;
      });
    });
  }

  /// Closes the owned connection. Idempotent: a second [close] returns
  /// the first close's future; every later call throws [StateError] —
  /// the shipped store contract (C6).
  @override
  Future<void> close() {
    final inFlight = _closeFuture;
    if (inFlight != null) return inFlight;
    final future = _lifecycle.close().then((_) async {
      await _db.close();
      _openByPath.remove(path);
    });
    _closeFuture = future;
    return future;
  }

  static bool _isExpired(MemoryEnvelope envelope, DateTime now) {
    final expiresAt = envelope.expiresAt;
    if (expiresAt == null) return false;
    return !now.isBefore(expiresAt);
  }

  /// The canonical row for a committed envelope. The payload and meta
  /// columns are JSON text — a null envelope payload is the four
  /// characters `null`, never SQL NULL.
  static Map<String, Object?> _rowFromEnvelope(MemoryEnvelope envelope) => {
        'id': envelope.id,
        'schema': MemoryEnvelope.schemaVersion,
        'revision': envelope.revision,
        'generation': envelope.generation,
        'updated_at': envelope.updatedAt.toUtc().toIso8601String(),
        'expires_at': envelope.expiresAt?.toUtc().toIso8601String(),
        'codec': envelope.codec,
        'codec_version': envelope.codecVersion,
        'source_cell': envelope.sourceCellId,
        'payload': jsonEncode(envelope.payload),
        'meta': envelope.meta == null ? null : jsonEncode(envelope.meta),
      };

  /// Rebuilds the envelope from one row. A row whose `schema` is not
  /// the current schema version, whose `payload`/`meta` is not JSON,
  /// or whose envelope fields fail strict validation throws
  /// [MemoryCorrupt] and the row is left in place.
  MemoryEnvelope _rowToEnvelope(Map<String, Object?> row, String id) {
    final schema = row['schema'];
    if (schema is! int || schema != MemoryEnvelope.schemaVersion) {
      throw MemoryCorrupt('memory_entry schema for "$id" is $schema, '
          'expected ${MemoryEnvelope.schemaVersion}');
    }
    final payloadText = row['payload'];
    if (payloadText is! String) {
      throw MemoryCorrupt('memory_entry payload for "$id" is not text');
    }
    final Object? payload;
    try {
      payload = jsonDecode(payloadText);
    } on FormatException catch (error) {
      throw MemoryCorrupt('memory_entry payload for "$id" is not JSON: '
          '$error');
    }

    Object? meta;
    final metaText = row['meta'];
    if (metaText != null) {
      if (metaText is! String) {
        throw MemoryCorrupt('memory_entry meta for "$id" is not text');
      }
      try {
        meta = jsonDecode(metaText);
      } on FormatException catch (error) {
        throw MemoryCorrupt('memory_entry meta for "$id" is not JSON: '
            '$error');
      }
    }

    final json = <String, Object?>{
      'schema': schema,
      'id': id,
      'revision': row['revision'],
      'generation': row['generation'],
      'updatedAt': row['updated_at'],
      if (row['expires_at'] != null) 'expiresAt': row['expires_at'],
      'codec': row['codec'],
      'codecVersion': row['codec_version'],
      'payload': payload,
      if (row['source_cell'] != null) 'sourceCellId': row['source_cell'],
      if (meta != null) 'meta': meta,
    };
    try {
      return MemoryEnvelope.fromJson(json);
    } on MemoryCorrupt {
      rethrow;
    } catch (error) {
      throw MemoryCorrupt('cannot decode memory_entry "$id": $error');
    }
  }
}

/// The same admission barrier the shipped stores use: new calls are
/// admitted until [close]; the in-flight operations drain before close
/// completes; a late call throws [StateError]. [close] itself is
/// called exactly once by the owning store, which makes the barrier
/// idempotent at the store level.
final class _SqliteLifecycle {
  _SqliteLifecycle(this.closedMessage);

  final String closedMessage;

  bool _accepting = true;

  final List<Future<void>> _pending = [];

  /// The admitted in-flight operations, snapshotted for [list] and
  /// [purgeExpired] to await before reading.
  List<Future<void>> get inflight => List.of(_pending);

  Future<T> run<T>(Future<T> Function() op) {
    if (!_accepting) throw StateError(closedMessage);
    final done = Completer<void>();
    _pending.add(done.future); // synchronous, before op()
    Future<T> future;
    try {
      future = op();
    } catch (error, stack) {
      _finish(done);
      return Future.error(error, stack);
    }
    return future.whenComplete(() => _finish(done));
  }

  Future<void> close() {
    if (!_accepting) throw StateError(closedMessage);
    _accepting = false; // synchronous, before the wait
    return Future.wait(List<Future<void>>.of(_pending));
  }

  void _finish(Completer<void> done) {
    _pending.remove(done.future);
    if (!done.isCompleted) done.complete();
  }
}
