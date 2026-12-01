// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:test/test.dart';

/// The nine default instructions, spelled out the way an external
/// composition site would.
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

/// A fresh collection nucleus over [store] with a pass-through
/// receptor — the shape an external composition site builds before
/// [MemoryTissue.fromNucleus] installs a real chain.
MemoryCellNucleus<List<int>> listNucleus(
  InMemoryMemoryStore store,
  TissueList<int> source,
) =>
    MemoryCellNucleus<List<int>>(
      slots: (
        memoryId: 't',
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

/// A fresh scalar nucleus for a [TissueValue].
MemoryCellNucleus<int> valueNucleus(
  InMemoryMemoryStore store,
  TissueValue<int> source,
) =>
    MemoryCellNucleus<int>(
      slots: (
        memoryId: 'v',
        store: store,
        codec: JsonMemoryCodec<int>.value(),
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        scheduler: TimerScheduler(),
        clock: SystemMemoryClock(),
        source: source,
        read: () => source.value,
        hydrate: source.set,
        project: (_) => source.value,
        onConflict: const MemoryConflictPolicy.fail(),
        ttl: null,
        ownsStore: false,
        runtime: MemoryRuntime<int>(),
        catalog: defaultCatalog<int>(),
      ),
    );

/// A [SaveInstruction] that counts flush turns before delegating.
class CountingWriteInstruction<T> extends SaveInstruction<T> {
  /// How many flush turns reached this instruction.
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

/// A [SaveInstruction] that writes a transformed payload through the
/// [MemoryFlushContext].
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
  group('MemoryTissue.fromNucleus', () {
    test('a view over a manually built nucleus is a full durability link',
        () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[0]);
      final nucleus = listNucleus(store, source);

      final tissue = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<List<int>>(),
      );

      await tissue.attach(source);
      source.add(1);
      await tissue.save();
      expect((await store.read('t'))!.payload, [0, 1]);
      expect(tissue.snapshot.revision, 1);
      // The wrapper exposes no handle back to the tissue; the caller
      // keeps its own typed reference.
      await tissue.close();
    });

    test('the static type erases the durability surface', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[0]);
      final nucleus = listNucleus(store, source);

      final Cell reactive = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<List<int>>(),
      );
      expect(reactive.id, isNotEmpty);
      expect(reactive.isTerminal, isFalse);
      expect(reactive, isA<MemoryTissue<int, TissueList<int>>>());
      await (reactive as MemoryCell<List<int>>).close();
    });

    test('two tissue views over one nucleus share the same runtime link',
        () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[0]);
      final nucleus = listNucleus(store, source);

      final writer = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<List<int>>(),
      );
      final observer = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<List<int>>(),
      );

      await writer.attach(source);
      source.add(1);
      await writer.save();

      expect(observer.snapshot.revision, 1,
          reason: 'both views resolve the same runtime');
      expect(observer.snapshot.dirty, isFalse);
      expect(writer.snapshot.revision, observer.snapshot.revision);
      await writer.close();
    });

    test('a partial catalog is fail-closed for missing actions', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[0]);
      final nucleus = listNucleus(store, source);

      final loadOnly = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: {MemoryAction.load: LoadInstruction<List<int>>()},
      );

      await expectLater(loadOnly.load(), completes);
      await expectLater(loadOnly.save(), throwsA(isA<StateError>()));
      await expectLater(loadOnly.remove(), throwsA(isA<StateError>()));
    });

    test('a custom catalog view replaces one capability', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[0]);
      final nucleus = listNucleus(store, source);

      final counting = CountingWriteInstruction<List<int>>();
      final catalog = defaultCatalog<List<int>>()
        ..[MemoryAction.save] = counting;

      final tissue = MemoryTissue<int, TissueList<int>>.fromNucleus(
        source,
        nucleus,
        catalog: catalog,
      );

      await tissue.attach(source);
      source.add(1);
      await tissue.save();

      expect(counting.turns, 1,
          reason: 'the view dispatched through the replacement instruction');
      expect((await store.read('t'))!.payload, [0, 1]);
      await tissue.close();
    });
  });

  group('tissue-layer discipline through open', () {
    test('a deep replacement writes a transformed snapshot through the '
        'flush context', () async {
      final store = InMemoryMemoryStore();
      final source = TissueList.of(<int>[1, 2]);

      final tissue = await MemoryTissue.rememberList<int>(
        source,
        record: MemoryRecord<List<int>>(
          id: 't',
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

      final row = await store.read('t');
      expect(row!.payload, 'enc:[1, 2, 3]',
          reason: 'the custom flush wrote its transformed snapshot');
      expect(tissue.snapshot.revision, 1);
      await tissue.close();
    });
  });

  group('MemoryTissueValue.fromNucleus', () {
    test('a scalar view over a manually built nucleus persists', () async {
      final store = InMemoryMemoryStore();
      final source = TissueValue<int>(0);
      final nucleus = valueNucleus(store, source);

      final tissue = MemoryTissueValue.fromNucleus(
        source,
        nucleus,
        catalog: defaultCatalog<int>(),
      );

      await tissue.attach(source);
      source.set(9);
      await tissue.save();
      expect((await store.read('v'))!.payload, 9);
      await tissue.close();
    });
  });
}
