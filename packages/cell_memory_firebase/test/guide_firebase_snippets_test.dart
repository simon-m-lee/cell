// The executable verification surface for
// guide/memory/HowTo-Memory-Firebase.md: the construction, sync,
// two-cell race, remove, list, and purge snippets run against the
// scripted double, so a drifted snippet fails this suite.

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_firestore.dart';

const String uid = 'guide-user';

void main() {
  test('guide snippets: construction, sync, race, remove, list, purge',
      () async {
    // ── S2 construction + capabilities ──────────────────────────────
    final db = ScriptedFirestore();
    final store = FirebaseMemoryStore(firestore: db, uid: uid);
    expect(store.capabilities.crossProcessCas, isTrue);
    expect(store.capabilities.serverClock, isTrue);
    expect(store.capabilities.nativeTtl, isFalse);
    expect(store.capabilities.recommendedPolicy, firestoreWritePolicy);
    expect(store.name, 'firebase');

    // ── S3 settings sync ────────────────────────────────────────────
    final theme = Cell.state<String>(initial: 'light');
    final memory = await rememberState<String>(
      theme,
      record: MemoryRecord<String>(
        id: 'theme',
        store: store,
        codec: JsonMemoryCodec<String>.value(),
      ),
      strategy: MemoryStrategy(
        conflict: const MemoryConflictPolicy.adopt(),
        write: firestoreWritePolicy,
      ),
    );
    theme.update('dark');
    await memory.save();
    expect((await store.read('theme'))!.payload, 'dark');
    await memory.close();

    // ── S4 two-cell race ────────────────────────────────────────────
    final dbA = ScriptedFirestore();
    final dbB = dbA; // one Firestore project, two store instances
    final storeA = FirebaseMemoryStore(firestore: dbA, uid: uid);
    final storeB = FirebaseMemoryStore(firestore: dbB, uid: uid);

    final domainA = Cell.state<int>(initial: 0);
    final cellA = await MemoryCell.open<int>(
      domainA.cell,
      record: MemoryRecord<int>(
        id: 'stock',
        store: storeA,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domainA.update(value);
          return true;
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      ),
    );
    await cellA.attach(domainA.cell);
    domainA.update(1);
    await cellA.save();

    final domainB = Cell.state<int>(initial: 0);
    final cellB = await MemoryCell.open<int>(
      domainB.cell,
      record: MemoryRecord<int>(
        id: 'stock',
        store: storeB,
        codec: JsonMemoryCodec<int>.value(),
      ),
      lifecycle: MemoryLifecycle<int>(
        hydrate: (value) {
          domainB.update(value);
          return true;
        },
      ),
      strategy: const MemoryStrategy(
        conflict: MemoryConflictPolicy.fail(),
        write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
      ),
    );
    await cellB.attach(domainB.cell);
    domainB.update(99);
    await cellB.save();

    domainA.update(2);
    try {
      await cellA.save();
      fail('expected MemoryConflict from the stale cell');
    } on MemoryConflict catch (conflict) {
      final winner = conflict.stored!;
      expect(winner.payload, 99);
      domainA.update(winner.payload as int);
      await cellA.resolve(const MemoryResolution.keepLocal());
    }
    expect(domainA.cell.value, 99);
    await cellA.close();
    await cellB.close();

    // ── S7 remove / list / purge ────────────────────────────────────
    final seed = FirebaseMemoryStore(firestore: ScriptedFirestore(), uid: uid);
    await seed.write(MemoryDraft(
      id: 'theme',
      codec: 'json',
      codecVersion: 1,
      payload: 'dark',
      generation: MemoryEnvelope.mintGeneration(),
    ));
    await seed.write(MemoryDraft(
      id: 'ephemeral',
      codec: 'json',
      codecVersion: 1,
      payload: 1,
      generation: MemoryEnvelope.mintGeneration(),
      expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
    ));
    final liveIds = await seed.list();
    expect(liveIds, ['theme']);
    expect(await seed.purgeExpired(), 1);
    final themeRow = await seed.read('theme');
    await seed.remove(
      'theme',
      ifVersion: (revision: themeRow!.revision, generation: themeRow.generation),
    );
    await seed.close();
  });
}
