# HowTo-Memory.md

**Verified against (version pin):**
- `package:cell` — `3.1.0`
- `package:cell_tissue` — `3.0.1`
- `package:cell_memory` — `1.0.1`
- `package:cell_tissue_memory` — `0.1.0`
- Checked on: 2026-12-01
- Next review: on any MAJOR/MINOR bump of the above.

**Audience:** two readers, one contract.
- **Human developer** — read the narrative and copy the snippets; every
  snippet is a complete, compilable shape against the pinned versions.
- **AI agent** — this file is the machine-readable map of what
  durability means for a `Tissue` and which tissue facts the memory
  layer builds on.

**Package this file is about:** `package:cell_tissue` — written from
the **Tissue's usage perspective**. A `Tissue` is a governed, reactive
collection (or scalar): it owns the live model, the mutation gates,
and the book (event history). Durability — provided by
`package:cell_tissue_memory` — records the tissue's **latest
snapshot**; it never duplicates the book. This guide documents the
tissue-side facts that persistence depends on, and how the two
packages compose.

**Mirror:** `packages/cell_tissue_memory/guide/HowTo-Memory.md` is this
guide's sibling — the full application view of durable tissues;
`packages/cell/guide/HowTo-Memory.md` and
`packages/cell_memory/guide/HowTo-Memory.md` are the cell-level
mirrors. Keep the four in sync on any signature change.

---

## Same-directory dependencies

| Sibling | Role |
|---|---|
| `HowTo-Start.md` | The tissue model: books, receptors, governance |
| `HowTo-Tissue.md` | The tissue types and their members |
| `HowTo-Tissue-Advanced.md` | Tissue nuclei, deputies, advanced wiring |
| `packages/cell_tissue_memory/guide/HowTo-Memory.md` | The durable-tissue application view (sibling mirror) |
| `packages/cell/guide/HowTo-Memory.md` | The Cell-perspective application mirror |
| `packages/cell_memory/guide/HowTo-Memory.md` | The canonical machinery deep dive |
| `packages/cell_tissue/lib/src/tissue_list.dart` / `tissue_set.dart` / `tissue_queue.dart` | The collections being persisted |
| `packages/cell_tissue/lib/src/tissue_value.dart` / `tissue_map.dart` | The scalar and the keyed map being persisted |

---

## 0. Where to look (do this before inventing a signature)

Never guess a `Tissue` signature. Resolve it from the source tree:

| Look here | For |
|---|---|
| `packages/cell_tissue/lib/cell_tissue.dart` | The barrel: every tissue export |
| `packages/cell_tissue/lib/src/tissue.dart` | `Tissue<E> implements Cell, Iterable<E>`, `Tissue.fromJson`, the tissue events |
| `packages/cell_tissue/lib/src/tissue_list.dart` | `TissueList.of`, `fromNucleus`, `toJson`, `unmodifiable` |
| `packages/cell_tissue/lib/src/tissue_set.dart` / `tissue_queue.dart` | `TissueSet.of`, `TissueQueue.of` and their wire shapes |
| `packages/cell_tissue/lib/src/tissue_value.dart` / `tissue_map.dart` | `TissueValue(value)` with `value`, `TissueMap.from` |
| `packages/cell_tissue_memory/lib/src/memory_tissue.dart` | `MemoryTissue`, `MemoryTissueValue`, `MemoryTissueMap` — the durability surfaces |
| `packages/cell_memory/lib/src/store.dart` | The store contract every backend implements |

**Imports**

```dart
import 'package:cell_tissue/cell_tissue.dart';                     // the tissue model
import 'package:cell_tissue_memory/cell_tissue_memory.dart';       // durability for tissues
import 'package:cell_memory/cell_memory_io.dart';                  // FileMemoryStore
```

---

## 1. The mental model: a book is not a record

1. **The tissue owns the live model and its gates.** Every mutation
   (`add`, `remove`, `set`, …) passes the tissue's `TestTissue` and is
   recorded in the tissue's **book** — the event history the tissue
   maintains for auditing and replay.
2. **The memory record is the latest snapshot.** `cell_tissue_memory`
   persists what the tissue looks like *now* (a `List<E>` snapshot for
   collections, `V` for values, `Map<K, V>` for maps) with
   revision/generation CAS protection. The book stays in the tissue —
   it is exported through the tissue's wire format, not through
   memory.
3. **Restore goes through the tissue's own members.** The prebuilt
   hydrate replaces the collection via `clear()` + `addAll()`, so a
   restored snapshot still passes tissue governance — and a snapshot
   the tissue refuses fails the open loudly (`MemoryCorrupt`).
4. **Two gates, composed.** The tissue's gate vets *what the model may
   hold*; the memory gate vets *which durability actions may run*.
