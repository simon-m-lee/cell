// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// `FirebaseMemoryStore` against the scripted double. No network, no
// Firebase project, no Java. A green run here is NOT rules coverage; the
// Node harness in tool/rules is what evaluates `firestore.rules`.

import 'dart:convert';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_firestore.dart';

const String testGeneration = '0123456789abcdef0123456789abcdef';
const String testGenerationB = 'fedcba9876543210fedcba9876543210';

const uid = 'user-a';

FirebaseMemoryStore store(ScriptedFirestore db) =>
    FirebaseMemoryStore(firestore: db, uid: uid);

MemoryDraft draft(Object? payload,
        {String id = 'counter', String? generation}) =>
    MemoryDraft(
      id: id,
      payload: payload,
      codec: 'json',
      codecVersion: 1,
      generation: generation,
    );

Map<String, dynamic> docAt(
  int revision,
  Object? payload, {
  String id = 'counter',
  String codec = 'json',
  int codecVersion = 1,
  DateTime? expiresAt,
  Map<String, Object?>? meta,
}) =>
    {
      'schema': 2,
      'generation': testGeneration,
      'id': id,
      'revision': revision,
      'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 23)),
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt),
      'codec': codec,
      'codecVersion': codecVersion,
      'payload': jsonEncode(payload),
      if (meta != null) 'meta': meta,
    };

