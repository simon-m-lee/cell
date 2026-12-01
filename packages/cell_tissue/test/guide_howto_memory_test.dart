// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The executable verification surface for guide/HowTo-Memory.md in
// `packages/cell_tissue` (the Tissue usage view): every full-program
// snippet in that guide is mirrored here, so a drifted snippet fails
// this suite.

import 'dart:io';

import 'package:cell_memory/cell_memory_io.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:test/test.dart';

Future<void> main() async {
  test('every guide snippet compiles and behaves as claimed', () async {
    // ── S2 the governed tissue ───────────────────────────────────────
    {
      final ledger = TissueList.of(
        <int>[0],
        testRule: TestTissue<int, TissueList<int>>(
          (value, {host, arguments, user}) => (value as int) >= 0,
        ),
      );
      ledger.add(1);
      expect(ledger.toList(), [0, 1]);
    }

    // ── S3 wiring durability ─────────────────────────────────────────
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
      // The caller's own tissue reference remains the model — the
      // wrapper exposes no handle back to it.
      expect(tissue.snapshot.revision, 1);
      expect(tasks.toList(), [1, 2, 3]);
      await tissue.close();
    }

    // ── S4 restore: governance still applies ─────────────────────────
    {
      final store = InMemoryMemoryStore();
      final codec = JsonListMemoryCodec<int>();
      await store.write(MemoryDraft(
        id: 'even',
        payload: [-1],
        codec: codec.name,
        codecVersion: codec.version,
      ));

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
            id: 'even', store: store, codec: codec),
        ),
        throwsA(isA<MemoryCorrupt>()),
      );
      await store.close();
    }

    // ── S5 conflicts: the winner lands in the tissue ─────────────────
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
      expect(sourceA.toList(), [1, 2, 3]);
      await tissueA.close();
      await tissueB.close();
    }

    // ── S6 file storage ──────────────────────────────────────────────
    {
      final dir = Directory.systemTemp.createTempSync('tissue-guide-');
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

    // ── S7 the wire format is the tissue's ───────────────────────────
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

      final book = tasks.toJson();
      expect(book.containsKey('kind'), isTrue,
          reason: 'the tissue wire record carries the kind discriminator');
      tasks.add(3);
      await tissue.save();
      expect(tissue.snapshot.revision, 1);
      await tissue.close();
    }

    // ── S8 customization: capability hiding and typed narrowing ──────
    {
      final tasks = TissueList.of(<int>[1]);
      final tissue = await MemoryTissue.rememberList<int>(
        tasks,
        record: MemoryRecord<List<int>>(
          id: 'tasks',
          store: InMemoryMemoryStore(),
          codec: JsonListMemoryCodec<int>(),
        ),
      );

      final Cell view = tissue;
      expect(view.id, tissue.id);

      final MemoryTissue<int, TissueList<int>> loadOnly = await tissue.deputy(
        testRule: MemoryCell.allow({MemoryAction.load}),
      );
      await loadOnly.load();
      await expectLater(loadOnly.save(), throwsA(isA<StateError>()));
      await tissue.close();
    }

    // ignore: avoid_print
    print('All guide snippets verified.');
  });
}
