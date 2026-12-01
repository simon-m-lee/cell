# HowTo-Memory-Firebase.md

**Verified against (version pin):**
- `package:cell` — `3.0.0`
- `package:cell_memory` — `1.0.0`
- `package:cell_memory_firebase` — `1.0.0`
- `package:cloud_firestore` — `^5.0.0`, `package:firebase_core` — `^3.0.0`
- Checked on: 2026-11-30
- Next review: on any MAJOR/MINOR bump of the above.

**Audience:** two readers, one contract.
- **Human developer** — the runnable recipe for durable, multi-client state
  on Cloud Firestore, with the rules and the emulator commands.
- **AI agent** — the machine-readable map of `FirebaseMemoryStore`: live
  signatures, the schema-2 document shape, the rule invariants, and the
  verification surface (the scripted-double suite + the node rules
  harness).

**Package this file is about:** `package:cell_memory_firebase` — the
Cloud Firestore backend for `package:cell_memory`. Read
`HowTo-Memory.md` first: this file assumes the domain-binding model
(domain owns `T`, memory owns the record, `hydrate` restores).

---

## Same-directory dependencies

| Sibling | Role |
|---|---|
| `HowTo-Memory.md` | The runtime: open/remember, policies, conflicts, lifecycle |
| `packages/cell_memory_firebase/lib/src/firebase_store.dart` | `FirebaseMemoryStore`, `encodeDocument`, `decodeDocument`, `firestoreWritePolicy` |
| `packages/cell_memory_firebase/firestore.rules` | The canonical schema-2 rules; deploy from this file |
| `packages/cell_memory_firebase/tool/rules/rules.test.mjs` | Node rules harness (runs under the emulator) |
| `packages/cell_memory_firebase/test/firebase_store_test.dart` | Scripted-double suite: the store contract, offline |
| `packages/cell_memory_live_demo` | The two-kiosk demo: race provenance, hydrate restore |

## 0. Where to look (do this before inventing a signature)

| Look here | For |
|---|---|
| `packages/cell_memory_firebase/lib/cell_memory_firebase.dart` | The barrel |
| `packages/cell_memory_firebase/lib/src/firebase_store.dart` | Live signatures, document mapping, error mapping |
| `packages/cell_memory_firebase/firestore.rules` | The shipped rules (schema 2) |
| `packages/cell_memory_firebase/test/` | `firebase_store_test.dart` (double), `mapping_test.dart` (wire shape) |
| `packages/cell_memory_firebase/integration_test/two_client_test.dart` | The release gate: two clients racing one id |

**Imports**

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
```

---

## 1. The store's posture (read before writing code)

1. **One path per user.** Documents live at
   `users/{uid}/cell_memory/{id}`. The store takes the Auth uid at
   construction; the rules verify `request.auth.uid == uid`.
2. **Server-first.** Reads default to `Source.server` — no silent
   stale-cache load; an offline read surfaces as `MemoryIoException`.
3. **Every write is a transaction.** The compare-and-swap decision
   (`MemoryCas.decide`) runs *inside* the transaction callback; a blind
   `set` can never win a lost race. The committed envelope is returned,
   with `updatedAt` as the server timestamp on the wire.
4. **One sustained write per second per document.** Use
   `firestoreWritePolicy` for pulse streams; the store itself never
   silently queues offline edits.
5. **The document is capped at 1 MiB.** The store measures before the
   request and throws `MemoryNotSerializable` with the size in the message.

### 1.1 AI Agent Guide (layer map)

- **Layer:** Memory backend — a `MemoryStore` implementation, not a
  runtime. Everything in `HowTo-Memory.md` applies unchanged on top.
- **Use when:** values must sync across devices/processes through
  Firestore, with cross-process CAS.
- **Do NOT use when:** offline-first queuing or `collectionGroup` queries
  are required — v1 is request/response only.
- **Do NOT confuse with:** the in-memory/file stores (same contract,
  different backends) or `cell_memory_live_demo` (a demo, not a backend).

---

## 2. Setup: Firebase app, auth uid, store

```dart
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

