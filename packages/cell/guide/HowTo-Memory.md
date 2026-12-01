# HowTo-Memory.md

**Verified against (version pin):**
- `package:cell` — `3.1.0`
- `package:cell_memory` — `1.0.1`
- `package:cell_memory_firebase` — `1.0.0` (Flutter only)
- Checked on: 2026-12-01
- Next review: on any MAJOR/MINOR bump of the above.

**Audience:** two readers, one contract.
- **Human developer** — read the narrative and copy the snippets; every
  snippet is a complete, compilable shape against the pinned versions.
- **AI agent** — this file is the machine-readable application map: how
  a `Cell` gains durability through `MemoryCell`, with the file and
  Firestore backends, and where every signature lives.

**Package this file is about:** `package:cell` — written from the
**Cell's perspective**.

**Mirror:** `packages/cell_memory/guide/HowTo-Memory.md` is this
guide's canonical mirror (the machinery deep dive); the tissue mirrors
are `packages/cell_tissue_memory/guide/HowTo-Memory.md` and
`packages/cell_tissue/guide/HowTo-Memory.md`. Keep the four in sync on
any signature change. A `MemoryCell` (`package:cell_memory`) is a
specialized `Cell` that wraps your *domain cell*: the domain cell keeps
owning the value `T`, the memory cell owns the durable record
(revision, generation, status). This guide shows how to apply that to
your cells — in memory, on the local filesystem, and in Cloud
Firestore. The full machinery deep dive (customization seams, conflict
protocol internals, the instruction catalog) lives in
`packages/cell_memory/guide/HowTo-Memory.md`; this file is the
application view and links there.

---

## Same-directory dependencies

| Sibling | Role |
|---|---|
| `HowTo-Start.md` | The Cell framework tour — read first if cells are new |
| `HowTo-Instruction.md` | Instructions, receptors, and pipelines — what MemoryCell builds on |
| `HowTo-Nucleus.md` | The nucleus/surface split — the machinery `MemoryCell` reuses |
| `packages/cell_memory/guide/HowTo-Memory.md` | The canonical memory guide: customization seams, flush context, `fromNucleus` views |
| `packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md` | The Firestore backend: schema-2 rules, multi-client provenance |
| `packages/cell_memory/lib/cell_memory.dart` | The memory surface: `MemoryCell`, `remember`, codecs, policies |
| `packages/cell_memory/lib/cell_memory_io.dart` | `FileMemoryStore` (dart:io only) |
| `packages/cell_memory_firebase/lib/cell_memory_firebase.dart` | `FirebaseMemoryStore`, `firestoreWritePolicy` |

---

## 0. Where to look (do this before inventing a signature)

Never guess a `MemoryCell` signature. Resolve it from the source tree:

| Look here | For |
|---|---|
| `packages/cell_memory/lib/cell_memory.dart` | The barrel: `MemoryCell`, `remember`, `rememberState`, codecs, stores, policies |
| `packages/cell_memory/lib/cell_memory_io.dart` | `FileMemoryStore.directory(...)` — one JSON file per id |
| `packages/cell_memory/lib/src/memory_cell.dart` | `MemoryCell.open`, `MemoryCell.fromNucleus`, the mailbox |
| `packages/cell_memory/lib/src/memory_cell_config.dart` | `MemoryRecord`, `MemoryStrategy`, `MemoryLifecycle`, `MemoryInfrastructure`, `MemoryGovernance` |
| `packages/cell_memory/lib/src/memory_snapshot.dart` | `MemorySnapshot`, `MemoryStatus`, `MemoryConflictPolicy`, `MemoryResolution` |
| `packages/cell_memory/lib/src/codec.dart` | `MemoryCodec`, `JsonMemoryCodec`, `JsonListMemoryCodec`, `JsonMapMemoryCodec` |
| `packages/cell_memory/lib/src/policy.dart` | `MemoryWritePolicy`, `MemoryWriteMode`, `MemoryRetry` |
| `packages/cell_memory_firebase/lib/cell_memory_firebase.dart` | `FirebaseMemoryStore`, `firestoreWritePolicy` |
| `packages/cell/test/guide_howto_memory_test.dart` | Executable mirror of the non-Firestore snippets below |
| `packages/cell_memory_firebase/test/cell_guide_memory_snippets_test.dart` | Executable mirror of the Firestore snippet below |

