# HowTo-Memory.md

**Verified against (version pin):**
- `package:cell` — `3.1.0`
- `package:cell_memory` — `1.0.1`
- `package:cell_tissue` — `3.0.1`
- `package:cell_tissue_memory` — `0.1.0`
- `package:cell_memory_firebase` — `1.0.0` (Flutter only, §7)
- Checked on: 2026-12-01
- Next review: on any MAJOR/MINOR bump of the above.

**Audience:** two readers, one contract.
- **Human developer** — read the narrative and copy the snippets; every
  snippet is a complete, compilable shape against the pinned versions.
- **AI agent** — this file is the machine-readable application map: how
  a `Tissue` gains durability through `MemoryTissue`, from the Tissue's
  usage perspective.

**Package this file is about:** `package:cell_tissue_memory` — durable
Tissue persistence. A `MemoryTissue` wraps a `Tissue`: the tissue keeps
owning the live collection or scalar (and its governance), the memory
cell owns the durable record — the latest **snapshot**, not the
tissue's book history.

**Mirror:** `packages/cell_tissue/guide/HowTo-Memory.md` is this
guide's sibling, written from inside `package:cell_tissue` (books vs.
records, the wire format, governance composition);
`packages/cell/guide/HowTo-Memory.md` and
`packages/cell_memory/guide/HowTo-Memory.md` are the cell-level
mirrors. Keep the four in sync on any signature change.

---

## Same-directory dependencies

| Sibling | Role |
|---|---|
| `packages/cell_tissue/guide/HowTo-Memory.md` | The Tissue usage view: books vs. records, wire format, governance |
| `packages/cell/guide/HowTo-Memory.md` | The Cell-perspective application mirror |
| `packages/cell_memory/guide/HowTo-Memory.md` | The canonical machinery deep dive (customization seams, flush context) |
| `packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md` | The Firestore backend and schema-2 rules |
| `packages/cell_tissue_memory/lib/src/memory_tissue.dart` | `MemoryTissue`, `MemoryTissueValue`, `MemoryTissueMap` — the whole surface |
| `packages/cell_tissue_memory/test/memory_tissue_test.dart` | The behavioral contract of the prebuilt lifecycles |
| `packages/cell_tissue_memory/test/guide_howto_memory_test.dart` | Executable mirror of the snippets below |

---

## 0. Where to look (do this before inventing a signature)

Never guess a `MemoryTissue` signature. Resolve it from the source tree:

| Look here | For |
|---|---|
| `packages/cell_tissue_memory/lib/cell_tissue_memory.dart` | The barrel: re-exports cell, cell_memory, cell_tissue + the three tissue surfaces |
| `packages/cell_tissue_memory/lib/src/memory_tissue.dart` | `MemoryTissue.open` / `openList` / `openSet` / `openQueue`, `remember*`, `fromNucleus` |
| `packages/cell_memory/lib/src/memory_cell.dart` | The runtime the tissue surfaces delegate to |
| `packages/cell_memory/lib/src/memory_cell_config.dart` | `MemoryRecord`, `MemoryStrategy`, `MemoryLifecycle`, `MemoryInfrastructure`, `MemoryGovernance` |
| `packages/cell_tissue/lib/src/tissue_list.dart` / `tissue_set.dart` / `tissue_queue.dart` | The collections being persisted |
| `packages/cell_tissue/lib/src/tissue_value.dart` / `tissue_map.dart` | The scalar and the keyed map being persisted |
| `packages/cell_memory_firebase/lib/cell_memory_firebase.dart` | `FirebaseMemoryStore`, `firestoreWritePolicy` (§7) |

