// The executable verification surface for
// guide/memory/HowTo-Memory.md: every full-program snippet in that
// guide is mirrored here, so a drifted snippet fails this suite.

import 'dart:async';
import 'dart:io';

import 'package:cell/cell.dart';
import 'package:test/test.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory/cell_memory_io.dart';

class CartItem {
  const CartItem(this.sku, this.quantity);
  final String sku;
  final int quantity;
}

Future<void> main() async {
  test('every guide snippet compiles and behaves as claimed', () async {
  // ── S2 quick start ────────────────────────────────────────────────
  {
    final counter = Cell.state<int>(initial: 0);
    final memory = await rememberState<int>(
      counter,
      id: 'counter',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.immediate),
    );
    counter.update(1);
    await memory.save();
    assert(memory.value.status == MemoryStatus.clean);
    assert(memory.value.revision == 1);
    await memory.close();
  }

  // ── S3 open full binding ──────────────────────────────────────────
  {
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'streak',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      read: () => domain.cell.value,
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      project: (pulse) => pulse.payload as int? ?? 0,
      onConflict: const MemoryConflictPolicy.adopt(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.debounced),
    );
    await memory.attach(domain.cell, project: (pulse) => pulse.payload as int?);
    domain.update(7);
    await Future<void>.delayed(const Duration(seconds: 1));
    assert(!memory.value.dirty);
    await memory.close();
  }

  // ── S4 codecs ─────────────────────────────────────────────────────
  {
    final intCodec = JsonMemoryCodec<int>.value();
    final listCodec = JsonListMemoryCodec<String>();
    final mapCodec = JsonMapMemoryCodec<double>();
    final legacy = JsonMemoryCodec<int>.identity();
    assert(intCodec.decode(intCodec.encode(3), fromVersion: 1) == 3);
    assert(listCodec.decode(listCodec.encode(['a']), fromVersion: 1)[0] == 'a');
    assert(mapCodec.decode(mapCodec.encode({'k': 1.0}), fromVersion: 1)['k'] == 1.0);
    assert(legacy.decode(legacy.encode(9), fromVersion: 1) == 9);

    final cartCodec = JsonMemoryCodec<CartItem>.mapped(
      toJson: (item) => {'sku': item.sku, 'quantity': item.quantity},
      fromJson: (payload) {
        final map = payload as Map;
        return CartItem(map['sku'] as String, map['quantity'] as int);
      },
    );
    final item = cartCodec.decode(
      cartCodec.encode(const CartItem('a', 2)),
      fromVersion: 1,
    );
    assert(item.sku == 'a' && item.quantity == 2);

    final v2Codec = JsonMemoryCodec<int>.of(
      name: 'orders',
      version: 2,
      toJson: (n) => {'total': n},
      fromJson: (payload) => (payload as Map)['total'] as int,
      migrations: {
        1: (payload) => (payload as Map)['count'] as int,
      },
    );
    assert(v2Codec.decode({'count': 5}, fromVersion: 1) == 5);
    assert(v2Codec.decode({'total': 6}, fromVersion: 2) == 6);
  }

  // ── S5 policy constructions ───────────────────────────────────────
  {
    const immediate = MemoryWritePolicy();
    assert(immediate.mode == MemoryWriteMode.immediate);
    const debounced = MemoryWritePolicy(
      mode: MemoryWriteMode.debounced,
      debounce: Duration(milliseconds: 300),
      maxWait: Duration(seconds: 5),
    );
    const explicit = MemoryWritePolicy(mode: MemoryWriteMode.explicit);
    const retried = MemoryWritePolicy(retry: MemoryRetry(attempts: 3));
    assert(debounced.maxWait == const Duration(seconds: 5));
    assert(explicit.mode == MemoryWriteMode.explicit);
    assert(retried.retry.attempts == 3);
  }

  // ── S5.1 ManualScheduler ──────────────────────────────────────────
  {
    final scheduler = ManualScheduler();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'beat',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.debounced),
      scheduler: scheduler,
    );
    await memory.attach(domain.cell);
    domain.update(1);
    domain.update(2);
    assert(scheduler.pendingCount == 2);
    scheduler.elapse();
    await memory.save();
    assert((await memory.store.read('beat'))!.payload == 2);
    await memory.close();
  }

  // ── S6.1 two devices ──────────────────────────────────────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'settings-version',
      store: store,
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
    );
    await memory.attach(domain.cell);
    domain.update(1);
    await memory.save();
    await store.write(MemoryDraft(
      id: 'settings-version',
      payload: 99,
      codec: 'json',
      codecVersion: 1,
      generation: memory.value.generation,
    ), expected: (revision: 1, generation: memory.value.generation!));
    domain.update(2);
    try {
      await memory.save();
      assert(false);
    } on MemoryConflict catch (conflict) {
      assert(conflict.stored?.payload == 99);
      await memory.resolve(const MemoryResolution.takeRemote());
      assert(domain.cell.value == 99);
    }
    await memory.close();
  }

  // ── S6.2 merge shape ──────────────────────────────────────────────
  {
    final domain = Cell.state<int>(initial: 0);
    final mergeCell = await MemoryCell.open<int>(
      domain.cell,
      id: 'lamp',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: MemoryConflictPolicy.merge((local, remote) =>
          ((local as int?) ?? 0) + ((remote as int?) ?? 0)),
    );
    await mergeCell.close();
  }

  // ── S7 lifecycle ──────────────────────────────────────────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'job',
      store: store,
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      ownsStore: true,
    );
    await memory.attach(domain.cell);
    domain.update(1);
    await memory.save();
    await memory.unload();
    final reopened = await MemoryCell.open<int>(
      domain.cell,
      id: 'job',
      store: store,
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      ownsStore: true,
    );
    await reopened.attach(domain.cell);
    assert(reopened.value.revision == 1);
    await reopened.remove(detach: false);
    await reopened.save();
    domain.update(2);
    await reopened.save();
    assert(reopened.value.revision == 1);
    await reopened.close();
  }

  // ── S8 observe ────────────────────────────────────────────────────
  {
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'seen',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      policy: const MemoryWritePolicy(mode: MemoryWriteMode.explicit),
    );
    memory.errors.listen((error) => print('reported: $error'));
    final seen = <MemoryEvent>[];
    Cell.observe<Pulse<int>>(
      source: memory,
      effect: (pulse) {
        seen.add((pulse as MemoryPulse<int>).event);
      },
    );
    await memory.attach(domain.cell);
    domain.update(3);
    await memory.save();
    await memory.unload();
    assert(seen.contains(MemoryEvent.applied));
    assert(seen.contains(MemoryEvent.stored));
    assert(seen.contains(MemoryEvent.unloaded));
  }

  // ── S9 seams ──────────────────────────────────────────────────────
  {
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'seams',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
    );
    final loadOnly = await memory.deputy(
      testRule: MemoryCell.allow({MemoryAction.load}),
    );
    await loadOnly.load();
    var rejected = false;
    try {
      await loadOnly.save();
    } on StateError {
      rejected = true;
    }
    assert(rejected);

    final readOnly = memory.unmodifiable;
    var sealedError = false;
    try {
      await readOnly.save();
    } on UnsupportedError {
      sealedError = true;
    }
    assert(sealedError);

    MemoryCell.allow({MemoryAction.save, MemoryAction.close});
    await memory.close();
  }

  // ── S10 stores ────────────────────────────────────────────────────
  {
    final memoryStore = InMemoryMemoryStore();
    final fileStore = FileMemoryStore.directory(
      Directory('counter_data'),
    );
    assert(memoryStore.capabilities.crossProcessCas == false);
    await fileStore.close();
  }

  // ── S11 virtual time ──────────────────────────────────────────────
  {
    final scheduler = ManualScheduler();
    final clock = ManualMemoryClock();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      id: 'ephemeral',
      store: InMemoryMemoryStore(clock: clock),
      codec: JsonMemoryCodec<int>.value(),
      hydrate: (value) {
      domain.update(value);
      return true; // an already-current value is not a refusal
    },
      onConflict: const MemoryConflictPolicy.fail(),
      ttl: const Duration(minutes: 5),
      scheduler: scheduler,
      clock: clock,
    );
    await memory.attach(domain.cell);
    domain.update(1);
    await memory.save();
    clock.advance(const Duration(minutes: 6));
    assert(await memory.store.read('ephemeral') == null);
    await memory.close();
  }

  print('All guide snippets verified.');
  });
}
