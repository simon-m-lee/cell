// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The executable verification surface for
// guide/HowTo-Memory.md in `packages/cell_tissue_memory`: every
// non-Firestore full-program snippet in that guide is mirrored here,
// so a drifted snippet fails this suite. The Firestore snippet is
// mirrored in `packages/cell_memory_firebase` (it is Flutter-only).

import 'dart:io';

import 'package:cell_memory/cell_memory_io.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:test/test.dart';

/// S9 helper: writes `enc:<snapshot>` instead of the codec's payload.
class EncryptingWriteInstruction<T> extends SaveInstruction<T> {
  @override
  Future<MemoryEnvelope?> writeTurn(
    MemoryCell<T> cell,
    MemoryFlushContext<T> flush, {
    bool allowCreate = false,
  }) async {
    if (flush.saveSuspended) return null;
    final before = flush.pulseCounter;
    final current = flush.read!();
    if (current == null && !flush.codec.acceptsNull) return null;
    final wrapped = 'enc:${flush.encode(current)}';
    final key = flush.payloadKey(wrapped);
    if (key == flush.baselineKey) {
      flush.touched = false;
      flush.lastError = null;
      return null;
    }
    if (flush.baselineKey == null && !flush.touched && !allowCreate) {
      return null;
    }
    final generation = flush.generation ??
        (flush.pendingGeneration ??= flush.mintGeneration());
    final committed = await flush.store.write(
      MemoryDraft(
        id: flush.memoryId,
        payload: wrapped,
        codec: flush.codec.name,
        codecVersion: flush.codec.version,
        generation: generation,
      ),
      expected: flush.revision == 0
          ? null
          : (revision: flush.revision, generation: flush.generation!),
    );
    flush.adoptCommitted(committed, key: key, before: before);
    return committed;
  }
}

Future<void> main() async {
  test('every non-Firestore guide snippet compiles and behaves as claimed',
      () async {
    // ── S2 quick start: rememberList ─────────────────────────────────
    {
      final tasks = TissueList.of(<int>[1, 2]);
      final tissue = await MemoryTissue.rememberList<int>(
        tasks,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: InMemoryMemoryStore(),
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      tasks.add(3);
      await tissue.save();
      expect(tissue.snapshot.revision, 1);
      expect(tissue.memoryId, 'tasks');
      expect(tasks.toList(), [1, 2, 3]);
      await tissue.close();
    }

    // ── S3 the collection shapes ─────────────────────────────────────
    {
      final store = InMemoryMemoryStore();
      final codec = JsonListMemoryCodec<int>();

      final set = TissueSet.of(<int>{7});
      final setTissue = await MemoryTissue.rememberSet<int>(
        set,
        record: MemoryRecord<List<int>>(id: 'set', store: store, codec: codec),
      );
      set.add(8);
      await setTissue.save();
      expect((await store.read('set'))!.payload, [7, 8]);

      final queue = TissueQueue.of(<int>[1, 2]);
      final queueTissue = await MemoryTissue.rememberQueue<int>(
        queue,
        record:
            MemoryRecord<List<int>>(id: 'queue', store: store, codec: codec),
      );
      queue.add(3);
      await queueTissue.save();
      expect((await store.read('queue'))!.payload, [1, 2, 3]);

      await setTissue.close();
      await queueTissue.close();
    }

    // ── S4 scalars and maps ──────────────────────────────────────────
    {
      final store = InMemoryMemoryStore();

      final count = TissueValue<int>(0);
      final countTissue = await MemoryTissueValue.remember<int>(
        count,
        record: MemoryRecord<int>(
          id: 'count',
          store: store,
          codec: JsonMemoryCodec<int>.value(),
        ),
      );
      count.set(9);
      await countTissue.save();
      expect((await store.read('count'))!.payload, 9);

      final scores = TissueMap<String, int>.from({'a': 0});
      final scoresTissue = await MemoryTissueMap.remember<String, int>(
        scores,
        record: MemoryRecord<Map<String, int>>(
          id: 'scores',
          store: store,
          codec: JsonMapMemoryCodec<int>(),
        ),
      );
      scores['b'] = 2;
      await scoresTissue.save();
      expect((await store.read('scores'))!.payload, {'a': 0, 'b': 2});

      await countTissue.close();
      await scoresTissue.close();
    }

    // ── S5 conflicts from the tissue's side ──────────────────────────
    {
      final store = InMemoryMemoryStore();
      const strategy = MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );

      final sourceA = TissueList.of(<int>[1]);
      final tissueA = await MemoryTissue.rememberList<int>(
        sourceA,
        record: MemoryRecord<List<int>>(
          id: 'stock', store: store, codec: JsonListMemoryCodec<int>()),
        strategy: strategy,
      );
      sourceA.add(2);
      await tissueA.save();

      final sourceB = TissueList.of(<int>[0]);
      final tissueB = await MemoryTissue.rememberList<int>(
        sourceB,
        record: MemoryRecord<List<int>>(
          id: 'stock', store: store, codec: JsonListMemoryCodec<int>()),
        strategy: strategy,
      );
      sourceB.add(3);
      await tissueB.save();

      sourceA.add(4);
      await expectLater(tissueA.save(), throwsA(isA<MemoryConflict>()));
      await tissueA.resolve(const MemoryResolution.takeRemote());
      expect(sourceA.toList(), [1, 2, 3],
          reason: 'the winner hydrated into the tissue');
      await tissueA.close();
      await tissueB.close();
    }

    // ── S6 file storage ──────────────────────────────────────────────
    {
      final dir = Directory.systemTemp.createTempSync('tissue-memory-');
      addTearDown(() => dir.deleteSync(recursive: true));

      final tasks = TissueList.of(<int>[1, 2]);
      final tissue = await MemoryTissue.rememberList<int>(
        tasks,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: FileMemoryStore.directory(dir),
          codec: JsonListMemoryCodec<int>(),
        ),
        infrastructure: const MemoryInfrastructure(ownsStore: true),
      );

      tasks.add(3);
      await tissue.save();
      await tissue.close();

      final restored = TissueList.of(<int>[0]);
      final reopened = await MemoryTissue.openList<int>(
        restored,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: FileMemoryStore.directory(dir),
          codec: JsonListMemoryCodec<int>(),
        ),
      );
      expect(restored.toList(), [1, 2, 3]);
      await reopened.close();
    }

    // ── S9 customization: deep replacement through the tissue ────────
    {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1, 2]);

      final tissue = await MemoryTissue.rememberList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks', store: store, codec: JsonListMemoryCodec<int>()),
        infrastructure: MemoryInfrastructure(
          customCatalog: {
            MemoryAction.save: EncryptingWriteInstruction<List<int>>(),
          },
        ),
      );

      source.add(3);
      await tissue.save();
      expect((await store.read('tasks'))!.payload, 'enc:[1, 2, 3]');
      expect(tissue.snapshot.revision, 1);
      await tissue.close();
    }

    // ignore: avoid_print
    print('All guide snippets verified.');
  });
}