**Imports**

```dart
import 'package:cell/cell.dart';               // your domain cells
import 'package:cell_memory/cell_memory.dart'; // MemoryCell, remember, codecs, policies
import 'package:cell_memory/cell_memory_io.dart';   // FileMemoryStore (dart:io only)
import 'package:cell_memory_firebase/cell_memory_firebase.dart'; // FirebaseMemoryStore (Flutter only)
```

---

## 1. The mental model from the Cell's perspective

1. **Your domain cell owns `T`.** `Cell.state`, a `TissueValue`, an
   ingress — whatever holds the live value stays the source of truth.
   `MemoryCell.value` is a `MemorySnapshot` (status, revision,
   generation, flags) — never the value itself.
2. **Your cell's pulses are the writes.** The memory cell observes your
   domain cell and *projects* each pulse into the payload shape; a
   flush reads the domain **now** — not the pulse that scheduled it.
3. **`hydrate` is the only way the store mutates your cell.** A load or
   a conflict adoption writes back through `hydrate`; nothing else
   touches the domain from the store side.
4. **One mailbox per record.** `load`, `save`, `resolve`, `attach`,
   `detach`, `unload`, `close`, `remove` run as turns on one FIFO
   queue; every admitted future completes exactly once.
5. **Two gates, composed.** Your domain cell's governance still applies
   to its own mutations; the memory cell adds its own `TestCell` on top
   of the durability actions. The memory gate can only narrow.

### 1.1 AI Agent Guide (layer map)

- **Layer:** Cell (this package) consumes Memory (the durability layer).
- **Use when:** a cell's value must survive a restart (file), sync
  across devices (Firestore), or be replayed deterministically.
- **Do NOT use when:** the value is session-only (`Cell.state` alone),
  you need row history (`cell_tissue`), or the write must not be
  CAS-protected.
- **Do NOT confuse with:** `cell_memory`'s own guide (machinery deep
  dive) — this file is the application view from the domain side.

---

## 2. Quick start: `rememberState` on a `Cell.state`

The shortest real shape: `rememberState` wires both directions —
state → store on update, store → state on load.

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

Future<void> main() async {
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

  counter.update(1);   // accepted pulse -> immediate flush
  await memory.save(); // settle barrier; row revision 1, payload 1

  print(memory.snapshot.status); // MemoryStatus.clean
  print(memory.snapshot.revision); // 1
  await memory.close();
}
```

What just happened:

- The default open mode `load` read the store (miss) and hydrated nothing.
- `counter.update(1)` projected to `1`, marked dirty, and the immediate
  policy flushed once.
- `save()` found the same payload key — it never duplicates.

**Live signatures:**

```dart
Future<MemoryCell<T>> rememberState<T>(
  StateHandle<T> state, {
  required MemoryRecord<T> record,
  T? Function(Pulse pulse)? project,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
});

