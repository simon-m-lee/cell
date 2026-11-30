// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert' show jsonEncode;
import 'dart:io';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory/cell_memory_io.dart';
import 'package:test/test.dart';

import 'support/harness.dart' show testGeneration;

import 'store_contract_suite.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cell_memory_test');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  runStoreContractSuite(
    'FileMemoryStore.directory',
    () {
      final dir = Directory(
          '${root.path}/contract_${DateTime.now().microsecondsSinceEpoch}');
      dir.createSync(recursive: true);
      return FileMemoryStore.directory(dir);
    },
    createWithClock: (clock) {
      final dir = Directory(
          '${root.path}/clock_${DateTime.now().microsecondsSinceEpoch}');
      dir.createSync(recursive: true);
      return FileMemoryStore.directory(dir, clock: clock);
    },
  );

  MemoryDraft draft(String id, Object? payload,
          {String? generation, DateTime? expiresAt}) =>
      MemoryDraft(
        id: id,
        generation: generation,
        codec: 'json',
        codecVersion: 1,
        payload: payload,
        expiresAt: expiresAt,
      );

  group('FileMemoryStore.directory', () {
    test('writes pretty JSON with the documented key order', () async {
      final clock = ManualMemoryClock()..set(DateTime.utc(2026, 11, 23));
      final store = FileMemoryStore.directory(root, clock: clock);
      await store.write(draft('cart', {'n': 1}, generation: testGeneration));
      final text = await File('${root.path}/cart.json').readAsString();
      final lines = text.split('\n');
      expect(lines[0].trim(), '{');
      expect(lines[1].trim(), '"schema": 2,');
      expect(lines[2].trim(), '"id": "cart",');
      expect(lines[3].trim(), '"revision": 1,');
      expect(lines[4].trim(), '"generation": "$testGeneration",');
      expect(lines[5].trim(), startsWith('"updatedAt": "2026-11-23T00:00:00'));
      expect(lines[6].trim(), '"codec": "json",');
      expect(lines[7].trim(), '"codecVersion": 1,');
      expect(lines[8].trim(), '"payload": {');
      await store.close();
    });

    test('no temp file remains after a commit', () async {
      final store = FileMemoryStore.directory(root);
      await store.write(draft('cart', 1));
      final leftovers = root
          .listSync()
          .where((e) => e is File && e.uri.pathSegments.last.endsWith('.tmp'))
          .toList();
      expect(leftovers, isEmpty);
      await store.close();
    });

    test('a lone temp file reads as absent and is swept by list', () async {
      final store = FileMemoryStore.directory(root);
      await File('${root.path}/ghost.json.deadbeef.tmp')
          .writeAsString('{"schema":2,"id":"ghost"}');
      expect(await store.read('ghost'), isNull);
      expect(await store.list(), isEmpty,
          reason: 'the unacknowledged temp is swept by list');
      await store.close();
    });

    test('invalid JSON throws MemoryCorrupt and is left in place', () async {
      final store = FileMemoryStore.directory(root);
      await File('${root.path}/broken.json').writeAsString('{not json');
      await expectLater(store.read('broken'), throwsA(isA<MemoryCorrupt>()));
      expect(File('${root.path}/broken.json').existsSync(), isTrue);
      await store.close();
    });

    test('invalid UTF-8 throws MemoryCorrupt', () async {
      final store = FileMemoryStore.directory(root);
      await File('${root.path}/bad.json').writeAsBytes([0xff, 0xfe, 0x00]);
      await expectLater(store.read('bad'), throwsA(isA<MemoryCorrupt>()));
      await store.close();
    });

    test('a schema-1 envelope is rejected as corrupt', () async {
      final store = FileMemoryStore.directory(root);
      await File('${root.path}/old.json').writeAsString(
        '{"schema":1,"id":"old","kind":"value","revision":1,'
        '"generation":"$testGeneration","updatedAt":"2026-01-01T00:00:00Z",'
        '"payload":1}',
      );
      await expectLater(store.read('old'), throwsA(isA<MemoryCorrupt>()));
      await store.close();
    });

    test('rejects hostile and Windows-reserved ids before any IO', () async {
      final store = FileMemoryStore.directory(root);
      for (final bad in [
        '../x',
        'a/b',
        r'a\b',
        '',
        '.',
        '..',
        'x' * 129,
        'CON',
        'con',
        'prn',
        'aux',
        'nul',
        'com1',
        'lpt9',
      ]) {
        expect(
          () => store.read(bad),
          throwsA(isA<ArgumentError>()),
          reason: 'id "$bad" must be rejected',
        );
      }
      expect(await root.list().toList(), isEmpty);
      await store.close();
    });

    test('round-trips a typed map with nested map, list, and JSON null',
        () async {
      final store = FileMemoryStore.directory(root);
      final payload = <String, Object?>{
        'name': 'cart',
        'nested': {'count': 3, 'tags': ['a', 'b']},
        'none': null,
      };
      await store.write(draft('typed', payload));
      final read = await store.read('typed');
      expect(read!.payload, payload);
      expect(read.payload, isA<Map<String, Object?>>());
      await store.close();
    });

    test('a directory file whose JSON id disagrees with the filename fails '
        'closed and stays in place', () async {
      final store = FileMemoryStore.directory(root);
      await File('${root.path}/a.json').writeAsString(jsonEncode(MemoryEnvelope(
        id: 'b',
        revision: 1,
        generation: testGeneration,
        updatedAt: DateTime.utc(2026, 1, 1),
        codec: 'json',
        codecVersion: 1,
        payload: 7,
      ).toJson()));
      await expectLater(store.read('a'), throwsA(isA<MemoryCorrupt>()));
      expect(File('${root.path}/a.json').existsSync(), isTrue,
          reason: 'the file is never deleted or rewritten');
      expect(await store.read('b'), isNull);
      await store.close();
    });

    test('case-distinct names are refused on case-sensitive filesystems',
        () async {
      final store = FileMemoryStore.directory(root);
      await store.write(draft('Cart', 1, generation: testGeneration));
      if (File('${root.path}/cart.json').existsSync()) {
        markTestSkipped('filesystem is case-insensitive; two distinct '
            'case-variants cannot exist');
        return;
      }
      await File('${root.path}/cart.json').writeAsString(jsonEncode(MemoryEnvelope(
        id: 'cart',
        revision: 1,
        generation: testGeneration,
        updatedAt: DateTime.utc(2026, 1, 1),
        codec: 'json',
        codecVersion: 1,
        payload: 2,
      ).toJson()));
      await expectLater(
        store.write(draft('cart', 3, generation: testGeneration)),
        throwsA(isA<MemoryCorrupt>()),
      );
      await expectLater(store.read('Cart'), throwsA(isA<MemoryCorrupt>()));
      await expectLater(store.list(), throwsA(isA<MemoryCorrupt>()));
      await store.close();
    });

    test('a bad id file fails list closed and deletes nothing', () async {
      final store = FileMemoryStore.directory(root);
      await store.write(draft('ok', 1, generation: testGeneration));
      await File('${root.path}/bad id.json').writeAsString(jsonEncode(MemoryEnvelope(
        id: 'bad id',
        revision: 1,
        generation: testGeneration,
        updatedAt: DateTime.utc(2026, 1, 1),
        codec: 'json',
        codecVersion: 1,
        payload: 2,
      ).toJson()));
      await expectLater(store.list(), throwsA(isA<MemoryCorrupt>()));
      expect(File('${root.path}/ok.json').existsSync(), isTrue);
      expect(File('${root.path}/bad id.json').existsSync(), isTrue);
      await store.close();
    });

    test('reopen reads the same envelope', () async {
      final store = FileMemoryStore.directory(root);
      final committed = await store.write(draft('a', 42));
      await store.close();

      final reopened = FileMemoryStore.directory(root);
      final read = await reopened.read('a');
      expect(read!.revision, committed.revision);
      expect(read.payload, 42);
      await reopened.close();
    });

    test('CAS conflict leaves the winner unchanged', () async {
      final store = FileMemoryStore.directory(root);
      final committed = await store.write(draft('a', 1));
      await expectLater(
        store.write(draft('a', 2),
            expected: (revision: 0, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      expect((await store.read('a'))!.payload, 1);
      await store.close();
    });

    test('list returns ids from *.json only and sweeps stale tmp files',
        () async {
      final store = FileMemoryStore.directory(root);
      await store.write(draft('a', 1));
      await store.write(draft('b', 2));
      await File('${root.path}/c.json.stale.tmp').writeAsString('partial');
      expect(await store.list(), unorderedEquals(['a', 'b']));
      expect(File('${root.path}/c.json.stale.tmp').existsSync(), isFalse,
          reason: 'list sweeps unacknowledged temp files');
      await store.close();
    });
  });
}