void main() {
  late ScriptedFirestore db;

  setUp(() {
    db = ScriptedFirestore();
  });

  group('read', () {
    test('a missing document returns null and creates nothing', () async {
      final s = store(db);
      expect(await s.read('counter'), isNull);
      expect(db.docs, isEmpty);
    });

    test('a hit returns the envelope with the JSON-decoded payload',
        () async {
      db.seed('user-a', 'counter', docAt(4, {'n': 4}));
      final s = store(db);
      final read = await s.read('counter');
      expect(read!.revision, 4);
      expect(read.generation, testGeneration);
      expect(read.payload, {'n': 4});
      expect(read.codec, 'json');
      expect(read.codecVersion, 1);
    });

    test('an expired row reads as absent', () async {
      db.seed(
        'user-a',
        'counter',
        docAt(4, 4, expiresAt: DateTime.now().subtract(const Duration(minutes: 1))),
      );
      final s = store(db);
      expect(await s.read('counter'), isNull);
    });

    test('a document with null data is MemoryCorrupt, not absent', () async {
      db.seed('user-a', 'counter', {});
      db.nullDataPaths.add('users/user-a/cell_memory/counter');
      final s = store(db);
      await expectLater(s.read('counter'), throwsA(isA<MemoryCorrupt>()));
    });

    test('permission-denied surfaces as a non-retryable MemoryIoException',
        () async {
      db.permissionDenied = true;
      final s = store(db);
      await expectLater(
        s.read('counter'),
        throwsA(isA<MemoryIoException>()
            .having((e) => e.retryable, 'retryable', isFalse)),
      );
    });
  });

  group('write', () {
    test('a create commits revision 1 and returns the committed envelope',
        () async {
      final s = store(db);
      final committed = await s.write(draft(42));
      expect(committed.revision, 1);
      expect(committed.generation, isNotNull);
      expect(committed.payload, 42);
      expect(committed.codec, 'json');
      final stored = db.docs['users/user-a/cell_memory/counter']!;
      expect(stored['revision'], 1);
      expect(stored['schema'], 2);
      expect(stored['payload'], jsonEncode(42));
    });

    test('a create carries a caller-supplied generation', () async {
      final s = store(db);
      final committed =
          await s.write(draft(1, generation: testGenerationB));
      expect(committed.generation, testGenerationB);
    });

    test('an update on the expected version commits the next revision',
        () async {
      db.seed('user-a', 'counter', docAt(2, 2));
      final s = store(db);
      final committed = await s.write(
        draft(3, generation: testGeneration),
        expected: (revision: 2, generation: testGeneration),
      );
      expect(committed.revision, 3);
      expect(db.docs['users/user-a/cell_memory/counter']!['revision'], 3);
    });

    test('a stale expected version conflicts and the winner remains',
        () async {
      db.seed('user-a', 'counter', docAt(3, 3));
      final s = store(db);
      await expectLater(
        s.write(
          draft(4, generation: testGeneration),
          expected: (revision: 2, generation: testGeneration),
        ),
        throwsA(isA<MemoryConflict>()),
      );
      expect(db.docs['users/user-a/cell_memory/counter']!['revision'], 3);
    });

    test('a lost response retried with equal content is alreadyApplied',
        () async {
      db.seed('user-a', 'counter', docAt(2, 5));
      final s = store(db);
      final setCallsBefore = db.setCalls;
      final committed = await s.write(
        draft(5, generation: testGeneration),
        expected: (revision: 1, generation: testGeneration),
      );
      expect(committed.revision, 2);
      expect(db.setCalls, setCallsBefore);
    });

    test('a create over an expired row wins and removes the stale document',
        () async {
      db.seed(
        'user-a',
        'counter',
        docAt(4, 4, expiresAt: DateTime.now().subtract(const Duration(minutes: 1))),
      );
      final s = store(db);
      final committed = await s.write(draft(9, generation: testGenerationB));
      expect(committed.revision, 1);
      expect(db.docs['users/user-a/cell_memory/counter']!['revision'], 1);
      expect(db.docs['users/user-a/cell_memory/counter']!['generation'],
          testGenerationB);
    });

    test('a create with expiresAt commits and reads until expiry',
        () async {
      final s = store(db);
      final committed = await s.write(MemoryDraft(
        id: 'counter',
        codec: 'json',
        codecVersion: 1,
        payload: 7,
        expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      ));
      expect(committed.revision, 1);
      expect(committed.expiresAt, isNotNull);
      expect((await s.read('counter'))!.payload, 7);
    });

    test('an unencodable payload is MemoryNotSerializable before I/O',
        () async {
      final s = store(db);
      await expectLater(
        s.write(draft(double.nan)),
        throwsA(isA<MemoryNotSerializable>()),
      );
      expect(db.docs, isEmpty);
    });

    test('an oversized document is MemoryNotSerializable with a clear error',
        () async {
      final s = store(db);
      await expectLater(
        s.write(draft(List.filled(1024 * 1024, 'x'))),
        throwsA(isA<MemoryNotSerializable>()),
      );
    });
  });

  group('remove', () {
    test('deletes the document and succeeds on a missing id', () async {
      db.seed('user-a', 'counter', docAt(2, 2));
      final s = store(db);
      await s.remove('counter');
      expect(db.docs, isEmpty);
      await s.remove('counter');
    });

    test('ifVersion guards the delete', () async {
      db.seed('user-a', 'counter', docAt(2, 2));
      final s = store(db);
      await expectLater(
        s.remove('counter', ifVersion: (revision: 1, generation: testGeneration)),
        throwsA(isA<MemoryConflict>()),
      );
      expect(db.docs, hasLength(1));
      await s.remove(
        'counter',
        ifVersion: (revision: 2, generation: testGeneration),
      );
      expect(db.docs, isEmpty);
    });
  });

  group('list / purgeExpired', () {
    test('list returns live ids and excludes expired rows', () async {
      db.seed('user-a', 'a', docAt(1, 1, id: 'a'));
      db.seed(
        'user-a',
        'b',
        docAt(1, 1, id: 'b', expiresAt: DateTime.now().subtract(const Duration(minutes: 1))),
      );
      final s = store(db);
      expect(await s.list(), ['a']);
    });

    test('list fails closed on an invalid id', () async {
      db.docs['users/user-a/cell_memory/bad/id'] = docAt(1, 1, id: 'bad/id');
      final s = store(db);
      await expectLater(s.list(), throwsA(isA<MemoryCorrupt>()));
    });

    test('purgeExpired deletes only expired rows and reports the count',
        () async {
      db.seed('user-a', 'a', docAt(1, 1, id: 'a'));
      db.seed(
        'user-a',
        'b',
        docAt(1, 1, id: 'b', expiresAt: DateTime.now().subtract(const Duration(minutes: 1))),
      );
      db.seed(
        'user-a',
        'c',
        docAt(1, 1, id: 'c', expiresAt: DateTime.now().add(const Duration(minutes: 1))),
      );
      final s = store(db);
      expect(await s.purgeExpired(), 1);
      expect(await s.list(), ['a', 'c']);
    });
  });

  group('contract surface', () {
    test('capabilities describe Firestore', () {
      final s = store(db);
      expect(s.name, 'firebase');
      expect(s.capabilities.crossProcessCas, isTrue);
      expect(s.capabilities.serverClock, isTrue);
      expect(s.capabilities.nativeTtl, isFalse);
      expect(s.capabilities.recommendedPolicy, isNotNull);
    });

    test('close is idempotent; later calls throw StateError', () async {
      final s = store(db);
      await s.close();
      await s.close();
      await expectLater(() => s.read('counter'), throwsA(isA<StateError>()));
      await expectLater(
        () => s.write(draft(1)),
        throwsA(isA<StateError>()),
      );
      await expectLater(() => s.remove('counter'), throwsA(isA<StateError>()));
    });
  });
}