Future<MemoryCell<T>> remember<T>(
  Cell source, {
  required MemoryRecord<T> record,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryLifecycle<T> lifecycle = const MemoryLifecycle<Never>(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
});
```

---

## 3. Applying `MemoryCell.open` to any Cell

`rememberState` is sugar over `open(domain, ...)`. Use `open` when the
domain is not a `Cell.state` — or when you need the seams between
restore and attach.

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

Future<void> main() async {
  final domain = Cell.state<int>(initial: 0);
  final memory = await MemoryCell.open<int>(
    domain.cell,
    record: MemoryRecord<int>(
      id: 'streak',
      store: InMemoryMemoryStore(),
      codec: JsonMemoryCodec<int>.value(),
    ),
    lifecycle: MemoryLifecycle<int>(
      read: () => domain.cell.value, // flush reads the domain NOW
      hydrate: (value) {
        domain.update(value);
        return true; // an already-current value is not a refusal
      }, // load/adopt writes back through the domain's own gate
      project: (pulse) => pulse.payload as int? ?? 0,
    ),
    strategy: const MemoryStrategy(
      conflict: MemoryConflictPolicy.adopt(),
      write: MemoryWritePolicy(mode: MemoryWriteMode.debounced),
    ),
  );

  await memory.attach(domain.cell);
  domain.update(7);
  print(memory.snapshot.dirty); // true until the debounce flushes
  await memory.close(); // the flush-on-close barrier still runs
}
```

Rules pinned here:

- `read` defaults to the domain `ValueCell.value`; a non-`ValueCell`
  domain without an explicit `MemoryLifecycle.read` is an
  `ArgumentError`.
- `hydrate` is optional, but **`adopt`/`merge` conflict policies
  require it**; without one the policy must be `fail`.
- `project` returning `null` suppresses the pulse — no counter, no
  write. The memory cell is an observer of your cell; nothing you do
  with it changes how the domain behaves on its own.

---

## 4. The snapshot surface and write policies

```dart
MemorySnapshot get snapshot; // status, revision, generation, loaded, dirty, attached, lastError, conflict
Stream<Object> get errors;   // write failures and ingress encoding failures
bool get loaded, dirty, attached, closed;
Object? get lastError;
MemoryEnvelope? get conflict; // the stored row held while conflicted
```

`MemoryStatus`: `unloaded, clean, dirty, saving, conflicted, failed,
closed`.

Write policies decide when the store hears about your cell's pulses:

```dart
// Immediate (default): one coalesced flush per pulse burst.
const immediate = MemoryWritePolicy(); // mode: MemoryWriteMode.immediate

// Debounced + maxWait: quiet-period batching with a starvation bound.
const debounced = MemoryWritePolicy(
  mode: MemoryWriteMode.debounced,
  debounce: Duration(milliseconds: 300),
  maxWait: Duration(seconds: 5),
);

// Explicit: nothing writes until save(); the flush-on-close still runs.
const explicit = MemoryWritePolicy(mode: MemoryWriteMode.explicit);

// Retry transient IO failures up to 3 attempts, 200 ms apart.
const retried = MemoryWritePolicy(retry: MemoryRetry(attempts: 3));
```

- A flush always reads the domain **now** — update your cell, not the
  memory cell.
- Equal payload keys mean clean: the same value is never rewritten.
- A retryable `MemoryIoException` retries; a conflict never retries
  through the IO path — it routes through the conflict policy.

---

## 5. Conflicts from the domain's side

Every write is a compare-and-swap on `(revision, generation)`. When the
store holds a different row than your cell's baseline, the policy
decides — and the domain cell is where the winner lands.

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

Future<void> main() async {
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
        return true;
      },
    ),
    strategy: const MemoryStrategy(
      conflict: MemoryConflictPolicy.fail(),
      write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
    ),
  );
  await memory.attach(domain.cell);

  domain.update(1);
  await memory.save(); // revision 1

  // A concurrent writer wins revision 2 with payload 99.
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
  } on MemoryConflict catch (conflict) {
    print('winner: ${conflict.stored?.payload}'); // 99
    await memory.resolve(const MemoryResolution.takeRemote());
    print(domain.cell.value); // 99 — the stored row was hydrated into the domain
  }
  await memory.close();
}
```

The four policies: `fail` (report + suspend autosave until `resolve`),
`overwrite` (rebase and retry, still CAS-protected), `adopt` (default —
hydrate the stored row, drop local), and `merge` (`fn(local, remote)` →
hydrate → rebase → write). From the domain's side the rule is simple:
**whatever wins, your cell ends up hydrated with it — or the cell stays
dirty and suspended until you resolve.**

---

## 6. File storage: `cell_memory_io`

`FileMemoryStore.directory(root)` keeps one JSON file per id —
`<root>/<id>.json`. It is the standard local-durability backend for
desktop, CLI, and server cells.

```dart
import 'dart:io';

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory/cell_memory_io.dart';

