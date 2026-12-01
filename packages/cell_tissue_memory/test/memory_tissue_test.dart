// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:test/test.dart';

/// Writes [payload] as a committed row for [id] using [codec]'s name
/// and version, so a later open decodes it as its own codec.
Future<void> seed<T>(
  MemoryStore store,
  String id,
  MemoryCodec<T> codec,
  Object? payload,
) =>
    store.write(MemoryDraft(
      id: id,
      payload: payload,
      codec: codec.name,
      codecVersion: codec.version,
    ));

void main() {
  group('MemoryTissue (collections)', () {
    test('openList restores the stored snapshot into the tissue', () async {
      final store = InMemoryMemoryStore();
      final codec = JsonListMemoryCodec<int>();
      await seed<List<int>>(store, 'tasks', codec, [3, 4]);

      final source = TissueList.of(<int>[0]);
      final tissue = await MemoryTissue.openList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: codec,
        ),
      );

      // The wrapper exposes no handle back to the tissue; the caller
      // keeps its own typed reference.
      expect(tissue.snapshot.revision, 1);
      expect(source.toList(), [3, 4]);
      await tissue.close();
    });

    test('a MemoryTissue is a MemoryCell of the snapshot', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1]);
      final tissue = await MemoryTissue.openList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      // The compile-time contract: assignable to the interface.
      final MemoryCell<List<int>> asMemory = tissue;
      expect(asMemory.memoryId, 'tasks');
      expect(asMemory.snapshot.loaded, isTrue);
      expect(asMemory.snapshot.revision, tissue.snapshot.revision);
      await tissue.close();
    });

    test('rememberList persists every mutation as the snapshot', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1, 2]);
      final tissue = await MemoryTissue.rememberList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      source.add(3);
      await tissue.save();
      expect((await store.read('tasks'))!.payload, [1, 2, 3]);
      expect(tissue.snapshot.status, MemoryStatus.clean);
      await tissue.close();
    });

    test('openSet and openQueue round-trip their snapshots', () async {
      final store = InMemoryMemoryStore();
      final codec = JsonListMemoryCodec<int>();

      final set = TissueSet.of(<int>{7});
      final setTissue = await MemoryTissue.rememberSet<int>(
        set,
        record: MemoryRecord<List<int>>(
          id: 'set',
          store: store,
          codec: codec,
        ),
      );
      set.add(8);
      await setTissue.save();
      expect((await store.read('set'))!.payload, [7, 8]);
      await setTissue.close();

      final queue = TissueQueue.of(<int>[1, 2]);
      final queueTissue = await MemoryTissue.rememberQueue<int>(
        queue,
        record: MemoryRecord<List<int>>(
          id: 'queue',
          store: store,
          codec: codec,
        ),
      );
      queue.add(3);
      await queueTissue.save();
      expect((await store.read('queue'))!.payload, [1, 2, 3]);
      await queueTissue.close();
    });

    test('a governed deputy keeps the tissue type and narrows permissions',
        () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1]);
      final tissue = await MemoryTissue.openList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      final MemoryTissue<int, TissueList<int>> loadOnly = await tissue.deputy(
        testRule: MemoryCell.allow({MemoryAction.load}),
      );
      await loadOnly.load();
      await expectLater(loadOnly.save(), throwsA(isA<StateError>()));
      await tissue.close();
    });

    test('the unmodifiable view keeps the tissue type and rejects writes',
        () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1]);
      final tissue = await MemoryTissue.openList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      final MemoryTissue<int, TissueList<int>> view = tissue.unmodifiable;
      await expectLater(view.save(), throwsA(isA<UnsupportedError>()));
      await tissue.close();
    });

    test(
        'a stored snapshot refused by collection governance fails the '
        'open as corrupt', () async {
      final store = InMemoryMemoryStore();
      final codec = JsonListMemoryCodec<int>();
      await seed<List<int>>(store, 'governed', codec, [-1]);

      final source = TissueList.of(
        <int>[0],
        testRule: TestTissue<int, TissueList<int>>(
          (value, {host, arguments, user}) => (value as int) >= 0,
        ),
      );

      await expectLater(
        MemoryTissue.openList<int>(
          source,
          record: MemoryRecord<List<int>>(
            id: 'governed', store: store, codec: codec),
        ),
        throwsA(isA<MemoryCorrupt>()),
        reason: 'a refused restore must never succeed silently',
      );
    });

    test(
        'a stored map refused by governance fails the open as corrupt',
        () async {
      final store = InMemoryMemoryStore();
      final codec = JsonMapMemoryCodec<int>();
      await seed<Map<String, int>>(store, 'governed-map', codec, {'a': -1});

      final source = TissueMap<String, int>.from(
        {'a': 0},
        properties: TissueMapNucleus<String, int>(
          testRule: TestTissue<int, TissueMap<String, int>>(
            (value, {host, arguments, user}) => (value as int) >= 0,
          ),
        ),
      );

      await expectLater(
        MemoryTissueMap.open<String, int>(
          source,
          record: MemoryRecord<Map<String, int>>(
            id: 'governed-map', store: store, codec: codec),
        ),
        throwsA(isA<MemoryCorrupt>()),
        reason: 'a refused restore must never succeed silently',
      );
    });
  });

  group('MemoryTissueValue (scalar)', () {
    test('open restores the stored value and remembers updates', () async {
      final store = InMemoryMemoryStore();
      final codec = JsonMemoryCodec<int>.value();
      await seed<int>(store, 'count', codec, 5);

      final source = TissueValue<int>(0);
      final tissue = await MemoryTissueValue.remember<int>(
        source,
        record: MemoryRecord<int>(id: 'count', store: store, codec: codec),
      );

      expect(source.value, 5);
      source.set(9);
      await tissue.save();
      expect((await store.read('count'))!.payload, 9);
      await tissue.close();
    });

    test('a value refused by tissue governance fails the open as corrupt',
        () async {
      final store = InMemoryMemoryStore();
      final codec = JsonMemoryCodec<int>.value();
      await seed<int>(store, 'even', codec, 99);

      final source = TissueValue<int>(
        0,
        testRule: TestTissue<int, TissueValue<int>>(
          (value, {host, arguments, user}) => (value as int) % 2 == 0,
        ),
      );

      await expectLater(
        MemoryTissueValue.open<int>(
          source,
          record: MemoryRecord<int>(
            id: 'even',
            store: store,
            codec: codec,
          ),
        ),
        throwsA(isA<MemoryCorrupt>()),
      );
    });
  });

  group('MemoryTissueMap (keyed)', () {
    test('open restores keys and remember persists the map snapshot',
        () async {
      final store = InMemoryMemoryStore();
      final codec = JsonMapMemoryCodec<int>();
      await seed<Map<String, int>>(store, 'scores', codec, {'a': 1});

      final source = TissueMap<String, int>.from({'a': 0});
      final tissue = await MemoryTissueMap.remember<String, int>(
        source,
        record: MemoryRecord<Map<String, int>>(
          id: 'scores',
          store: store,
          codec: codec,
        ),
      );

      // Keys survived the round trip; the stored value replaced the seed.
      expect(source.length, 1);
      expect(source['a'], 1);
      source['b'] = 2;
      await tissue.save();
      expect((await store.read('scores'))!.payload, {'a': 1, 'b': 2});
      await tissue.close();
    });
  });
}