Future<FirebaseMemoryStore> openStore() async {
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'your-api-key',
      appId: 'your-app-id',
      messagingSenderId: 'your-sender-id',
      projectId: 'your-project-id',
    ),
  );
  final uid = 'resolved-auth-uid'; // from your auth flow, never hardcoded
  return FirebaseMemoryStore(
    firestore: FirebaseFirestore.instance,
    uid: uid,
    readSource: Source.server, // the default
  );
}
```

Constructor contract: a `uid` that is empty or contains `/` is an
`ArgumentError` before any request; the store never reads
`FirebaseAuth.instance` itself — one store per signed-in session, closed
on sign-out.

**Live signature:**

```dart
FirebaseMemoryStore({
  required FirebaseFirestore firestore,
  required String uid,
  Source readSource = Source.server,
  Duration transactionTimeout = const Duration(seconds: 30),
  int transactionMaxAttempts = 5,
})
```

Capabilities it declares:

```dart
MemoryStoreCapabilities(
  crossProcessCas: true,
  serverClock: true,
  nativeTtl: false, // expiry is checked at read; purgeExpired sweeps
  recommendedPolicy: firestoreWritePolicy,
);
```

---

## 3. Real shape: a settings value that follows every device

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';

Future<void> main() async {
  // ... Firebase.initializeApp and uid resolution from section 2.
  final store = FirebaseMemoryStore(
    firestore: FirebaseFirestore.instance,
    uid: 'resolved-auth-uid',
  );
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
      write: firestoreWritePolicy, // debounced 1 s: Firestore's write budget
    ),
  );

  theme.update('dark');   // accepted pulse -> one transaction per quiet period
  await memory.save();    // settled write; returns the committed envelope
  print((await store.read('theme'))!.payload); // 'dark'
  await memory.close();   // does NOT close the store unless ownsStore
  await store.close();
}
```

Notes pinned here:

- `adopt` + `hydrate` (via `rememberState`) means another device's newer
  theme is hydrated into this device's state on conflict.
- `firestoreWritePolicy` = debounced at 1 second; a fast pulse stream
  coalesces into one transaction.

---

## 4. Conflict provenance: the two-kiosk pattern

When you must *show* who won rather than silently adopt:

```dart
// Two stores on the same Firestore project, one per client.
final storeA = FirebaseMemoryStore(firestore: dbA, uid: uid);
final storeB = FirebaseMemoryStore(firestore: dbB, uid: uid);

// Client A creates revision 1.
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
await cellA.save(); // revision 1, generation G

// Client B loads the same row and wins revision 2.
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
await cellB.save(); // revision 2

// Client A, which has not reloaded, now loses the race.
domainA.update(2);
try {
  await cellA.save();
} on MemoryConflict catch (conflict) {
  final winner = conflict.stored!;
  print('expected ${conflict.expected}, '
      'winner revision ${winner.revision} '
      'generation ${winner.generation} payload ${winner.payload}');
  domainA.update(winner.payload as int); // manual adoption
  // Rebase onto the winner and resume autosave. The adopted value
  // equals the baseline, so this flush writes nothing — it only
  // clears the conflict latch.
  await cellA.resolve(const MemoryResolution.keepLocal());
}
```

Under `fail`, autosave stays suspended until `resolve` — the provenance
report above is exactly what `packages/cell_memory_live_demo` ships.

---

## 5. The document shape on the wire (schema 2)

```dart
Map<String, dynamic> encodeDocument(MemoryEnvelope envelope);
MemoryEnvelope decodeDocument(String id, Map<String, dynamic> data);
```

Every document carries exactly these keys (order as written by the
store):

```text
schema = 2
id             (== the path segment)
revision       (int, >= 1)
generation     (32 lowercase hex chars)
updatedAt      (server timestamp; rules require updatedAt == request.time)
expiresAt      (optional timestamp)
codec          (non-empty string)
codecVersion   (int, >= 1)
payload        (ALWAYS a JSON string — including null, [], {})
sourceCellId   (optional string)
meta           (optional map)
```

Strictness pinned here:

- Unknown keys, schema ≠ 2, id mismatch, bad revision/generation,
  non-string payload, non-timestamp `updatedAt`/`expiresAt` → `MemoryCorrupt`.
- `decodeDocument` never deletes the document; a corrupt row fails the
  read so the next write cannot silently overwrite it.

---

## 6. The rules (deploy exactly this file)

`packages/cell_memory_firebase/firestore.rules` is canonical. The core:

```text
match /users/{uid}/cell_memory/{memoryId} {
  allow read:   if signedIn(uid);
  allow create: if signedIn(uid) && validCreate(memoryId);
  allow update: if signedIn(uid) && validUpdate(memoryId);
  allow delete: if signedIn(uid);
}
```

- `validCommon`: the schema-2 keys above; id grammar
  `^[A-Za-z0-9._-]{1,128}$` (not `.`/`..`); generation pattern
  `^[0-9a-f]{32}$`; `updatedAt == request.time`; payload a string; codec
  non-empty; `codecVersion > 0`.
