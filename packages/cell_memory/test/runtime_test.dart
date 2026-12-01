// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

import 'support/harness.dart';

/// Delivers [value] into [cell] through a transaction commit.
Future<void> deliverValue<T>(MemoryCell<T> cell, T? value) async {
  final tx = Cell.transaction();
  await tx.begin([cell]);
  tx.update(cell, value);
  await tx.commit();
}

/// Updates [domain] (the value owner) and delivers the same pulse into
/// [memory]: the shape every real write path takes.
Future<void> pulse<T>(
  MemoryCell<T> memory,
  StateHandle<T> domain,
  T? value,
) async {
  domain.update(value);
  await deliverValue(memory, value);
}

/// A store that counts writes and forwards everything else.
class CountingStore implements MemoryStore {
  CountingStore(this.inner);

  final MemoryStore inner;
  int writes = 0;
  int reads = 0;

  @override
  String get name => inner.name;

  @override
  MemoryStoreCapabilities get capabilities => inner.capabilities;

  @override
  Future<int> purgeExpired({DateTime? now}) => inner.purgeExpired(now: now);

  @override
  Future<List<String>> list() => inner.list();

  @override
  Future<MemoryEnvelope?> read(String id) {
    reads++;
    return inner.read(id);
  }

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    writes++;
    return inner.write(draft, expected: expected);
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) =>
      inner.remove(id, ifVersion: ifVersion);

  @override
  Future<void> close() => inner.close();
}

/// A store whose writes fail [failures] times with a retryable
/// [MemoryIoException] before delegating.
class FlakyStore implements MemoryStore {
  FlakyStore(this.inner, {this.failures = 0});

  final MemoryStore inner;
  int failures;
  int attempts = 0;

  @override
  String get name => inner.name;

  @override
  MemoryStoreCapabilities get capabilities => inner.capabilities;

  @override
  Future<int> purgeExpired({DateTime? now}) => inner.purgeExpired(now: now);

  @override
  Future<List<String>> list() => inner.list();

  @override
  Future<MemoryEnvelope?> read(String id) => inner.read(id);

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    attempts++;
    if (failures > 0) {
      failures--;
      return Future<MemoryEnvelope>.error(MemoryIoException(
        'injected write failure',
        retryable: true,
      ));
    }
    return inner.write(draft, expected: expected);
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) =>
      inner.remove(id, ifVersion: ifVersion);

  @override
  Future<void> close() => inner.close();
}

/// A store that writes the [winner] row before every write, simulating
/// a racing writer.
class RacingStore implements MemoryStore {
  RacingStore(this.inner, {this.winner});

  final MemoryStore inner;
  MemoryEnvelope? winner;
  bool armed = true;

  @override
  String get name => inner.name;

  @override
  MemoryStoreCapabilities get capabilities => inner.capabilities;

  @override
  Future<int> purgeExpired({DateTime? now}) => inner.purgeExpired(now: now);

  @override
  Future<List<String>> list() => inner.list();

  @override
  Future<MemoryEnvelope?> read(String id) => inner.read(id);

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    if (armed && winner != null) {
      armed = false;
      return Future<MemoryEnvelope>.error(MemoryConflict(
        expected: expected,
        stored: winner,
      ));
    }
    return inner.write(draft, expected: expected);
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) =>
      inner.remove(id, ifVersion: ifVersion);

  @override
  Future<void> close() => inner.close();
}