Future<void> main() async {
  final dir = Directory('counter_data');
  final store = FileMemoryStore.directory(dir);

  final counter = Cell.state<int>(initial: 0);
  final memory = await rememberState<int>(
    counter,
    record: MemoryRecord<int>(
      id: 'counter',
      store: store,
      codec: JsonMemoryCodec<int>.value(),
    ),
    strategy: const MemoryStrategy(
      conflict: MemoryConflictPolicy.fail(),
      write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
    ),
    infrastructure: const MemoryInfrastructure(ownsStore: true),
  );

  counter.update(1);
  await memory.save();
  print(memory.snapshot.revision); // 1
  print((await store.read('counter'))!.payload); // 1
  await memory.close(); // idempotent; closes the store because ownsStore

  // The row survived the close: a fresh link restores your cell.
  final reopenedDomain = Cell.state<int>(initial: 0);
  final reopened = await MemoryCell.open<int>(
    reopenedDomain.cell,
    record: MemoryRecord<int>(
      id: 'counter',
      store: FileMemoryStore.directory(dir),
      codec: JsonMemoryCodec<int>.value(),
    ),
    lifecycle: MemoryLifecycle<int>(
      hydrate: (value) {
        reopenedDomain.update(value);
        return true;
      },
    ),
  );
  print(reopened.snapshot.revision); // 1 — the durable record survived
  print(reopenedDomain.cell.value); // 1 — the domain cell was restored
  await reopened.close();
}
```

Rules pinned here:

- The store is `dart:io`-only — use `InMemoryMemoryStore` or a cloud
  backend on web.
- Filesystem failures (including directory creation) surface as
  `MemoryIoException`; a lost CAS race is `MemoryConflict`; calls after
  `close` are `StateError`.
- With `ownsStore: true`, `MemoryCell.close()` closes the store exactly
  once; without it, close the store yourself when every link is done.

---

## 7. Firebase storage: `cell_memory_firebase`

For cells that must sync across devices, `FirebaseMemoryStore` maps one
record to one Firestore document under
`users/{uid}/cell_memory/{id}`. The package is Flutter-only; the store
itself is a normal `MemoryStore`, so everything above (policies,
conflicts, `rememberState`) is unchanged.

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  // One Firestore project, one user id.
  final store =
      FirebaseMemoryStore(firestore: FirebaseFirestore.instance, uid: 'user-a');

  final theme = Cell.state<String>(initial: 'light');
  final memory = await rememberState<String>(
    theme,
    record: MemoryRecord<String>(
      id: 'theme',
      store: store,
      codec: JsonMemoryCodec<String>.value(),
    ),
    strategy: MemoryStrategy(
      conflict: const MemoryConflictPolicy.adopt(), // last write wins by hydrate
      write: firestoreWritePolicy, // the recommended policy for this backend
    ),
  );

  theme.update('dark');
  await memory.save();
  print((await store.read('theme'))!.payload); // dark
  await memory.close();
}
```

The two-device race is the same protocol as §5, with Firestore as the
arbiter:

```dart
// Device A and device B open the same id on the same project.
final cellA = await MemoryCell.open<int>(
  domainA.cell,
  record: MemoryRecord<int>(
    id: 'stock', store: storeA, codec: JsonMemoryCodec<int>.value()),
  lifecycle: MemoryLifecycle<int>(hydrate: (v) { domainA.update(v); return true; }),
  strategy: const MemoryStrategy(
    conflict: MemoryConflictPolicy.fail(),
    write: MemoryWritePolicy(mode: MemoryWriteMode.explicit),
  ),
);
// A saves revision 1; B opens (restores it), saves revision 2;
// A's next save loses the CAS race and throws MemoryConflict —
// handle it exactly as in §5: resolve(takeRemote) hydrates B's row.
```

Rules pinned here:

- `FirebaseMemoryStore.capabilities.recommendedPolicy` reports
  `firestoreWritePolicy` — use it unless you have a reason not to.
- `purgeExpired` deletes expired rows server-side; the schema-2 rules
  and multi-client provenance live in
  `packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md`.
- The Firestore SDK decides the document clock; your cells just read
  and write through the same `MemoryStore` contract.

---

## 8. Lifecycle from the cell's side

```dart
await memory.unload();     // flush-if-dirty, detach, forget baseline; record remains
await memory.remove();     // delete the record; baseline cleared, new generation
await memory.close();      // idempotent; closes an owned store exactly once
```

- `unload()` keeps the durable record and stops emitting — the domain
  cell is free to move on; a later open restores the record.
- `remove()` deletes the row; the next pulse starts a fresh generation.
- A failed `open` never leaks: the error stream closes and an owned
  store is closed before the error rethrows.

---

## 9. Customization from the cell's side

The durability behavior is mix-and-match: nine public instruction
classes, one per `MemoryAction`, injected through
`MemoryInfrastructure.customCatalog`. Override one entry and the other
eight keep their defaults.

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