- `validCreate`: `revision == 1`.
- `validUpdate`: `revision == resource.data.revision + 1`, same id,
  same schema, **same generation** — the generation freeze that closes
  the delete-and-recreate ABA hole.

Deploy and verify:

```bash
firebase deploy --only firestore:rules
firebase emulators:exec --only firestore \
  --project demo-cell-memory "node tool/rules/rules.test.mjs"
```

The acceptance gate (needs firestore + auth emulators):

```bash
firebase emulators:exec --only firestore,auth --project demo-cell-memory \
  "flutter drive --driver=test_driver/integration_test.dart \
    --target=integration_test/two_client_test.dart -d chrome"
```

---

## 7. remove, list, expiry

```dart
// Guarded delete: refuse to remove a row someone else advanced.
await store.remove(
  'theme',
  ifVersion: (revision: 2, generation: memory.value.generation!),
); // MemoryConflict when the stored row differs

// Live ids only; expired rows are excluded; a bad id fails the call.
final ids = await store.list();

// Sweep expired rows; returns how many were deleted.
final swept = await store.purgeExpired();
```

- `ttl: Duration(...)` on the cell stamps `expiresAt`; expired rows read
  as absent, a create wins over them, and `purgeExpired` physically
  deletes them.

---

## 8. Error mapping and limits

| Firestore failure | Surfaces as |
|---|---|
| permission-denied, unavailable, offline | `MemoryIoException` |
| unavailable / deadline-exceeded | `MemoryIoException` with `retryable: true` |
| CAS race inside the transaction | `MemoryConflict(expected, stored)` |
| malformed stored document | `MemoryCorrupt` |
| payload not JSON-encodable or > 1 MiB | `MemoryNotSerializable` |

The runtime retries only retryable IO per `MemoryWritePolicy.retry`;
conflicts and corruption are never retried through the IO path.

---

## 9. Testing without a project

`test/firebase_store_test.dart` runs the whole store contract against a
scripted `FirebaseFirestore` double — no network, no emulator, no Java —
and `test/guide_firebase_snippets_test.dart` mirrors the construction,
sync, two-cell race, remove, list, and purge snippets in this guide, so a
drifted snippet fails the suite:

```bash
cd packages/cell_memory_firebase
flutter test
```

`test/mapping_test.dart` pins the wire shape; `tool/rules/rules.test.mjs`
evaluates the real rules under the emulator (section 6).

---

## 10. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `MemoryIoException` permission-denied on every write | Rules not deployed or wrong uid | Deploy `firestore.rules`; construct the store with the signed-in uid |
| Rules deny a valid update | Generation changed across the write | The cell reuses its loaded generation; a stale cell after delete-and-recreate conflicts by design |
| `MemoryNotSerializable` with a byte count | Document over the 1 MiB cap | Split the value or store an id and keep the blob elsewhere |
| Reads return stale data | `readSource` overridden to cache | Use the default `Source.server` |
| `updatedAt` differs from client clock | The wire carries the server timestamp | The returned envelope's `updatedAt` is the client stamp; the durable one is the server's |
| Post-close call throws `StateError` | Store lifecycle latched | Close on sign-out; build a fresh store per session |

---

## 11. AI Agent Guide (summary block)

- **Layer:** Memory backend — implements the `MemoryStore` contract from
  `cell_memory` 1.0.0 on Cloud Firestore.
- **Live signatures:** `FirebaseMemoryStore({firestore, uid, readSource,
  transactionTimeout, transactionMaxAttempts})`, `firestoreWritePolicy`,
  `encodeDocument`, `decodeDocument` — pinned at
  `cell_memory_firebase: 1.0.0`.
- **Use when:** cross-device persistence over Firestore with
  cross-process CAS and per-user isolation via `users/{uid}/cell_memory`.
- **Do NOT use when:** offline queueing or cross-user collection queries
  are required.
- **Do NOT confuse with:** `InMemoryMemoryStore`/`FileMemoryStore` (same
  contract, other backends) or the Firestore SDK's own `set/get` (bypass
  the store only for out-of-band admin work).
- **Verification surface:** `flutter test` (34 tests, offline), the node
  rules harness under the emulator, and the two-client acceptance test.

---

## 12. Further reading

- `HowTo-Memory.md` — the runtime this backend serves.
- `packages/cell_memory_firebase/firestore.rules` — the shipped rules.
- `packages/cell_memory_live_demo` — the working two-kiosk application
  (hydrate restore, provenance on conflict, replay).
