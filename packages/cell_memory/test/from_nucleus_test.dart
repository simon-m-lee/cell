// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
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

/// A fresh nucleus over [store] with a pass-through receptor — the
/// shape an external composition site builds before [MemoryCell.fromNucleus]
/// installs a real chain.
MemoryCellNucleus<int> nucleusFor(
  InMemoryMemoryStore store,
  StateHandle<int> domain,
) =>
    MemoryCellNucleus<int>(
      slots: (
        memoryId: 'n',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        scheduler: TimerScheduler(),
        clock: SystemMemoryClock(),
        source: domain.cell,
        read: () => domain.cell.value,
        hydrate: null,
        project: null,
        onConflict: const MemoryConflictPolicy.fail(),
        ttl: null,
        ownsStore: false,
        runtime: MemoryRuntime<int>(),
        catalog: defaultCatalog<int>(),
      ),
    );

void main() {
  group('MemoryCell.fromNucleus', () {
    test('a view over a manually built nucleus is a full durability link',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final nucleus = nucleusFor(store, domain);

      final memory = MemoryCell<int>.fromNucleus(
        nucleus,
        catalog: defaultCatalog<int>(),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();
      expect((await store.read('n'))!.payload, 1);
      expect(memory.snapshot.revision, 1);
      await memory.close();
    });

    test('the static type erases the durability surface', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final nucleus = nucleusFor(store, domain);

      // The reactive view: only the Cell surface is statically visible.
      final Cell reactive =
          MemoryCell<int>.fromNucleus(nucleus, catalog: defaultCatalog<int>());
      expect(reactive.id, isNotEmpty);
      expect(reactive.isTerminal, isFalse);

      // The same machinery is still a MemoryCell underneath.
      expect(reactive, isA<MemoryCell<int>>());
      await (reactive as MemoryCell<int>).close();
    });

    test('two views over one nucleus share the same runtime link',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final nucleus = nucleusFor(store, domain);

      final writer =
          MemoryCell<int>.fromNucleus(nucleus, catalog: defaultCatalog<int>());
      final observer =
          MemoryCell<int>.fromNucleus(nucleus, catalog: defaultCatalog<int>());

      await writer.attach(domain.cell);
      domain.update(1);
      await writer.save();

      expect(observer.snapshot.revision, 1,
          reason: 'both views resolve the same runtime');
      expect(observer.snapshot.dirty, isFalse,
          reason: 'the committed baseline is shared too');
      expect(writer.snapshot.revision, observer.snapshot.revision);

      await writer.close();
    });

    test('a partial catalog is fail-closed for missing actions', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final nucleus = nucleusFor(store, domain);

      final loadOnly = MemoryCell<int>.fromNucleus(
        nucleus,
        catalog: {MemoryAction.load: LoadInstruction<int>()},
      );

      await expectLater(loadOnly.load(), completes);
      await expectLater(
        loadOnly.save(),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        loadOnly.remove(),
        throwsA(isA<StateError>()),
      );
    });

    test('a custom catalog view replaces one capability', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final nucleus = nucleusFor(store, domain);

      final counting = CountingSaveInstruction<int>();
      final catalog = defaultCatalog<int>()
        ..[MemoryAction.save] = counting;

      final memory = MemoryCell<int>.fromNucleus(nucleus, catalog: catalog);

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();

      expect(counting.turns, 1,
          reason: 'the view dispatched through the replacement instruction');
      expect((await store.read('n'))!.payload, 1);
      await memory.close();
    });
  });
}

/// A [SaveInstruction] that counts flush turns before delegating.
class CountingSaveInstruction<T> extends SaveInstruction<T> {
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