**Imports**

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart'; // re-exports cell, cell_memory, cell_tissue
import 'package:cell_memory/cell_memory_io.dart';             // FileMemoryStore (§6)
import 'package:cell_memory_firebase/cell_memory_firebase.dart'; // FirebaseMemoryStore (§7, Flutter)
```

---

## 1. The mental model from the Tissue's perspective

1. **The tissue owns the collection; the memory cell owns the
   snapshot.** `MemoryTissue<E, C extends Tissue<E>>` implements
   `MemoryCell<List<E>>`: collections persist as a `List<E>` snapshot,
   whatever their live shape. `MemoryTissueValue<V>` persists `V`;
   `MemoryTissueMap<K, V>` persists `Map<K, V>`.
2. **Snapshot semantics, deliberately.** The record is the latest
   whole-collection snapshot — the tissue's book (row history, event
   log) is `cell_tissue`'s job and is not duplicated in storage.
3. **Prebuilt lifecycles.** The standard shapes come wired:
   `read` samples the tissue (`toList()` / set order / queue order /
   `value` / map snapshot), `hydrate` replaces it through the tissue's
   own mutation members — so restored values still pass the tissue's
   governance — and `project` snapshots on every tissue pulse.
4. **Two gates, composed.** The tissue's `TestTissue` vets mutations;
   the memory cell's gate vets durability actions. A refused hydrate
   fails the open as `MemoryCorrupt`, never silently.
5. **The tissue type survives.** Deputies and unmodifiable views of a
   `MemoryTissue` stay tissue-typed — the caller keeps its own tissue
   reference and the typed
   collection while the permissions narrow.

### 1.1 AI Agent Guide (layer map)

- **Layer:** Tissue-Memory — durable snapshots of governed collections.
- **Use when:** a `TissueList`/`TissueSet`/`TissueQueue`/`TissueValue`/
  `TissueMap` must survive restarts or sync across devices.
- **Do NOT use when:** you need the tissue's row history persisted
  (that is a Tissue export/ledger concern), or the value is
  session-only.
- **Do NOT confuse with:** `cell_tissue` (the live model) or
  `MemoryCell` (the underlying runtime — the tissue surfaces are typed
  wrappers over it).

---

## 2. Quick start: `rememberList`

The shortest real shape: the tissue stays the live model; every
mutation is persisted as the snapshot.

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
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
  print(tissue.snapshot.revision); // 1
  print(tissue.memoryId); // tasks — the record id
  print(tasks.toList()); // [1, 2, 3]
  await tissue.close();
}
```

What just happened:

- The prebuilt list lifecycle projected `tasks` to `[1, 2, 3]` and the
  explicit-flush default wrote revision 1 on `save()`.
- The tissue never stopped being the model: `tasks` is still the same
  `TissueList` you passed in.

**Live signatures:**

```dart
static Future<MemoryTissue<E, TissueList<E>>> rememberList<E>(
  TissueList<E> source, {
  required MemoryRecord<List<E>> record,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
});

static Future<MemoryTissue<E, TissueSet<E>>> rememberSet<E>(...);
static Future<MemoryTissue<E, TissueQueue<E>>> rememberQueue<E>(...);
```

---

## 3. The collection shapes: `openList`, `openSet`, `openQueue`, `open`

The three standard collection shapes share one discipline: snapshot as
`List<E>`, restore through the tissue's own mutation members.

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final store = InMemoryMemoryStore();
  final codec = JsonListMemoryCodec<int>();

  // Sets keep insertion order in the snapshot.
  final set = TissueSet.of(<int>{7});
  final setTissue = await MemoryTissue.rememberSet<int>(
    set,
    record: MemoryRecord<List<int>>(id: 'set', store: store, codec: codec),
  );
  set.add(8);
  await setTissue.save();
  print((await store.read('set'))!.payload); // [7, 8]

  // Queues persist head-to-tail.
  final queue = TissueQueue.of(<int>[1, 2]);
  final queueTissue = await MemoryTissue.rememberQueue<int>(
    queue,
    record: MemoryRecord<List<int>>(id: 'queue', store: store, codec: codec),
  );
  queue.add(3);
  await queueTissue.save();
  print((await store.read('queue'))!.payload); // [1, 2, 3]

  await setTissue.close();
  await queueTissue.close();
}
```

A custom `Tissue` subtype uses the generic door — the caller supplies
the entity lifecycle, exactly like `MemoryCell.open`:

```dart
static Future<MemoryTissue<E, C>> open<E, C extends Tissue<E>>(
  C source, {
  required MemoryRecord<List<E>> record,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryLifecycle<List<E>> lifecycle = const MemoryLifecycle<Never>(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
});
```

Rules pinned here:

- `openList`/`openSet`/`openQueue` take a `MemoryOpenMode` — `load`
  (default) restores the stored snapshot into the tissue at open.
- The prebuilt `hydrate` replaces the collection through `clear()` +
  `addAll()` (sets/queues re-add in snapshot order) — a restored value
  that the tissue's `TestTissue` refuses fails the open as
  `MemoryCorrupt`.

---

## 4. Scalars and maps: `MemoryTissueValue`, `MemoryTissueMap`

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final store = InMemoryMemoryStore();

  // The scalar: TissueValue owns V; the record persists V.
  final count = TissueValue<int>(0);
  final countTissue = await MemoryTissueValue.remember<int>(
    count,
    record: MemoryRecord<int>(
      id: 'count',
      store: store,
      codec: JsonMemoryCodec<int>.value(),
    ),
  );
  count.set(9);
  await countTissue.save();
  print((await store.read('count'))!.payload); // 9

  // The keyed map: keys survive the round trip.
  final scores = TissueMap<String, int>.from({'a': 0});
  final scoresTissue = await MemoryTissueMap.remember<String, int>(
    scores,
    record: MemoryRecord<Map<String, int>>(
      id: 'scores',
      store: store,
      codec: JsonMapMemoryCodec<int>(),
    ),
  );
  scores['b'] = 2;
  await scoresTissue.save();
  print((await store.read('scores'))!.payload); // {'a': 0, 'b': 2}

  await countTissue.close();
  await scoresTissue.close();
}
```

Rules pinned here:

- `MemoryTissueValue` implements `MemoryCell<V>` and keeps the typed
  `source: TissueValue<V>`; `MemoryTissueMap` implements
  `MemoryCell<Map<K, V>>` with `source: TissueMap<K, V>`.
- A scalar hydrate goes through `TissueValue.set` — tissue governance
  still applies to restored values.

---

## 5. Conflicts from the tissue's side

The protocol is `MemoryCell`'s CAS, unchanged — what is tissue-specific
is where the winner lands: `resolve(takeRemote)` hydrates the stored
snapshot **into the tissue** through the prebuilt lifecycle.

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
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
  await tissueA.save(); // revision 1: [1, 2]

  // Client B restores the snapshot, then writes revision 2.
  final sourceB = TissueList.of(<int>[0]);
  final tissueB = await MemoryTissue.rememberList<int>(
    sourceB,
    record: MemoryRecord<List<int>>(
      id: 'stock', store: store, codec: JsonListMemoryCodec<int>()),
    strategy: strategy,
  );
  sourceB.add(3);
  await tissueB.save(); // revision 2: [1, 2, 3]

  // Client A still holds baseline revision 1: the save loses the race.
  sourceA.add(4);
  try {
    await tissueA.save();
  } on MemoryConflict catch (conflict) {
    print('winner: ${conflict.stored?.payload}'); // [1, 2, 3]
    await tissueA.resolve(const MemoryResolution.takeRemote());
  }
  print(sourceA.toList()); // [1, 2, 3] — the winner hydrated into the tissue
  await tissueA.close();
  await tissueB.close();
}
```

---

## 6. File storage: `cell_memory_io`

Any `MemoryStore` plugs in unchanged; the tissue surfaces just wrap the
same runtime.

```dart
import 'dart:io';