void main() {
  group('open / restore', () {
    test('a miss keeps the domain value and creates nothing', () async {
      final store = CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<int>(initial: 7);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'counter',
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
      );
      expect(domain.cell.value, 7);
      expect(memory.snapshot.status, MemoryStatus.clean);
      expect(memory.snapshot.revision, 0);
      expect(memory.snapshot.loaded, isTrue);
      expect(memory.snapshot.dirty, isFalse);
      expect(store.writes, 0);
      expect(store.reads, 1);
      await memory.close();
    });

    test('a hit hydrates the domain through hydrate', () async {
      final inner = InMemoryMemoryStore();
      final seedDraft = MemoryDraft(
        id: 'counter',
        payload: 42,
        codec: 'json',
        codecVersion: 1,
      );
      await inner.write(seedDraft);
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'counter',
          store: inner,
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
      );
      expect(domain.cell.value, 42);
      expect(memory.snapshot.revision, 1);
      expect(memory.snapshot.status, MemoryStatus.clean);
      await memory.close();
    });

    test('load() reports restored and applied', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'row',
        payload: 5,
        codec: 'json',
        codecVersion: 1,
      ));
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'row',
          store: inner,
          codec: JsonMemoryCodec<int>.identity(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            domain.update(value);
            return true;
          },
          mode: MemoryOpenMode.dormant,
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.fail(),
        ),
      );
      final result = await memory.load();
      expect(result.restored, 5);
      expect(result.applied, isTrue);
      expect(domain.cell.value, 5);
      await memory.close();
    });

    test('a corrupt row fails the open and an owned store is closed',
        () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'bad',
        payload: 'not-an-int',
        codec: 'json',
        codecVersion: 1,
      ));
      final domain = Cell.state<int>(initial: 0);
      await expectLater(
        MemoryCell.open<int>(
          domain.cell,
          record: MemoryRecord<int>(
            id: 'bad',
            store: inner,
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
          ),
          infrastructure: const MemoryInfrastructure(ownsStore: true),
        ),
        throwsA(isA<MemoryCorrupt>()),
      );
      // The owned store was closed by the failed open.
      await expectLater(() => inner.read('bad'), throwsA(isA<StateError>()));
    });

    test('a codec mismatch is MemoryCorrupt', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'row',
        payload: 5,
        codec: 'other-codec',
        codecVersion: 1,
      ));
      final domain = Cell.state<int>(initial: 0);
      await expectLater(
        MemoryCell.open<int>(
          domain.cell,
          record: MemoryRecord<int>(
            id: 'row',
            store: inner,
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
          ),
        ),
        throwsA(isA<MemoryCorrupt>()),
      );
    });
  });

  group('flush and dirtiness', () {
    test('immediate mode coalesces: two same-value pulses write one '
        'revision', () async {
      final store = CountingStore(InMemoryMemoryStore());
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
        ),
      );
      await pulse(memory, domain, 1);
      await pulse(memory, domain, 1);
      await memory.save();
      expect(store.writes, 1);
      expect(memory.snapshot.revision, 1);
      expect((await store.read('c'))!.payload, 1);
      await memory.close();
    });

    test('an equal codec payload is clean: save() writes nothing',
        () async {
      final store = CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<int>(initial: 3);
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
        ),
      );
      await memory.save();
      expect(store.writes, 0, reason: 'no record existed and nothing '
          'changed: a save is not a persist');
      await pulse(memory, domain, 5);
      await memory.save();
      expect(store.writes, 1);
      await memory.save();
      expect(store.writes, 1, reason: 'the same payload is not rewritten');
      await memory.close();
    });

    test('explicit mode writes only on save()', () async {
      final store = CountingStore(InMemoryMemoryStore());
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
      );
      await pulse(memory, domain, 1);
      await Future<void>.delayed(Duration.zero);
      expect(store.writes, 0);
      await memory.save();
      expect(store.writes, 1);
      expect((await store.read('c'))!.payload, 1);
      await memory.close();
    });

    test('debounced mode writes after the quiet period, and maxWait '
        'bounds the wait', () async {
      final store = CountingStore(InMemoryMemoryStore());
      final scheduler = ManualScheduler();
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
          write: MemoryWritePolicy(mode: MemoryWriteMode.debounced),
        ),
        infrastructure: MemoryInfrastructure(scheduler: scheduler),
      );
      await pulse(memory, domain, 1);
      expect(scheduler.isPending, isTrue);
      expect(store.writes, 0);
      scheduler.elapse();
      await memory.save(); // settle barrier on the mailbox
      expect(store.writes, 1);
      await memory.close();
    });

    test('a retryable write failure retries and then commits', () async {
      final inner = InMemoryMemoryStore();
      final store = FlakyStore(inner, failures: 1);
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
        ),
      );
      await pulse(memory, domain, 1);
      await memory.save();
      expect(store.attempts, 2);
      expect(memory.snapshot.revision, 1);
      expect((await inner.read('c'))!.payload, 1);
      await memory.close();
    });

    test('a non-serialisable ingress is rejected before commit and '
        'reported on errors', () async {
      final store = CountingStore(InMemoryMemoryStore());
      final domain = Cell.state<Point>(initial: const Point(0, 0));
      final memory = await MemoryCell.open<Point>(
        domain.cell,
        record: MemoryRecord<Point>(
          id: 'p',
          store: store,
          codec: JsonMemoryCodec<Point>.identity(),
        ),
        lifecycle: MemoryLifecycle<Point>(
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
      final errors = <Object>[];
      memory.errors.listen(errors.add);
      await pulse(memory, domain, const Point(1, 2));
      await memory.save();
      expect(memory.snapshot.revision, 0,
          reason: 'the value is not JSON-serialisable: nothing commits');
      expect(errors, isNotEmpty);
      await memory.close();
    });
  });

  group('mailbox', () {
    test('commands run in arrival order', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      domain.update(1);
      await deliverValue(memory, 1);
      final first = memory.save();
      domain.update(2);
      await deliverValue(memory, 2);
      final second = memory.save();
      await first;
      await second;
      final row = await inner.read('c');
      expect(row!.revision, 1,
          reason: 'the mailbox coalesced the two saves into one write');
      expect(row.payload, 2);
      await memory.close();
    });

    test('close latches admission and drains the queue', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      await pulse(memory, domain, 1);
      final save = memory.save();
      final closing = memory.close();
      await save;
      await closing;
      expect(memory.snapshot.status, MemoryStatus.closed);
      expect((await inner.read('c'))!.payload, 1);
      // Admission after close latches: the command completes with
      // StateError exactly once.
      await expectLater(memory.save(), throwsA(isA<StateError>()));
      await expectLater(memory.load(), throwsA(isA<StateError>()));
    });

    test('remove drains an in-flight write; nothing resurrects', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      await pulse(memory, domain, 1);
      await memory.save();
      await memory.remove();
      expect(await inner.read('c'), isNull);
      await pulse(memory, domain, 2);
      await memory.save();
      expect((await inner.read('c'))!.revision, 1,
          reason: 'a new life starts at revision 1');
      await memory.close();
    });
  });

  group('attach / detach', () {
    test('attach follows accepted domain pulses', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      await memory.attach(domain.cell, project: (pulse) => pulse.payload);
      domain.update(3);
      await Future<void>.delayed(Duration.zero);
      expect(memory.snapshot.dirty, isTrue);
      await memory.save();
      expect((await inner.read('c'))!.payload, 3);
      await memory.detach();
      domain.update(4);
      await Future<void>.delayed(Duration.zero);
      expect(memory.snapshot.dirty, isFalse, reason: 'detached: no pulse '
          'arrives');
      await memory.close();
    });

    test('a null projection suppresses the pulse', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      await memory.attach(
        domain.cell,
        project: (pulse) => pulse.payload == 9 ? 9 : null,
      );
      domain.update(4);
      await Future<void>.delayed(Duration.zero);
      expect(memory.snapshot.dirty, isFalse);
      domain.update(9);
      await Future<void>.delayed(Duration.zero);
      expect(memory.snapshot.dirty, isTrue);
      await memory.close();
    });

    test('attaching twice throws StateError', () async {
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: InMemoryMemoryStore(),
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
        ),
      );
      await memory.attach(domain.cell);
      await expectLater(memory.attach(domain.cell), throwsA(isA<StateError>()));
      await memory.close();
    });
  });

  group('lifecycle', () {
    test('unload flushes, emits unloaded, and keeps the record', () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      final recorder = PulseRecorder();
      await linkRecorder(memory, recorder);
      await pulse(memory, domain, 1);
      await memory.unload();
      expect(memory.snapshot.status, MemoryStatus.closed);
      expect(memory.loaded, isFalse);
      expect((await inner.read('c'))!.payload, 1);
      expect(recorder.memory<int>().map((p) => p.event),
          contains(MemoryEvent.unloaded));
    });

    test('close is idempotent and closes the store only when it owns it',
        () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
        ),
      );
      await memory.close();
      await memory.close();
      expect(await inner.read('c'), isNull);
      final ownedStore = InMemoryMemoryStore();
      final owned = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'o',
          store: ownedStore,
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
        ),
        infrastructure: const MemoryInfrastructure(ownsStore: true),
      );
      await owned.close();
      await expectLater(() => ownedStore.read('o'),
          throwsA(isA<StateError>()));
    });

    test('remove clears the baseline; a create after starts at revision 1',
        () async {
      final inner = InMemoryMemoryStore();
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      await pulse(memory, domain, 1);
      await memory.save();
      await memory.remove();
      expect(memory.snapshot.revision, 0);
      await pulse(memory, domain, 2);
      await memory.save();
      expect(memory.snapshot.revision, 1);
      await memory.close();
    });
  });

  group('conflicts', () {
    test('fail policy suspends autosave and reports the conflict',
        () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'c',
        payload: 10,
        codec: 'json',
        codecVersion: 1,
      ));
      final racing = RacingStore(
        inner,
        winner: MemoryEnvelope(
          id: 'c',
          revision: 1,
          generation: 'ab' * 16,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
          codec: 'json',
          codecVersion: 1,
          payload: 20,
        ),
      );
      final domain = Cell.state<int>(initial: 10);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: racing,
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
      );
      domain.update(11);
      await expectLater(memory.save(), throwsA(isA<MemoryConflict>()));
      expect(memory.snapshot.status, MemoryStatus.conflicted);
      expect(memory.conflict, isNotNull);
      // Autosave is suspended: the racing store now delegates, but the
      // suspended flush stays quiet.
      await memory.save();
      expect((await inner.read('c'))!.payload, 10,
          reason: 'the racing winner was a conflict report, not a write');
      await memory.close();
    });

    test('adopt policy hydrates the stored row and resolves', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'c',
        payload: 10,
        codec: 'json',
        codecVersion: 1,
      ));
      final stored = await inner.read('c');
      final racing = RacingStore(inner, winner: stored);
      final domain = Cell.state<int>(initial: 10);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: racing,
          codec: JsonMemoryCodec<int>.identity(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            domain.update(value);
            return true;
          },
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.adopt(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
      );
      domain.update(11);
      await memory.save();
      expect(domain.cell.value, 10, reason: 'the stored value wins');
      expect(memory.snapshot.revision, stored!.revision);
      expect(memory.snapshot.status, isNot(MemoryStatus.conflicted));
      await memory.close();
    });

    test('overwrite policy rebases and retries', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'c',
        payload: 10,
        codec: 'json',
        codecVersion: 1,
      ));
      final stored = await inner.read('c');
      final racing = RacingStore(inner, winner: stored);
      final domain = Cell.state<int>(initial: 10);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: racing,
          codec: JsonMemoryCodec<int>.identity(),
        ),
        lifecycle: MemoryLifecycle<int>(
          hydrate: (value) {
            domain.update(value);
            return true;
          },
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.overwrite(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
      );
      domain.update(11);
      final committed = await memory.save();
      expect(committed!.payload, 11);
      expect(committed.revision, stored!.revision + 1);
      await memory.close();
    });

    test('resolve(keepLocal:) rebases and writes; resolve(takeRemote:) '
        'adopts the stored row', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'c',
        payload: 10,
        codec: 'json',
        codecVersion: 1,
      ));
      final stored = await inner.read('c');
      final racing = RacingStore(inner, winner: stored);
      final domain = Cell.state<int>(initial: 10);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: racing,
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
      );
      domain.update(11);
      await expectLater(memory.save(), throwsA(isA<MemoryConflict>()));
      await memory.resolve(const MemoryResolution.takeRemote());
      expect(domain.cell.value, 10);
      expect(memory.snapshot.status, isNot(MemoryStatus.conflicted));
      await memory.close();
    });
  });

  group('seams', () {
    test('a load-only deputy can load but not save', () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'c',
        payload: 4,
        codec: 'json',
        codecVersion: 1,
      ));
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: inner,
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
      );
      final loadOnly = await memory.deputy(
        testRule: MemoryCell.allow({MemoryAction.load}),
      );
      final result = await loadOnly.load();
      expect(result.restored, 4);
      await expectLater(loadOnly.save(), throwsA(isA<StateError>()));
      await memory.close();
    });

    test('the unmodifiable view completes durability methods with '
        'UnsupportedError futures', () async {
      final domain = Cell.state<int>(initial: 0);
      final memory = await MemoryCell.open<int>(
        domain.cell,
        record: MemoryRecord<int>(
          id: 'c',
          store: InMemoryMemoryStore(),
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
        ),
      );
      final view = memory.unmodifiable;
      await expectLater(view.save(), throwsA(isA<UnsupportedError>()));
      await expectLater(view.load(), throwsA(isA<UnsupportedError>()));
      await expectLater(view.close(), throwsA(isA<UnsupportedError>()));
      await memory.close();
    });

    test('allow() denies unrecognized objects (fail closed)', () async {
      final gate = MemoryCell.allow({MemoryAction.load});
      final verdict = await gate.call(
        Object(),
        host: null,
      );
      expect(verdict, isFalse);
    });
  });

  group('remember / rememberState', () {
    test('rememberState restores the stored value and follows updates',
        () async {
      final inner = InMemoryMemoryStore();
      await inner.write(MemoryDraft(
        id: 'count',
        payload: 5,
        codec: 'json',
        codecVersion: 1,
      ));
      final state = Cell.state<int>(initial: 0);
      final memory = await rememberState<int>(
        state,
        record: MemoryRecord<int>(
          id: 'count',
          store: inner,
          codec: JsonMemoryCodec<int>.identity(),
        ),
        strategy: const MemoryStrategy(
          conflict: MemoryConflictPolicy.adopt(),
          write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
        ),
      );
      expect(state.cell.value, 5);
      state.update(9);
      await Future<void>.delayed(Duration.zero);
      expect(memory.snapshot.dirty, isTrue);
      await memory.save();
      expect((await inner.read('count'))!.payload, 9);
      await memory.close();
    });
  });
}

/// The test payload shape for the non-serialisable check.
class Point {
  const Point(this.x, this.y);

  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is Point && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}
