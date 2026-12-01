// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Cross-library verification: `cell_tissue_memory` surfaces over the
// `cell_memory_firebase` store, against the scripted Firestore double.
// No network, no Firebase project, no Java.

import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_firestore.dart';

const String uid = 'tissue-user';

/// The nine default instructions, for the composition test.
Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>>
    defaultCatalog<T>() => {
          MemoryAction.apply: ApplyInstruction<T>(),
          MemoryAction.load: LoadInstruction<T>(),
          MemoryAction.save: SaveInstruction<T>(),
          MemoryAction.resolve: ResolveInstruction<T>(),
          MemoryAction.unload: UnloadInstruction<T>(),
          MemoryAction.attach: AttachInstruction<T>(),
          MemoryAction.detach: DetachInstruction<T>(),
          MemoryAction.close: CloseInstruction<T>(),
          MemoryAction.remove: RemoveInstruction<T>(),
        };

/// A deep-replacement save turn: writes `enc:<snapshot>` instead of the
/// codec's raw payload, through the flush context.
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

void main() {
  group('cell_tissue_memory × cell_memory_firebase', () {
    test('a list tissue remembers, restores, and removes through Firestore',
        () async {
      final db = ScriptedFirestore();
      final store = FirebaseMemoryStore(firestore: db, uid: uid);
      final codec = JsonListMemoryCodec<int>();

      final source = TissueList.of(<int>[1, 2]);
      final tissue = await MemoryTissue.rememberList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: codec,
        ),
        strategy: MemoryStrategy(
          conflict: const MemoryConflictPolicy.fail(),
          write: firestoreWritePolicy,
        ),
      );
      source.add(3);
      await tissue.save();
      expect((await store.read('tasks'))!.payload, [1, 2, 3]);
      expect(tissue.snapshot.revision, 1);
      await tissue.close();

      // A fresh tissue on the same project restores the snapshot.
      final reopenedSource = TissueList.of(<int>[0]);
      final reopened = await MemoryTissue.openList<int>(
        reopenedSource,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: FirebaseMemoryStore(firestore: db, uid: uid),
          codec: codec,
        ),
      );
      expect(reopenedSource.toList(), [1, 2, 3]);
      expect(reopened.snapshot.revision, 1);
      await reopened.remove();
      expect(await store.read('tasks'), isNull);
      await reopened.close();
      await store.close();
    });

    test('value and map tissues round-trip through Firestore', () async {
      final db = ScriptedFirestore();
      final store = FirebaseMemoryStore(firestore: db, uid: uid);

      final count = TissueValue<int>(0);
      final countTissue = await MemoryTissueValue.remember<int>(
        count,
        record: MemoryRecord<int>(
          id: 'count',
          store: store,
          codec: JsonMemoryCodec<int>.value(),
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.fail(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
      );
      count.set(9);
      await countTissue.save();
      expect((await store.read('count'))!.payload, 9);
      await countTissue.close();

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
      await scoresTissue.close();
      await store.close();
    });

    test('two tissues on one project race through the CAS protocol',
        () async {
      final db = ScriptedFirestore();
      final storeA = FirebaseMemoryStore(firestore: db, uid: uid);
      final storeB = FirebaseMemoryStore(firestore: db, uid: uid);
      final codec = JsonListMemoryCodec<int>();
      const strategy = MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );

      final sourceA = TissueList.of(<int>[1]);
      final tissueA = await MemoryTissue.rememberList<int>(
        sourceA,
        record: MemoryRecord<List<int>>(
          id: 'stock',
          store: storeA,
          codec: codec,
        ),
        strategy: strategy,
      );
      sourceA.add(2);
      await tissueA.save(); // revision 1: [1, 2]

      // Client B restores the snapshot, then writes revision 2.
      final sourceB = TissueList.of(<int>[0]);
      final tissueB = await MemoryTissue.rememberList<int>(
        sourceB,
        record: MemoryRecord<List<int>>(
          id: 'stock',
          store: storeB,
          codec: codec,
        ),
        strategy: strategy,
      );
      expect(sourceB.toList(), [1, 2]);
      sourceB.add(3);
      await tissueB.save(); // revision 2: [1, 2, 3]

      // Client A still holds baseline revision 1: the save loses the race.
      sourceA.add(4);
      await expectLater(
        tissueA.save(),
        throwsA(isA<MemoryConflict>()),
      );
      expect(tissueA.conflict!.payload, [1, 2, 3],
          reason: 'the stored row won the race');

      // takeRemote hydrates B's snapshot into A's tissue.
      await tissueA.resolve(const MemoryResolution.takeRemote());
      expect(sourceA.toList(), [1, 2, 3]);
      expect(tissueA.snapshot.revision, 2);

      await tissueA.close();
      await tissueB.close();
      await storeA.close();
      await storeB.close();
    });

    test('a deep replacement writes a transformed snapshot through the '
        'tissue layer onto Firestore', () async {
      final db = ScriptedFirestore();
      final store = FirebaseMemoryStore(firestore: db, uid: uid);
      final source = TissueList.of(<int>[1, 2]);

      final tissue = await MemoryTissue.rememberList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
        ),
        infrastructure: MemoryInfrastructure(
          customCatalog: {
            MemoryAction.save: EncryptingWriteInstruction<List<int>>(),
          },
        ),
      );

      source.add(3);
      await tissue.save();
      expect((await store.read('tasks'))!.payload, 'enc:[1, 2, 3]',
          reason: 'the custom flush wrote through Firestore');
      expect(tissue.snapshot.revision, 1);
      await tissue.close();
      await store.close();
    });

    test('a tissue surface reconstructed from a Firestore-backed nucleus '
        'composes with fromNucleus', () async {
      final db = ScriptedFirestore();
      final store = FirebaseMemoryStore(firestore: db, uid: uid);
      final source = TissueList.of(<int>[1, 2]);
      final nucleus = MemoryCellNucleus<List<int>>(
        slots: (
          memoryId: 'tasks',
          store: store,
          codec: JsonListMemoryCodec<int>(),
          policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
          scheduler: TimerScheduler(),
          clock: SystemMemoryClock(),
          source: source,
          read: () => source.toList(),
          hydrate: (stored) {
            source
              ..clear()
              ..addAll(stored);
            return true;
          },
          project: (_) => source.toList(),
          onConflict: const MemoryConflictPolicy.fail(),
          ttl: null,
          ownsStore: false,
          runtime: MemoryRuntime<List<int>>(),
          catalog: defaultCatalog<List<int>>(),
        ),
      );

      final tissue = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<List<int>>(),
      );

      await tissue.attach(source);
      source.add(3);
      await tissue.save();
      expect((await store.read('tasks'))!.payload, [1, 2, 3]);
      await tissue.close();
      await store.close();
    });
  });
}