import 'package:cell_memory/cell_memory_io.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final dir = Directory('tasks_data');
  final store = FileMemoryStore.directory(dir);

  final tasks = TissueList.of(<int>[1, 2]);
  final tissue = await MemoryTissue.rememberList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: store,
      codec: JsonListMemoryCodec<int>(),
    ),
    infrastructure: const MemoryInfrastructure(ownsStore: true),
  );

  tasks.add(3);
  await tissue.save();
  await tissue.close(); // closes the owned store

  // The row survived: a fresh tissue restores the snapshot.
  final restored = TissueList.of(<int>[0]);
  final reopened = await MemoryTissue.openList<int>(
    restored,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: FileMemoryStore.directory(dir),
      codec: JsonListMemoryCodec<int>(),
    ),
  );
  print(restored.toList()); // [1, 2, 3]
  await reopened.close();
}
```

---

## 7. Firebase storage: `cell_memory_firebase`

Flutter only. One record maps to one Firestore document under
`users/{uid}/cell_memory/{id}`; the tissue layer is unchanged.

```dart
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  final store =
      FirebaseMemoryStore(firestore: FirebaseFirestore.instance, uid: 'user-a');

  final tasks = TissueList.of(<int>[1, 2]);
  final tissue = await MemoryTissue.rememberList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: store,
      codec: JsonListMemoryCodec<int>(),
    ),
    strategy: MemoryStrategy(
      conflict: const MemoryConflictPolicy.fail(),
      write: firestoreWritePolicy,
    ),
  );

  tasks.add(3);
  await tissue.save();
  print((await store.read('tasks'))!.payload); // [1, 2, 3]
  await tissue.close();
  await store.close();
}
```

Two devices racing on the same tissue id run the same CAS protocol as
§5 with Firestore as the arbiter; the winner hydrates the loser's
tissue on `resolve(takeRemote)`. See
`packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md` for the
schema-2 rules and multi-client provenance.

---

## 8. Lifecycle from the tissue's side

```dart
await tissue.unload(); // flush-if-dirty, detach, forget baseline; record remains
await tissue.remove(); // delete the record; baseline cleared, new generation
await tissue.close();  // idempotent; closes an owned store exactly once
```

The tissue stays a live, governed collection throughout — memory
lifecycle never detaches or closes the tissue itself.

---

## 9. Customization from the tissue's side

The durability behavior is mix-and-match at the tissue layer too: the
nine instruction classes and `MemoryInfrastructure.customCatalog` flow
through every tissue open, and `MemoryFlushContext` deep replacement
works unchanged.

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

/// Writes `enc:<snapshot>` instead of the codec's raw payload.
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

Future<void> main() async {
  final store = InMemoryMemoryStore();
  final source = TissueList.of(<int>[1, 2]);

  final tissue = await MemoryTissue.rememberList<int>(
    source,
    record: MemoryRecord<List<int>>(
      id: 'tasks', store: store, codec: JsonListMemoryCodec<int>()),
    infrastructure: MemoryInfrastructure(
      customCatalog: {
        MemoryAction.save: EncryptingWriteInstruction<List<int>>(),
      },
    ),
  );

  source.add(3);
  await tissue.save();
  print((await store.read('tasks'))!.payload); // 'enc:[1, 2, 3]'
  await tissue.close();
}
```

