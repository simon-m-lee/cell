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

/// S12 helpers — the customization snippets.

/// A save instruction that counts flush turns before delegating to the
/// standard persistence logic.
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

/// A save instruction that writes a transformed payload through the
/// flush context — the deep-replacement shape.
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
/// composition shape the S12 surface snippets rebuild views from.
MemoryCellNucleus<int> viewNucleus(
  InMemoryMemoryStore store,
  StateHandle<int> domain,
) =>
    MemoryCellNucleus<int>(
      slots: (
        memoryId: 'view',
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

Future<void> main() async {
  test('every guide snippet compiles and behaves as claimed', () async {
  // ── S2 quick start ────────────────────────────────────────────────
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
    assert(memory.snapshot.status == MemoryStatus.clean);
    assert(memory.snapshot.revision == 1);
    await memory.close();
  }

  // ── S3 open full binding ──────────────────────────────────────────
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
          return true; // an already-current value is not a refusal
        },
        project: (pulse) => pulse.payload as int? ?? 0,
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.adopt(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.debounced),
      ),
    );
    await memory.attach(domain.cell, project: (pulse) => pulse.payload as int?);
    domain.update(7);
    await Future<void>.delayed(const Duration(seconds: 1));
    assert(!memory.snapshot.dirty);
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
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'beat',
        store: store,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.debounced),
      ),
      infrastructure: MemoryInfrastructure(scheduler: scheduler),
    );
    await memory.attach(domain.cell);
    domain.update(1);
    domain.update(2);
    assert(scheduler.pendingCount == 2);
    scheduler.elapse();
    await memory.save();
    assert((await store.read('beat'))!.payload == 2);
    await memory.close();
  }

  // ── S6.1 two devices ──────────────────────────────────────────────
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
          return true; // an already-current value is not a refusal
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
      record: MemoryRecord<int>(
        id: 'lamp',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: MemoryStrategy(
        conflict: MemoryConflictPolicy.merge((local, remote) =>
            ((local as int?) ?? 0) + ((remote as int?) ?? 0)),
      ),
    );
    await mergeCell.close();
  }

  // ── S7 lifecycle ──────────────────────────────────────────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'job',
        store: store,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      ),
      infrastructure: const MemoryInfrastructure(ownsStore: true),
    );
    await memory.attach(domain.cell);
    domain.update(1);
    await memory.save();
    await memory.unload();
    final reopened = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'job',
        store: store,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
      ),
      infrastructure: const MemoryInfrastructure(ownsStore: true),
    );
    await reopened.attach(domain.cell);
    assert(reopened.snapshot.revision == 1);
    await reopened.remove(detach: false);
    await reopened.save();
    domain.update(2);
    await reopened.save();
    assert(reopened.snapshot.revision == 1);
    await reopened.close();
  }

  // ── S8 observe ────────────────────────────────────────────────────
  {
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'seen',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      ),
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
      record: MemoryRecord<int>(
        id: 'seams',
        store: InMemoryMemoryStore(),
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
      ),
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
    final store = InMemoryMemoryStore(clock: clock);
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'ephemeral',
        store: store,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domain.update(value);
          return true; // an already-current value is not a refusal
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        ttl: Duration(minutes: 5),
      ),
      infrastructure: MemoryInfrastructure(
        scheduler: scheduler,
        clock: clock,
      ),
    );
    await memory.attach(domain.cell);
    domain.update(1);
    await memory.save();
    clock.advance(const Duration(minutes: 6));
    assert(await store.read('ephemeral') == null);
    await memory.close();
  }

  // ── S12.1 instruction interposition ───────────────────────────────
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
    assert(counting.turns == 1);
    assert((await store.read('c12'))!.payload == 1);
    await memory.close();
  }

  // ── S12.2 deep replacement through the flush context ──────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final memory = await MemoryCell.open<int>(
      domain.cell,
      record: MemoryRecord<int>(
        id: 'enc',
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
    domain.update(7);
    await memory.save();
    assert((await store.read('enc'))!.payload == 'enc:7');
    assert(memory.snapshot.revision == 1);
    await memory.close();
  }

  // ── S12.3 surface reconstruction and capability hiding ────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final nucleus = viewNucleus(store, domain);

    // Same-link view: the persistence surface.
    final MemoryCell<int> full =
        MemoryCell<int>.fromNucleus(nucleus, catalog: defaultCatalog<int>());

    // Capability hiding: the same machinery behind a generic Cell type.
    final Cell reactive =
        MemoryCell<int>.fromNucleus(nucleus, catalog: defaultCatalog<int>());
    assert(reactive.id == full.id);

    await full.attach(domain.cell);
    domain.update(3);
    await full.save();
    assert((await store.read('view'))!.payload == 3);

    // A partial catalog is a fail-closed capability view.
    final loadOnly = MemoryCell<int>.fromNucleus(
      nucleus,
      catalog: {MemoryAction.load: LoadInstruction<int>()},
    );
    var rejected = false;
    try {
      await loadOnly.save();
    } on StateError {
      rejected = true;
    }
    assert(rejected);
    await full.close();
  }

  // ── S12.4 the core gateway lens: OpenCell.fromNucleus ─────────────
  {
    final store = InMemoryMemoryStore();
    final domain = Cell.state<int>(initial: 0);
    final nucleus = viewNucleus(store, domain);

    final Cell reactive = Cell.fromNucleus(nucleus);
    assert(reactive.id == nucleus.id);

    final OpenCell gate = OpenCell.fromNucleus(nucleus);
    final out = await gate.emit(Pulse<int>(5));
    assert(out?.payload == 5);
    assert(gate.id == nucleus.id);
  }

  print('All guide snippets verified.');
  });
}