/// Counts every save command before delegating to the standard flush.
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

Future<void> main() async {
  final store = InMemoryMemoryStore();
  final domain = Cell.state<int>(initial: 0);
  final counting = CountingSaveInstruction<int>();

  final memory = await MemoryCell.open<int>(
    domain.cell,
    record: MemoryRecord<int>(
      id: 'c12', store: store, codec: JsonMemoryCodec<int>.identity()),
    lifecycle: MemoryLifecycle<int>(
      hydrate: (value) { domain.update(value); return true; }),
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
  print(counting.turns); // 1 — the command interposed
  await memory.close();
}
```

Capability hiding works in the other direction too: a component that
only needs a reactive `Cell` should never see `save`/`load`/`remove`.
Assign the memory surface to a plain `Cell` type — or reconstruct views
with `MemoryCell.fromNucleus` — and the durability members disappear
statically:

```dart
final Cell view = memory; // statically a Cell: no save/load/remove in sight
```

The full customization discipline — deep replacement through
`MemoryFlushContext`, partial catalogs as fail-closed capability views,
`MemoryCell.fromNucleus` composition, and the `Cell`/`OpenCell` lenses —
is in `packages/cell_memory/guide/HowTo-Memory.md` §12.

---

## 10. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `ArgumentError` at open: adopt/merge without hydrate | Default conflict policy is adopt | Pass `strategy: MemoryStrategy(conflict: MemoryConflictPolicy.fail())` or a `hydrate` |
| `ArgumentError`: non-ValueCell domain, no `read` | Flush cannot read the domain | Pass `lifecycle: MemoryLifecycle(read: () => ...)` |
| `save()` writes nothing on a fresh cell | A save is not a persist | Use `MemoryOpenMode.loadOrSeed` (or `seed`) or deliver a pulse first |
| `MemoryConflict` from `save()` under the fail policy | A concurrent writer won | Handle it or `resolve(...)`; autosave stays suspended until then |
| `MemoryCorrupt` on load | Stored bytes/codec mismatch | The record is corrupt; fix the writer or remove the row |
| `StateError: ... is closed` after close/unload | Admission latches | Open a new cell for further work |
| A pulse arrived but nothing was written | `project` returned null, or the policy is `explicit`/disabled | Check the projector and `policy.enabled` |
| Stored payload differs from the last pulse | Flush reads the domain now | Update the domain cell, not only the memory cell |

---

## 11. AI Agent Guide (summary block)

- **Layer:** Cell (this package) applying Memory (the durability layer)
  to domain cells.
- **Live signatures:** see sections 2, 3, 4, 6, 7, 9 above; they are
  pinned against `cell: 3.1.0`, `cell_memory: 1.0.1`, and
  `cell_memory_firebase: 1.0.0`.
- **Use when:** a cell must survive restarts (file), sync across
  devices (Firestore), or be replayed deterministically.
- **Do NOT use when:** the value is session-only, or you need row
  history (`cell_tissue`).
- **Do NOT confuse with:**
  `packages/cell_memory/guide/HowTo-Memory.md` (the machinery deep
  dive), `cell_memory_firebase` (a store backend, not the runtime), or
  `MemorySnapshot` (the view, not the value).
- **Verification surface:** `dart test` in `packages/cell` runs
  `test/guide_howto_memory_test.dart` — the executable mirror of the
  non-Firestore snippets in this guide; `flutter test` in
  `packages/cell_memory_firebase` runs
  `test/cell_guide_memory_snippets_test.dart` — the executable mirror
  of the Firestore snippet. A drifted snippet fails one of the two
  suites.

---

## 12. Further reading

- `HowTo-Start.md` — the Cell framework tour.
- `packages/cell_memory/guide/HowTo-Memory.md` — the canonical memory
  guide: customization seams, conflict protocol internals, the
  instruction catalog.
- `packages/cell_memory_firebase/guide/HowTo-Memory-Firebase.md` — the
  Firestore backend and schema-2 rules.
- `packages/cell_memory/doc/seams.md` — the four framework seams.
- `packages/cell_memory_live_demo` — the two-kiosk demo: hydrate
  restore, fail-policy provenance reporting, replay with zero
  divergences.