5. **The wire format belongs to the tissue.** `toJson()` /
   `Tissue.fromJson` are the tissue's; memory consumes a plain
   `MemoryStore`, so any backend (file, Firestore, SQLite) works
   without the tissue knowing.

### 1.1 AI Agent Guide (layer map)

- **Layer:** Tissue (this package) is the model; Tissue-Memory (the
  downstream package) is its latest-snapshot recorder.
- **Use when:** a governed collection needs durability — wire
  `cell_tissue_memory` and keep the tissue as the single source of
  truth.
- **Do NOT use when:** the book itself must persist — use the tissue's
  wire format/export, not memory.
- **Do NOT confuse with:** `MemoryCell` (the underlying runtime) or
  `MemorySnapshot` (the record's view).

---

## 2. What persistence reads from your tissue

The tissue facts the memory layer depends on:

| Tissue fact | How memory uses it |
|---|---|
| The collection contents | `read` samples them (e.g. `toList()`) at flush time — the flush reads the tissue **now** |
| The tissue's mutation members | `hydrate` restores through `clear()` + `addAll()` / `set` — governance stays in force |
| The tissue's pulses | `project` snapshots the collection on every tissue pulse |
| `TissueValue.value` | The scalar snapshot |
| `TestTissue` | A refused hydrate fails the open as `MemoryCorrupt` |

```dart
import 'package:cell_tissue/cell_tissue.dart';

Future<void> main() async {
  // A governed list: only non-negative entries may land.
  final ledger = TissueList.of(
    <int>[0],
    testRule: TestTissue<int, TissueList<int>>(
      (value, {host, arguments, user}) => (value as int) >= 0,
    ),
  );
  ledger.add(1); // accepted and booked
  print(ledger.toList()); // [0, 1]
}
```

---

## 3. Wiring durability: the complete shape

The application view — `MemoryTissue.rememberList` over an in-memory
store — from the tissue's side:

```dart
import 'package:cell_tissue/cell_tissue.dart';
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

  // The tissue remains the model; the memory cell is its recorder.
  tasks.add(3);
  await tissue.save();
  // The tissue reference you passed in is still the model — the
  // wrapper exposes no handle back to it.
  print(tissue.snapshot.revision); // 1
  print(tasks.toList()); // [1, 2, 3]
  await tissue.close();
}
```

The sibling guide (`packages/cell_tissue_memory/guide/HowTo-Memory.md`)
covers the full set: `openList`/`openSet`/`openQueue`, the generic
`open` for custom tissues, `MemoryTissueValue`, `MemoryTissueMap`,
conflicts, and customization.

---

## 4. Restore: governance still applies

A stored snapshot re-enters the tissue through the tissue's own
members — so a row that violates the tissue's rule fails the open,
never silently.

```dart
import 'package:cell_tissue/cell_tissue.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final store = InMemoryMemoryStore();
  final codec = JsonListMemoryCodec<int>();
  // Seed a row the tissue will refuse: negative entries.
  await store.write(MemoryDraft(
    id: 'even',
    payload: [-1],
    codec: codec.name,
    codecVersion: codec.version,
  ));

  final source = TissueList.of(
    <int>[0],
    testRule: TestTissue<int, TissueList<int>>(
      (value, {host, arguments, user}) => (value as int) >= 0,
    ),
  );

  try {
    await MemoryTissue.openList<int>(
      source,
      record: MemoryRecord<List<int>>(
        id: 'even', store: store, codec: codec),
    );
  } on MemoryCorrupt {
    print('the stored snapshot failed tissue governance'); // reached
  }
  await store.close();
}
```

---

## 5. Conflicts: the winner lands in your tissue

The CAS protocol is `cell_memory`'s; the tissue-specific part is where
the winner ends up — hydrated into the tissue through the prebuilt
lifecycle.

```dart
import 'package:cell_tissue/cell_tissue.dart';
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

  final sourceB = TissueList.of(<int>[0]);
  final tissueB = await MemoryTissue.rememberList<int>(
    sourceB,
    record: MemoryRecord<List<int>>(
      id: 'stock', store: store, codec: JsonListMemoryCodec<int>()),
    strategy: strategy,
  );
  sourceB.add(3);
  await tissueB.save(); // revision 2: [1, 2, 3]

  sourceA.add(4);
  try {
    await tissueA.save();
  } on MemoryConflict catch (conflict) {
    print('winner: ${conflict.stored?.payload}'); // [1, 2, 3]
    await tissueA.resolve(const MemoryResolution.takeRemote());
  }
  print(sourceA.toList()); // [1, 2, 3]
  await tissueA.close();
  await tissueB.close();
}
```

---

## 6. File storage: the tissue does not care about the backend

```dart
import 'dart:io';

import 'package:cell_memory/cell_memory_io.dart';
import 'package:cell_tissue/cell_tissue.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final dir = Directory('tasks_data');
  final tasks = TissueList.of(<int>[1, 2]);
  final tissue = await MemoryTissue.rememberList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: FileMemoryStore.directory(dir),
      codec: JsonListMemoryCodec<int>(),
    ),
    infrastructure: const MemoryInfrastructure(ownsStore: true),
  );

  tasks.add(3);
  await tissue.save();
  await tissue.close(); // closes the owned store; the tissue stays live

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

Firestore is the same shape with `FirebaseMemoryStore` +
`firestoreWritePolicy` — see the sibling guide §7 (Flutter only).

---

## 7. The wire format: `toJson` is the tissue's, not memory's

`TissueList.toJson()` / `Tissue.fromJson` encode the tissue's model and
governance for export and reconstruction; `Cell.fromJson` demotes a
tissue wire record to a plain `Cell` (wire version `'1.0.0'`). Memory
is orthogonal: it stores the latest snapshot in the backend's own
shape. When both matter — export the book *and* record the snapshot —
run them side by side:

```dart
import 'package:cell_tissue/cell_tissue.dart';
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

  // The book: the tissue's own wire record.
  final book = tasks.toJson();
  print(book.containsKey('kind')); // true — the tissue wire shape

  // The record: the memory snapshot (a save is not a persist).
  tasks.add(3);
  await tissue.save();
  print(tissue.snapshot.revision); // 1
  await tissue.close();
}
```

---

## 8. Customization from the tissue's side

The instruction catalog, `MemoryFlushContext` deep replacement, and
`MemoryTissue.fromNucleus` surface reconstruction all flow through the
tissue layer unchanged; capability hiding works by static typing:

```dart
import 'package:cell_tissue/cell_tissue.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  final tasks = TissueList.of(<int>[1]);
  final tissue = await MemoryTissue.rememberList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: InMemoryMemoryStore(),
      codec: JsonListMemoryCodec<int>(),
    ),
  );

  // A component that must not see durability gets a plain Cell.
  final Cell view = tissue;
  print(view.id == tissue.id); // true — same link, narrower type

  // Tissue-typed narrowing: deputies and unmodifiable keep the type.
  final MemoryTissue<int, TissueList<int>> loadOnly = await tissue.deputy(
    testRule: MemoryCell.allow({MemoryAction.load}),
  );
  await loadOnly.load();
  await tissue.close();
}
```

The full discipline is in
`packages/cell_tissue_memory/guide/HowTo-Memory.md` §9 and
`packages/cell_memory/guide/HowTo-Memory.md` §12.

---

## 9. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Open fails with `MemoryCorrupt` | The stored snapshot failed the tissue's `TestTissue` | Fix the row or the rule — the open fails loudly by design |
| A mutation is booked but nothing was written | The memory policy is `explicit`, or `project` returned null | `save()` or check the policy |
| A restored set/queue order differs | Snapshots are `List<E>` in insertion/head-to-tail order | Re-add through the tissue members |
| `MemoryConflict` under the fail policy | A concurrent writer won | `resolve(takeRemote)` — the winner hydrates the tissue |
| `StateError: save is not in the catalog` | A partial-catalog capability view | Add the action or use the full surface |

---

## 10. AI Agent Guide (summary block)

- **Layer:** Tissue — the governed live model; its durability recorder
  is `cell_tissue_memory`.
- **Live signatures:** see sections 2, 3, 4, 7, 8 above; they are
  pinned against `cell: 3.1.0`, `cell_tissue: 3.0.1`,
  `cell_memory: 1.0.1`, and `cell_tissue_memory: 0.1.0`.
- **Use when:** a governed collection needs a latest-snapshot record
  beside its book.
- **Do NOT use when:** the book itself must persist — use the tissue's
  wire format.
- **Do NOT confuse with:** `MemoryCell` (the runtime),
  `MemorySnapshot` (the record view), or the tissue's `toJson` (the
  book's wire shape).
- **Verification surface:** `dart test` in `packages/cell_tissue` runs
  `test/guide_howto_memory_test.dart` — the executable mirror of the
  snippets in this guide. A drifted snippet fails the suite.

---

## 11. Further reading

- `packages/cell_tissue_memory/guide/HowTo-Memory.md` — the durable
  tissue application view (sibling mirror).
- `packages/cell/guide/HowTo-Memory.md` — the Cell-perspective
  application mirror.
- `packages/cell_memory/guide/HowTo-Memory.md` — the canonical
  machinery deep dive.
- `HowTo-Tissue.md` / `HowTo-Tissue-Advanced.md` — the tissue model
  itself.
