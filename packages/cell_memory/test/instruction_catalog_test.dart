// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

/// A [SaveInstruction] that counts every command it sees before
/// delegating to the default save body.
class CountingSaveInstruction<T> extends SaveInstruction<T> {
  /// How many save commands reached this instruction.
  int calls = 0;

  @override
  Pulse? call(
    Pulse pulse, {
    MemoryCell<T>? cell,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) {
    calls++;
    return super.call(pulse, cell: cell, future: future, token: token);
  }
}

/// A [RemoveInstruction] that records deletions before delegating.
class AuditingRemoveInstruction<T> extends RemoveInstruction<T> {
  /// How many remove commands reached this instruction.
  int calls = 0;

  @override
  Pulse? call(
    Pulse pulse, {
    MemoryCell<T>? cell,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) {
    calls++;
    return super.call(pulse, cell: cell, future: future, token: token);
  }
}

/// A [SaveInstruction] whose flush records every turn before
/// delegating to the standard persistence logic.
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

/// A [SaveInstruction] that owns persistence by writing nothing.
class NoopWriteInstruction<T> extends SaveInstruction<T> {
  @override
  Future<MemoryEnvelope?> writeTurn(
    MemoryCell<T> cell,
    MemoryFlushContext<T> flush, {
    bool allowCreate = false,
  }) async =>
      null;
}

/// A [SaveInstruction] that writes a transformed payload through the
/// [MemoryFlushContext] — the deep-replacement shape.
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

/// A [DetachInstruction] that records unwiring turns.
class CountingDetachInstruction<T> extends DetachInstruction<T> {
  /// How many unwiring turns reached this instruction.
  int turns = 0;

  @override
  Future<void> detachTurn(MemoryCell<T> cell) {
    turns++;
    return super.detachTurn(cell);
  }
}

/// An [ApplyInstruction] that drops every adopt.
class DropAllApplyInstruction<T> extends ApplyInstruction<T> {
  @override
  MemoryPulse<T>? adopt(
    MemoryCell<T> cell,
    Pulse pulse,
    T? Function(Pulse pulse) project,
  ) =>
      null;
}

void main() {
  group('instruction catalog', () {
    test('a custom save instruction interposes and the default body runs',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final counting = CountingSaveInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
      await memory.save(); // clean no-op: still routed through the catalog

      expect(counting.calls, 2, reason: 'both save commands interposed');
      expect((await store.read('c'))!.payload, 1,
          reason: 'the default save body still ran');
      await memory.close();
    });

    test('a partial override leaves the other actions on their defaults',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final auditing = AuditingRemoveInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
          customCatalog: {MemoryAction.remove: auditing},
        ),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();
      expect((await store.read('c'))!.payload, 1,
          reason: 'save still runs the default instruction');

      await memory.remove();
      expect(auditing.calls, 1, reason: 'remove interposed');
      expect(await store.read('c'), isNull,
          reason: 'the default remove body still ran');
      await memory.close();
    });

    test('a deputy gate still rejects before a custom instruction runs',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final counting = CountingSaveInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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

      final loadOnly = await memory.deputy(
        testRule: MemoryCell.allow({MemoryAction.load}),
      );
      domain.update(1);
      await expectLater(loadOnly.save(), throwsA(isA<StateError>()));

      expect(counting.calls, 0,
          reason: 'the gate rejected the command before the catalog ran');
      await memory.close();
    });

    test('the default catalog classes are exported and constructible',
        () {
      expect(ApplyInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(LoadInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(SaveInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(ResolveInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(UnloadInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(AttachInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(DetachInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(CloseInstruction<int>(), isA<MemoryInstructionBase<int>>());
      expect(RemoveInstruction<int>(), isA<MemoryInstructionBase<int>>());
    });

    test('a writeTurn override sees saves and the unload flush barrier',
        () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final counting = CountingWriteInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
      expect(counting.turns, 1, reason: 'save() routed to the custom turn');
      expect((await store.read('c'))!.payload, 1,
          reason: 'the default persistence logic still ran');

      domain.update(2); // leave the cell dirty: the barrier must flush
      await memory.unload();
      expect(counting.turns, 2,
          reason: "unload's flush barrier routed to the same custom turn");
      expect((await store.read('c'))!.payload, 2);
    });

    test('a writeTurn override can fully replace persistence', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
          customCatalog: {MemoryAction.save: NoopWriteInstruction<int>()},
        ),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();

      expect(await store.read('c'), isNull,
          reason: 'the replacement turn owns persistence: nothing writes');
      expect(memory.snapshot.dirty, isTrue,
          reason: 'the baseline was never adopted: the cell stays dirty');
      await memory.close();
    });

    test('a deep replacement writes a transformed payload through the '
        'flush context', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
          customCatalog: {MemoryAction.save: EncryptingWriteInstruction<int>()},
        ),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await memory.save();

      final row = await store.read('c');
      expect(row!.payload, 'enc:1',
          reason: 'the custom flush wrote its transformed payload');
      expect(memory.snapshot.revision, 1,
          reason: 'adoptCommitted adopted the committed baseline');
      expect(memory.snapshot.status, MemoryStatus.clean);
      await memory.close();
    });

    test("unload's unwiring routes through a custom detach turn", () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final detaching = CountingDetachInstruction<int>();

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
          customCatalog: {MemoryAction.detach: detaching},
        ),
      );

      await memory.attach(domain.cell);
      expect(memory.attached, isTrue);
      await memory.unload();

      expect(detaching.turns, 1,
          reason: 'unload routed its unwiring through the custom turn');
      expect(memory.attached, isFalse);
    });

    test('a custom apply turn governs attached ingress', () async {
      final store = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);

      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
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
          customCatalog: {MemoryAction.apply: DropAllApplyInstruction<int>()},
        ),
      );

      await memory.attach(domain.cell);
      domain.update(1);
      await Future<void>.delayed(Duration.zero);

      expect(memory.snapshot.dirty, isFalse,
          reason: 'the custom adopt dropped the domain pulse');
      await memory.close();
    });
  });
}
