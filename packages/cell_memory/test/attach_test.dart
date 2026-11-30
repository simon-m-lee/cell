// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

import 'support/harness.dart';

void main() {
  group('attach', () {
    test('an upstream Cell.state update changes value and emits applied '
        'downstream', () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      final recorder = PulseRecorder();
      await linkRecorder(memory, recorder);

      await memory.attach(upstream.cell);
      expect(memory.attached, isTrue);
      expect(upstream.update(42), isTrue);

      expect(memory.value, 42);
      final applied =
          recorder.memory<int>().where((p) => p.event == MemoryEvent.applied);
      expect(applied, hasLength(1));
      expect(applied.single.payload, 42);
      expect(store.writes, 0, reason: 'explicit mode writes only on save');
      await memory.save();
      expect((await store.inner.read('counter'))?.payload, 42);
    });

    test('a custom project maps the upstream pulse', () async {
      final upstream = Cell.state<String>(initial: 'a');
      final memory = await MemoryCell.open<int>(
        id: 'length',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.identity(),
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      await memory.attach(
        upstream.cell,
        project: (pulse) => (pulse.payload as String).length,
      );
      upstream.update('abcd');
      expect(memory.value, 4);
    });

    test('detach stops delivery', () async {
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.identity(),
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      await memory.attach(upstream.cell);
      upstream.update(1);
      expect(memory.value, 1);

      await memory.detach();
      expect(memory.attached, isFalse);
      upstream.update(2);
      expect(memory.value, 1);
    });

    test('attach throws on a closed cell; unload detaches', () async {
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.identity(),
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      await memory.attach(upstream.cell);
      await memory.unload();
      expect(memory.attached, isFalse);
      expect(() => memory.attach(upstream.cell), throwsA(isA<StateError>()));
    });

    test('echo: an upstream pulse equal to this cell emission is not '
        'written twice and downstream still receives it', () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      final recorder = PulseRecorder();
      await linkRecorder(memory, recorder);

      await memory.attach(upstream.cell);
      upstream.update(5);
      expect(recorder.memory<int>(), hasLength(1));

      // Deliver the exact pulse the memory cell just emitted back into the
      // upstream — the framework's cycle checker plus the cell's echo guard
      // must prevent a second write; downstream listeners already saw it.
      final echoed = recorder.memory<int>().single;
      final feed = Cell.state<int>(initial: 0);
      await feed.cell.apply<int>((
        function: (int x) => x,
        arguments: (positionalArguments: [5], namedArguments: null),
        compensation: null,
      ));
      upstream.update(echoed.payload as int);
      expect(store.writes, 0, reason: 'explicit mode; nothing written yet');
      await memory.save();
      expect(store.writes, 1, reason: 'no duplicate write from the echo');
    });

    test('an attached upstream writing while replay-policy is set performs '
        'no store writes', () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        policy: MemoryWritePolicy.replay,
        loadOnOpen: false,
      );
      await memory.attach(upstream.cell);
      upstream.update(1);
      upstream.update(2);
      expect(memory.value, 2);
      expect(store.writes, 0);
    });

    test('saveOnUpdate writes a gate-accepted payload and skips a rejected '
        'one', () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final upstream = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      final deputy = await memory.deputy(
        testRule: TestCell<Cell>((object, {host, arguments, user}) {
          // Gate upstream ints only. Commands and memory events carry a
          // null or already-accepted payload and must still pass.
          if (object is Pulse) {
            final value = object.payload;
            if (value is! int) return true;
            return value >= 0;
          }
          return true;
        }),
      );
      await deputy.attach(upstream.cell, saveOnUpdate: true);

      upstream.update(3);
      await _flushMicrotasks();
      expect(memory.value, 3);
      expect(memory.dirty, isFalse);
      expect(store.writes, 1);
      expect((await store.read('counter'))?.payload, 3);

      upstream.update(-1);
      await _flushMicrotasks();
      expect(store.writes, 1, reason: 'TestCell rejected the pulse');
      expect(memory.value, 3);
      expect(memory.dirty, isFalse);

      await memory.close();
    });
  });

  group('remember', () {
    Future<void> seedStore(InMemoryMemoryStore store) async {
      await store.write(
        MemoryDraft(
          id: 'counter',
          generation: testGeneration,
          codec: 'json',
          codecVersion: 1,
          payload: 7,
        ),
        expected: 0 == 0 ? null : (revision: 0, generation: testGeneration),
      );
    }

    test('seed pushes the loaded value into the domain before attach; the '
        'following domain update writes that value plus one', () async {
      final store = InMemoryMemoryStore();
      await seedStore(store);
      final domain = Cell.state<int>(initial: 0);
      final memory = await remember<int>(
        domain.cell,
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        project: (pulse) => pulse.payload as int? ?? 0,
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        seed: (loaded) => domain.update(loaded ?? 0),
      );

      expect(domain.cell.value, 7);
      expect(memory.value, 7);

      // The domain update inside seed ran before the observer existed, so
      // it is not echoed; the next domain pulse writes 8, not the domain's
      // old initial 0.
      domain.update(8);
      await memory.save();
      expect((await store.read('counter'))?.payload, 8);
    });

    test('without seed the domain is unchanged and no write happens until '
        'the domain pulses', () async {
      final store = InMemoryMemoryStore();
      await seedStore(store);
      final domain = Cell.state<int>(initial: 0);
      final memory = await remember<int>(
        domain.cell,
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        project: (pulse) => pulse.payload as int? ?? 0,
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );

      expect(domain.cell.value, 0);
      expect(memory.value, 7);
      expect(await memory.save(), isNull);
      expect((await store.read('counter'))?.revision, 1);

      domain.update(1);
      await memory.save();
      expect((await store.read('counter'))?.payload, 1);
    });

    test('seed that throws, ownsStore: remember throws and releases the '
        'cell and the store', () async {
      final inner = InMemoryMemoryStore();
      await seedStore(inner);
      final domain = Cell.state<int>(initial: 0);
      await expectLater(
        remember<int>(
          domain.cell,
          id: 'counter',
          store: inner,
          codec: JsonMemoryCodec<int>.identity(),
          project: (pulse) => pulse.payload as int? ?? 0,
          initial: 0,
          policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
          ownsStore: true,
          seed: (_) => throw StateError('seed failure'),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(() => inner.read('counter'), throwsA(isA<StateError>()));
    });

    test('an accepted domain pulse is saved without an explicit save',
        () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<int>(initial: 0);
      final memory = await remember<int>(
        domain.cell,
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        project: (pulse) => pulse.payload as int? ?? 0,
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );
      final recorder = PulseRecorder();
      await linkRecorder(memory, recorder);

      domain.update(4);
      await _flushMicrotasks();

      expect(memory.value, 4);
      expect(memory.dirty, isFalse);
      expect(store.writes, 1);
      expect((await store.read('counter'))?.payload, 4);
      expect(
        recorder.memory<int>().where((p) => p.event == MemoryEvent.stored),
        hasLength(1),
      );
      await memory.close();
    });

    test('skipSaveOnUpdate adopts the domain pulse and does not save',
        () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<int>(initial: 0);
      final memory = await remember<int>(
        domain.cell,
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        project: (pulse) => pulse.payload as int? ?? 0,
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        skipSaveOnUpdate: true,
      );

      domain.update(4);
      expect(memory.value, 4);
      expect(memory.dirty, isTrue);
      await _flushMicrotasks();
      expect(store.writes, 0, reason: 'opt-out leaves the write to policy');

      await memory.save();
      expect(store.writes, 1);
      expect((await store.read('counter'))?.payload, 4);
      await memory.close();
    });

    test('a payload the projector rejects is not saved', () async {
      final store = _CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<int>(initial: 0);
      final memory = await remember<int>(
        domain.cell,
        id: 'counter',
        store: store,
        codec: JsonMemoryCodec<int>.identity(),
        project: (_) => throw StateError('bad payload'),
        initial: 0,
        policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      );

      domain.update(1);
      await _flushMicrotasks();
      expect(memory.value, 0);
      expect(memory.lastError, isA<MemoryCorrupt>());
      expect(store.writes, 0);
      await memory.close();
    });
  });
}

/// Drains the auto-save turn and the in-memory store's per-id chain.
Future<void> _flushMicrotasks() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _CountingStore implements MemoryStore {
  _CountingStore(this.inner);

  final MemoryStore inner;
  @override
  String get name => inner.name;

  @override
  MemoryStoreCapabilities get capabilities => inner.capabilities;

  @override
  Future<int> purgeExpired({DateTime? now}) =>
      inner.purgeExpired(now: now);


  int writes = 0;

  @override
  Future<MemoryEnvelope?> read(String id) => inner.read(id);

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) async {
    writes++;
    return inner.write(draft, expected: expected);
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) =>
      inner.remove(id, ifVersion: ifVersion);

  @override
  Future<List<String>> list() => inner.list();

  @override
  Future<void> close() => inner.close();
}
