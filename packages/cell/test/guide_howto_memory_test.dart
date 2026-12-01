// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The executable verification surface for guide/HowTo-Memory.md in
// `packages/cell` (the Cell-perspective application view): every
// non-Firestore full-program snippet in that guide is mirrored here,
// so a drifted snippet fails this suite. The Firestore snippet is
// mirrored in `packages/cell_memory_firebase` (it is Flutter-only).

import 'dart:io';

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory/cell_memory_io.dart';
import 'package:test/test.dart';

/// S9 helper: counts save turns before delegating to the standard flush.
class CountingSaveInstruction<T> extends SaveInstruction<T> {
  int turns = 0;

  @override
  Future<MemoryEnvelope?> writeTurn(
    MemoryCell<T> cell,
    MemoryFlushContext<T> flush, {
    bool allowCreate = false,
  }) {
    turns++;
    return super.writeTurn(cell, flush, allowCreate: allowCreate);
  }
}

Future<void> main() async {
  test('every non-Firestore guide snippet compiles and behaves as claimed',
      () async {
    // ── S2 quick start: rememberState ────────────────────────────────
    {
      final counter = Cell.state<int>(initial: 0);
      final memory = await rememberState<int>(
        counter,
        record: MemoryRecord<int>(
          id: 'counter',
          store: InMemoryMemoryStore(),
          codec: JsonMemoryCodec<int>.value(),
        ),
        strategy: const MemoryStrategy(
          write: MemoryWritePolicy(mode: MemoryWriteMode.immediate),
        ),
      );

      counter.update(1);
      await memory.save();
      expect(memory.snapshot.status, MemoryStatus.clean);
      expect(memory.snapshot.revision, 1);
      await memory.close();
    }

    // ── S3 MemoryCell.open on any cell ───────────────────────────────
    {
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'streak',
          store: InMemoryMemoryStore(),
          codec: JsonMemoryCodec<int>.value(),
        ),
        lifecycle: MemoryLifecycle<int>(
          read: () => domain.cell.value,
          hydrate: (value) {
            domain.update(value);
            return true;
          },
          project: (pulse) => pulse.payload as int? ?? 0,
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.adopt(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.debounced),
        ),
      );

      await memory.attach(domain.cell);
      domain.update(7);
      expect(memory.snapshot.dirty, isTrue,
          reason: 'the debounce has not flushed yet');
      await memory.close();
    }

    // ── S5 conflicts from the domain's side ──────────────────────────
    {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'settings-version',
          store: store,
          codec: JsonMemoryCodec<int>.value(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            domain.update(value);
            return true;
          },
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.fail(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
      );
      await memory.attach(domain.cell);

      domain.update(1);
      await memory.save();

      await store.write(MemoryDraft(
        id: 'settings-version',
        payload: 99,
        codec: 'json',
        codecVersion: 1,
        generation: memory.snapshot.generation,
      ), expected: (revision: 1, generation: memory.snapshot.generation!));

      domain.update(2);
      await expectLater(memory.save(), throwsA(isA<MemoryConflict>()));
      await memory.resolve(const MemoryResolution.takeRemote());
      expect(domain.cell.value, 99,
          reason: 'the stored row was hydrated into the domain');
      await memory.close();
    }

    // ── S6 file storage ──────────────────────────────────────────────
    {
      final dir = Directory.systemTemp.createTempSync('guide-memory-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = FileMemoryStore.directory(dir);

      final counter = Cell.state<int>(initial: 0);
      final memory = await rememberState<int>(
        counter,
        record: MemoryRecord<int>(
          id: 'counter',
          store: store,
          codec: JsonMemoryCodec<int>.value(),
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.fail(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
        infrastructure: const MemoryInfrastructure(ownsStore: true),
      );

      counter.update(1);
      await memory.save();
      expect(memory.snapshot.revision, 1);
      expect((await store.read('counter'))!.payload, 1);
      await memory.close();

      final reopenedDomain = Cell.state<int>(initial: 0);
      final reopened = await MemoryCell.open<int>(
        reopenedDomain.cell,
        record: MemoryRecord<int>(
          id: 'counter',
          store: FileMemoryStore.directory(dir),
          codec: JsonMemoryCodec<int>.value(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            reopenedDomain.update(value);
            return true;
          },
        ),
      );
      expect(reopened.snapshot.revision, 1,
          reason: 'the durable record survived the close');
      expect(reopenedDomain.cell.value, 1,
          reason: 'the domain cell was restored from the file');
      await reopened.close();
    }

    // ── S9 customization from the cell's side ────────────────────────
    {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final counting = CountingSaveInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c12',
          store: store,
          codec: JsonMemoryCodec<int>.identity(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            domain.update(value);
            return true;
          },
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.fail(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
        infrastructure: MemoryInfrastructure(
          customCatalog: {MemoryAction.save: counting},
        ),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();
      expect(counting.turns, 1, reason: 'the command interposed');

      // Capability hiding: the static Cell type hides the durability API.
      final Cell view = memory;
      expect(view.id, memory.id);
      await memory.close();
    }

    // ignore: avoid_print
    print('All guide snippets verified.');
  });
}
