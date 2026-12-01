// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:io';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory/cell_memory_io.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The 1.0.1 store contract: the shared C1-C8 conformance clauses (the
/// same cases `cell_memory`'s battery runs for the in-memory and file
/// stores — package URIs cannot reach another package's test files, so
/// the battery is mirrored here) plus the SQLite-specific row cases.
/// Every database here is a real SQLite database run by the FFI factory —
/// never a fake `Database`.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Opens a store on a fresh in-memory database and arranges for it to
  /// be closed even when an assertion fails (the path registry and the
  /// sqflite cache are process-global).
  Future<SqliteMemoryStore> openStore({MemoryClock? clock}) async {
    final store = await SqliteMemoryStore.open(
      path: inMemoryDatabasePath,
      clock: clock ?? const SystemMemoryClock(),
    );
    addTearDown(() async {
      try {
        await store.close();
      } on StateError {
        // Already closed by the test itself.
      }
    });
    return store;
  }

  group('SqliteMemoryStore', () {
    MemoryDraft draft(
      String id,
      Object? payload, {
      String? generation,
      int codecVersion = 1,
      String codec = 'json',
      String? sourceCellId,
      DateTime? expiresAt,
      Map<String, Object?>? meta,
    }) =>
        MemoryDraft(
          id: id,
          generation: generation,
          codec: codec,
          codecVersion: codecVersion,
          payload: payload,
          sourceCellId: sourceCellId,
          expiresAt: expiresAt,
          meta: meta,
        );

    test('open creates the table and sets user_version to 2', () async {
      await openStore();
      final raw = await databaseFactory.openDatabase(inMemoryDatabasePath);
      expect(await raw.getVersion(), 2);
      final tables = await raw.query('sqlite_master',
          columns: ['name'], where: "type = 'table' AND name = 'memory_entry'");
      expect(tables, hasLength(1));
    });

    test(
        'opening a database with any other user_version throws '
        'MemoryCorrupt', () async {
      final dir = await Directory.systemTemp.createTemp('cell_sqlite_v');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/memory.db';
      final raw = await databaseFactory.openDatabase(path);
      await raw.setVersion(3);
      await raw.close();
      await expectLater(
        SqliteMemoryStore.open(path: path),
        throwsA(isA<MemoryCorrupt>()),
      );

      final preRelease = await databaseFactory.openDatabase('$path.prerelease');
      await preRelease.setVersion(1);
      await preRelease.close();
      await expectLater(
        SqliteMemoryStore.open(path: '$path.prerelease'),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('a Map payload with source cell and meta survives write then read',
        () async {
      final store = await openStore();
      final committed = await store.write(draft(
        'alpha',
        {
          'a': 1,
          'b': [2, 3],
        },
        sourceCellId: 'kiosk.orders',
        meta: {'owner': 'a'},
      ));
      final back = await store.read('alpha');
      expect(back, isNotNull);
      expect(back!.id, committed.id);
      expect(back.revision, committed.revision);
      expect(back.generation, committed.generation);
      expect(back.codec, committed.codec);
      expect(back.codecVersion, committed.codecVersion);
      expect(back.sourceCellId, 'kiosk.orders');
      expect(back.meta, {'owner': 'a'});
      expect(back.payload, {
        'a': 1,
        'b': [2, 3],
      });
    });

    test('a List payload survives as JSON text', () async {
      final store = await openStore();
      await store.write(draft('beta', [
        1,
        'two',
        null,
        {'k': 'v'},
      ]));
      final back = await store.read('beta');
      expect(back!.payload, [
        1,
        'two',
        null,
        {'k': 'v'},
      ]);
      final raw = await databaseFactory.openDatabase(inMemoryDatabasePath);
      final rows = await raw.query('memory_entry',
          columns: ['payload'], where: 'id = ?', whereArgs: ['beta']);
      expect(rows.single['payload'], isA<String>());
      expect(rows.single['payload'], isNot(contains('Firestore')));
    });

    test('a null payload is the JSON token null, not SQL NULL', () async {
      final store = await openStore();
      await store.write(draft('gamma', null));
      expect((await store.read('gamma'))!.payload, isNull);
      final raw = await databaseFactory.openDatabase(inMemoryDatabasePath);
      final rows =
          await raw.rawQuery("SELECT payload, payload IS NULL AS is_null "
              "FROM memory_entry WHERE id = 'gamma'");
      expect(rows.single['payload'], 'null');
      expect(rows.single['is_null'], 0);
    });

    test('reading a missing id returns null and inserts no row', () async {
      final store = await openStore();
      expect(await store.read('ghost'), isNull);
      expect(await store.list(), isEmpty);
    });

    test('the first write installs revision 1 and returns the envelope',
        () async {
      final store = await openStore();
      final committed = await store.write(draft('first', 7));
      expect(committed.revision, 1);
      expect((await store.read('first'))!.payload, 7);
    });

    test(
        'compare-and-swap: the second stale writer gets MemoryConflict '
        'and the row stays the winner\'s', () async {
      final store = await openStore();
      var generation = '';
      for (var r = 1; r <= 4; r++) {
        final committed = await store.write(
          draft('cart', 'payload-$r',
              generation: generation.isEmpty ? null : generation),
          expected: r == 1
              ? null
              : (revision: r - 1, generation: generation),
        );
        generation = committed.generation;
      }
      await store.write(draft('cart', 'the-winner', generation: generation),
          expected: (revision: 4, generation: generation));
      await expectLater(
        store.write(draft('cart', 'the-loser', generation: generation),
            expected: (revision: 4, generation: generation)),
        throwsA(isA<MemoryConflict>()
            .having((c) => c.expected, 'expected',
                (revision: 4, generation: generation))
            .having((c) => c.stored?.revision, 'stored revision', 5)),
      );
      expect((await store.read('cart'))!.payload, 'the-winner');
    });

    test(
        'a retry of the committed record is a no-op: the revision does '
        'not bump', () async {
      final store = await openStore();
      final first = await store.write(draft('retry', 'same'));
      await store.write(draft('retry', 'same', generation: first.generation),
          expected: (revision: 1, generation: first.generation));
      final retried = await store.write(
        draft('retry', 'same', generation: first.generation),
        expected: (revision: 1, generation: first.generation),
      );
      expect(retried.revision, 2);
      final raw = await databaseFactory.openDatabase(inMemoryDatabasePath);
      final rows = await raw.query('memory_entry',
          columns: ['updated_at'], where: 'id = ?', whereArgs: ['retry']);
      expect(rows, hasLength(1));
    });

    test('remove deletes the row; a second remove succeeds', () async {
      final store = await openStore();
      await store.write(draft('gone', 1));
      await store.remove('gone');
      expect(await store.read('gone'), isNull);
      await store.remove('gone'); // missing id is success
      expect(await store.list(), isEmpty);
    });

    test('remove(ifVersion) refuses a stale version and leaves the row',
        () async {
      final store = await openStore();
      final committed = await store.write(draft('kept', 1));
      await expectLater(
        store.remove('kept',
            ifVersion: (revision: 7, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      expect(await store.read('kept'), isNotNull);
    });

    test(
        'a row whose payload is not JSON throws MemoryCorrupt on read '
        'and the row remains', () async {
      final store = await openStore();
      final raw = await databaseFactory.openDatabase(inMemoryDatabasePath);
      await raw.insert('memory_entry', {
        'id': 'bad',
        'schema': 2,
        'revision': 1,
        'generation': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        'updated_at': '2026-01-02T03:04:05.000Z',
        'codec': 'json',
        'codec_version': 1,
        'payload': '{',
      });
      await expectLater(
        store.read('bad'),
        throwsA(isA<MemoryCorrupt>()),
      );
      final rows = await raw.query('memory_entry',
          columns: ['id'], where: 'id = ?', whereArgs: ['bad']);
      expect(rows, hasLength(1));
    });

    test(
        'hostile ids are rejected with ArgumentError before any '
        'statement runs', () async {
      final store = await openStore();
      for (final id in ['../x', 'a/b']) {
        // The id check throws synchronously, before a future exists.
        expect(() => store.write(draft(id, 1)), throwsArgumentError);
        expect(() => store.read(id), throwsArgumentError);
        expect(() => store.remove(id), throwsArgumentError);
      }
      expect(await store.list(), isEmpty);
    });

    test(
        'a second close returns the first close future and later calls '
        'throw StateError', () async {
      final store = await openStore();
      final firstClose = store.close();
      final secondClose = store.close();
      expect(identical(firstClose, secondClose), isTrue);
      await firstClose;
      await secondClose; // idempotent — completes, not throws
      expect(() => store.read('x'), throwsStateError);
      expect(() => store.list(), throwsStateError);
    });

    test(
        'a second open of a live path throws StateError before opening '
        'the database again', () async {
      final dir = await Directory.systemTemp.createTemp('cell_sqlite_owner');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/memory.db';
      final store = await SqliteMemoryStore.open(path: path);
      addTearDown(() => store.close());
      await expectLater(
        SqliteMemoryStore.open(path: path),
        throwsStateError,
      );
    });

    test('capabilities declare the cross-process CAS and native TTL',
        () async {
      final store = await openStore();
      expect(store.name, 'sqlite');
      expect(store.capabilities.crossProcessCas, isTrue);
      expect(store.capabilities.serverClock, isFalse);
      expect(store.capabilities.nativeTtl, isTrue);
      expect(store.capabilities.recommendedPolicy, isNull);
    });

    test(
        'the same fixture round-trips identically through '
        'FileMemoryStore', () async {
      final fixture = MemoryDraft(
        id: 'cart',
        generation: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        codec: 'identity',
        codecVersion: 3,
        payload: {
          'items': ['flat white', 'cold brew'],
          'count': 2,
        },
        sourceCellId: 'kiosk.orders',
        meta: {'owner': 'a'},
      );
      final store = await openStore();
      final sqliteBack = await store.write(fixture);

      final dir = await Directory.systemTemp.createTemp('cell_sqlite_file');
      addTearDown(() => dir.delete(recursive: true));
      final fileStore = FileMemoryStore.directory(dir);
      final fileBack = await fileStore.write(fixture);

      for (final field in [
        'id',
        'revision',
        'generation',
        'codec',
        'codecVersion',
        'sourceCellId',
        'meta',
      ]) {
        expect(_field(sqliteBack, field), _field(fileBack, field),
            reason: 'field $field must round-trip identically');
      }
      expect(sqliteBack.payload, fileBack.payload);
      await fileStore.close();
    });

    // ── conformance clauses C1-C8 (mirrored from cell_memory's battery) ──

    test('reads return defensive copies (payload aliasing is impossible)',
        () async {
      final store = await openStore();
      await store.write(draft('cart', [1, 2]));
      final read = await store.read('cart');
      (read!.payload as List).add(3);
      expect((await store.read('cart'))!.payload, [1, 2]);
    });

    test('a retry at the same expected revision commits the next revision',
        () async {
      final store = await openStore();
      final committed = await store.write(draft('cart', 1));
      final retried = await store.write(
        draft('cart', 1, generation: committed.generation),
        expected: (revision: 1, generation: committed.generation),
      );
      expect(retried.revision, 2);
    });

    test('the lost-response retry of a create is a successful no-op',
        () async {
      final store = await openStore();
      final committed = await store.write(draft('cart', 7));
      final retried = await store.write(
        draft('cart', 7, generation: committed.generation),
      );
      expect(retried.revision, 1);
      expect((await store.read('cart'))!.payload, 7);
    });

    test('a different payload against a stale expected version is a '
        'conflict, not a retry', () async {
      final store = await openStore();
      final committed = await store.write(draft('cart', 7));
      await expectLater(
        store.write(draft('cart', 8, generation: committed.generation),
            expected: (revision: 0, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      expect((await store.read('cart'))!.payload, 7);
    });

    test('revision 2 with a different generation at the right expected '
        'revision is MemoryConflict; the winner rides on the conflict',
        () async {
      final store = await openStore();
      final first = await store.write(draft('cart', 1));
      const other = 'fedcba9876543210fedcba9876543210';
      try {
        await store.write(draft('cart', 2, generation: other),
            expected: (revision: 1, generation: other));
        fail('expected MemoryConflict');
      } on MemoryConflict catch (conflict) {
        expect(conflict.stored!.generation, first.generation);
      }
      final read = await store.read('cart');
      expect(read!.revision, 1);
      expect(read.payload, 1);
    });

    test('remove, create a new life, advance it; the stale writer sends the '
        'old generation and conflicts', () async {
      final store = await openStore();
      await store.write(draft('cart', 1));
      await store.remove('cart');
      final b1 = await store.write(draft('cart', 10));
      await store.write(draft('cart', 11, generation: b1.generation),
          expected: (revision: 1, generation: b1.generation));
      await expectLater(
        store.write(draft('cart', 99),
            expected: (revision: 1, generation: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa')),
        throwsA(isA<MemoryConflict>()),
      );
      final read = await store.read('cart');
      expect(read!.revision, 2);
      expect(read.payload, 11);
      expect(read.generation, b1.generation);
    });

    test('a retry of the same content at the same revision commits the '
        'next revision', () async {
      final store = await openStore();
      final committed = await store.write(draft('cart', 5));
      await store.write(draft('cart', 5, generation: committed.generation),
          expected: (revision: 1, generation: committed.generation));
      final read = await store.read('cart');
      expect(read!.revision, 2);
      expect(read.payload, 5);
    });

    test('retry with the same payload and a new generation conflicts',
        () async {
      final store = await openStore();
      final committed = await store.write(draft('cart', 5));
      await expectLater(
        store.write(draft('cart', 5,
                generation: 'fedcba9876543210fedcba9876543210'),
            expected: (revision: 1,
                generation: 'fedcba9876543210fedcba9876543210')),
        throwsA(isA<MemoryConflict>()),
      );
      expect((await store.read('cart'))!.generation, committed.generation);
    });

    test('expired rows read as absent and a create succeeds over them',
        () async {
      final clock = ManualMemoryClock();
      final store = await openStore(clock: clock);
      await store.write(draft('cart', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      expect(await store.read('cart'), isNotNull);

      clock.advance(const Duration(minutes: 6));
      expect(await store.read('cart'), isNull);
      final recreated = await store.write(draft('cart', 2));
      expect(recreated.revision, 1);
    });

    test('expired rows are excluded from list and purgeExpired removes '
        'them', () async {
      final clock = ManualMemoryClock();
      final store = await openStore(clock: clock);
      await store.write(draft('a', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      await store.write(draft('b', 2));

      clock.advance(const Duration(minutes: 6));
      expect(await store.list(), ['b']);
      expect(await store.purgeExpired(), 1);
      expect(await store.list(), ['b']);
    });

    test('a stale writer after expiry conflicts instead of reviving the '
        'row', () async {
      final clock = ManualMemoryClock();
      final store = await openStore(clock: clock);
      final committed = await store.write(draft('cart', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      clock.advance(const Duration(minutes: 6));
      await expectLater(
        store.write(draft('cart', 2, generation: committed.generation),
            expected: (revision: 1, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
    });

    test('a new codec version round-trips through the envelope', () async {
      final store = await openStore();
      final committed =
          await store.write(draft('cart', 1, codecVersion: 99));
      expect(committed.codecVersion, 99);
      expect((await store.read('cart'))!.codecVersion, 99);
    });
  });
}

Object? _field(MemoryEnvelope envelope, String name) => switch (name) {
      'id' => envelope.id,
      'revision' => envelope.revision,
      'generation' => envelope.generation,
      'codec' => envelope.codec,
      'codecVersion' => envelope.codecVersion,
      'sourceCellId' => envelope.sourceCellId,
      'meta' => envelope.meta,
      _ => throw ArgumentError.value(name, 'name'),
    };