Surface reconstruction mirrors `MemoryCell.fromNucleus`:

```dart
factory MemoryTissue.fromNucleus(
  C source,
  MemoryCellNucleus<List<E>> nucleus, {
  Map<MemoryAction, Instruction<MemoryCell<List<E>>, Pulse, Pulse>>? catalog,
});

factory MemoryTissueValue.fromNucleus(TissueValue<V> source,
    MemoryCellNucleus<V> nucleus, {Map<...>? catalog});

factory MemoryTissueMap.fromNucleus(TissueMap<K, V> source,
    MemoryCellNucleus<Map<K, V>> nucleus, {Map<...>? catalog});
```

- **Same-link views** share the runtime: every view reports the same
  revision — forensic symmetry.
- **Partial catalogs are fail-closed** capability views: a missing
  action completes with `StateError` instead of running.
- **Capability hiding:** `final Cell view = tissue;` statically hides
  the durability members; `tissue.deputy(...)` and
  `tissue.unmodifiable` keep the tissue type while narrowing.
- The full discipline (instruction catalog, flush context,
  `fromNucleus` composition) is documented in
  `packages/cell_memory/guide/HowTo-Memory.md` §12.

---

## 10. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Open fails with `MemoryCorrupt` after restore | The tissue's `TestTissue` refused the hydrated snapshot | Fix the stored row or the tissue rule; the open fails loudly by design |
| `save()` writes nothing on a fresh tissue | A save is not a persist | Mutate the tissue first, or use `MemoryOpenMode.loadOrSeed` |
| A set/queue snapshot came back in an unexpected order | Snapshots are `List<E>` in insertion/head-to-tail order | Re-add through the tissue members so governance and order agree |
| `MemoryConflict` from `save()` under the fail policy | A concurrent writer won | `resolve(takeRemote)` — the winner hydrates the tissue |
| `StateError: save is not in the catalog` | A partial-catalog capability view | Add the action to the view's catalog, or use the full surface |
| A custom `writeTurn` never writes but the tissue stays dirty | The replacement flush owns the baseline | Call `flush.adoptCommitted` (or set the baseline handles) inside `writeTurn` |

---

## 11. AI Agent Guide (summary block)

- **Layer:** Tissue-Memory — durable snapshots of governed collections
  and scalars.
- **Live signatures:** see sections 2, 3, 4, 9 above; they are pinned
  against `cell: 3.1.0`, `cell_memory: 1.0.1`, `cell_tissue: 3.0.1`,
  and `cell_tissue_memory: 0.1.0`.
- **Use when:** a `TissueList`/`TissueSet`/`TissueQueue`/
  `TissueValue`/`TissueMap` must survive restarts or sync across
  devices.
- **Do NOT use when:** the tissue's row history itself must persist —
  that is a Tissue export/ledger concern, not the latest snapshot.
- **Do NOT confuse with:** `cell_tissue` (the live model) or
  `MemoryCell` (the underlying runtime — the tissue surfaces are typed
  wrappers over it).
- **Verification surface:** `dart test` in `packages/cell_tissue_memory`
  runs `test/guide_howto_memory_test.dart` — the executable mirror of
  the non-Firestore snippets in this guide; `flutter test` in
  `packages/cell_memory_firebase` runs
  `test/cell_tissue_memory_guide_test.dart` — the executable mirror of
  the Firestore snippet. A drifted snippet fails one of the two suites.

---

## 12. Further reading

- `packages/cell_tissue/guide/HowTo-Memory.md` — the Tissue usage view:
  books vs. records, the wire format, governance composition.
- `packages/cell/guide/HowTo-Memory.md` — the Cell-perspective
  application mirror.
- `packages/cell_memory/guide/HowTo-Memory.md` — the canonical
  machinery deep dive.
- `packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md` — the
  Firestore backend and schema-2 rules.
- `packages/cell_tissue/guide/HowTo-Tissue.md` — the tissue model
  itself.
