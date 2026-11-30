# cell_memory — design

This is the design record for the durable-memory layer. It states the
architecture, the frozen decisions, and the contracts the code must
hold. When a decision changes, this document changes in the same
commit as the code.

Everything here is written against `cell` 3.0.0. The framework
behaviors this layer relies on are pinned by
`test/framework_contract_test.dart`; a framework upgrade that changes
one of them fails that suite first.

---

## 1. Position

`MemoryCell<T>` stays a real `Cell`, so its pulses, deputies and gate
remain the framework's — but it stops owning `T`.

- The **domain cell** owns the value `T`. It is the single source of
  truth: only `hydrate` ever mutates it, and no memory operation
  (`unload`, `remove`, `close`, a failed flush) touches its value.
- The **memory cell** owns the **record**: the stored envelope, the
  baseline (revision, generation, payload key), the write policy, the
  mailbox and the conflict state. Its value is a `MemorySnapshot`,
  never `T`.

The previous two shapes — `open(initial:)` making the memory cell the
owner, and `remember` treating it as a shadow with `seed`, `project`
and echo guards — collapse into one shape: the domain cell feeds the
memory cell through an observer; the memory cell feeds the domain cell
back only through `hydrate`.

```
domain Cell (owns T)                MemoryCell<T> (owns the record)       MemoryStore
ValueCell<T> --pulse--> observer --> mailbox (FIFO) --> flush:            InMemory | File | Firestore
      ^     project (null = skip)         ^   |          read domain value -> encode
      |                                    |   |          -> MemoryCas.decide -> write
      '-- hydrate(T) -> bool <--- load ---'   '-- timers: debounce / maxWait / retry
                                    value: MemorySnapshot   pulses: MemoryPulse   errors: Stream
```

One rule: `MemoryCell` never caches `T`. It reads the domain value at
flush time and keeps only the stored baseline. `MemoryCell.value` is a
snapshot of the record, so never read it expecting `T`.

## 2. Design decisions

These decisions are frozen. Each one is named by its identifier so
tests and code comments can point at the rule they enforce.

- **D1 — The domain cell owns `T`.** `unload`, `remove` and `close`
  never touch the domain value. A failed flush cannot destroy data;
  the caller can retry with a new memory cell against the same store.
- **D2 — `MemoryCell<T> extends CellBase`.** Its value is
  `MemorySnapshot`. Durability operations are `apply` tear-offs, so
  the gate, deputies, `unmodifiable` and transactions are the
  framework's. Pulses go out through synapses.
- **D3 — Binding.** `read` defaults to `ValueCell.value`.
  `hydrate` returns `FutureOr<bool>` and is optional (persist-only).
  A `project` that returns null suppresses the pulse.
- **D4 — `remember` restores before it observes.** Open, load,
  hydrate, then attach. Later hydrations (adopt, merge) rely on the
  compare-based dirtiness of D5; there is no hydrating flag.
- **D5 — Dirtiness is decided by codec comparison at flush.** A pulse
  only sets a touched flag; the flush compares the encoded payload
  against the baseline key. O(1) per pulse, and hydration echoes
  become no-ops.
- **D6 — Round-trip invariant.** Whatever is written can be read back
  by the same codec. A null domain value with a non-nullable codec
  writes nothing and reports `MemoryNotSerializable` once.
- **D7 — One serial FIFO mailbox runs every operation.**
  `close()` latches admission at call time and the queue drains first.
  Every admitted command's future completes exactly once.
- **D8 — The store assigns the next revision and returns the
  committed envelope.** One pure `MemoryCas.decide` runs inside every
  store's atomic section. Numbering bugs are impossible by
  construction.
- **D9 — Conflict policy.** `fail`, `overwrite`, `adopt` (the
  default) or `merge(fn)`. Under `fail` the cell enters `conflicted`
  and suspends autosave until `resolve`. Conflicts are recoverable
  with no hot loop.
- **D10 — `ownsStore` defaults to false**, and ownership is released
  on every failure path, including a failed `open`. Stores are meant
  to be shared.
- **D11 — The codec carries `version` and optional `migrate`.** The
  envelope has first-class `expiresAt`, `codecVersion` and an open
  `meta` map. Payload evolution happens without envelope bumps.
- **D12 — Gate.** A `TestCell` over the closed `MemoryAction` enum,
  evaluated by the framework before I/O. Denial is the framework's
  `StateError`. Autosave is gated by the principal's rule only.
- **D13 — `Context` is real, on the `MemoryCell`.** It does not
  constrain the domain cell, and the docs say so.
- **D14 — Two lifetimes.** The domain cell's `EphemeralPolicy`
  triggers a final flush and an `unloaded` pulse. `ttl` stamps
  `expiresAt` on the row. The two are independent.
- **D15 — Time and scheduling are injected.** `MemoryClock` and a
  virtual-time `MemoryScheduler` make tests deterministic and replay
  reproducible.
- **D16 — Stores declare capabilities.** `crossProcessCas`,
  `serverClock`, `nativeTtl`, and an optional `recommendedPolicy`.
  Applications can warn instead of assuming.
- **D17 — One write axis.** `immediate` (default, coalescing while a
  write is in flight), `debounced`, `explicit`, plus `maxWait` and a
  retry policy. Crash-safe by default; debounce is opt-in for hot
  paths.
- **D18 — Instruction seam equals codec decorators plus the
  `MemoryCell` receptor.** No stage pipeline; symmetric by
  construction.
- **D19 — Framework behavior is pinned by contract tests.** Replay is
  a host policy (`MemoryWritePolicy.replay`, `restore: false`). No
  private framework state.
- **D20 — Envelope schema 2.** Schema 1 and unknown top-level keys
  fail closed as `MemoryCorrupt`. The first published version of this
  package is `1.0.0`.

## 3. Public API

```dart
final class MemorySnapshot {
  final MemoryStatus status;   // unloaded | clean | dirty | saving | conflicted | failed | closed
  final int revision;          // 0 until a write lands
  final String? generation;    // null until the first create
  final bool loaded, dirty, attached;
  final Object? lastError;
  final MemoryConflict? conflict;
}

enum MemoryAction { apply, load, save, resolve, unload, attach, detach, close, remove }

final class MemoryCell<T> extends CellBase {
  static Future<MemoryCell<T>> open<T>(
    Cell domain, {
    required String id,
    required MemoryStore store,
    required MemoryCodec<T> codec,
    T? Function()? read,                         // default: ValueCell.value
    FutureOr<bool> Function(T value)? hydrate,   // null: persist-only
    T? Function(Pulse pulse)? project,           // null result suppresses the pulse
    Context context = Context.system,
    MemoryWritePolicy policy = const MemoryWritePolicy(),
    MemoryConflictPolicy onConflict = const MemoryConflictPolicy.adopt(),
    Duration? ttl,
    bool restore = true,                         // load and hydrate on open
    bool persistInitial = false,
    bool ownsStore = false,
    MemoryScheduler? scheduler,
    MemoryClock? clock,
  });

  MemorySnapshot get value;                      // a snapshot, never T
  Stream<Object> get errors;
  String get memoryId;

  Future<LoadResult<T>> load();                  // restored value + applied flag
  Future<MemoryEnvelope?> save();                // null when already clean
  Future<void> resolve(MemoryResolution r);      // keepLocal | takeRemote | merge(fn)
  Future<void> attach();   Future<void> detach();
  Future<void> unload();                         // flush, detach, forget baseline
  Future<void> remove({bool detach = true, MemoryVersion? ifVersion});
  Future<void> close();                          // terminal, idempotent

  Future<MemoryCell<T>> deputy({TestCell? testRule});  // shares one runtime, narrows only
  MemoryCell<T> get unmodifiable;                // mutators throw UnsupportedError
  static TestCell allow(Set<MemoryAction> actions);
}

// Front doors. 'Remember the last settings across restarts' stays one call.
Future<MemoryCell<T>> remember<T>(Cell domain, { /* open options */ });      // open, restore, attach
Future<({StateHandle<T> state, MemoryCell<T> memory})> rememberState<T>({    // creates both
  required T initial, required String id, required MemoryStore store, required MemoryCodec<T> codec,
  /* policy options */
});

final class MemoryWritePolicy {
  const MemoryWritePolicy({
    this.mode = MemoryWriteMode.immediate,       // immediate | debounced | explicit
    this.debounce = const Duration(milliseconds: 300),
    this.maxWait = const Duration(seconds: 5),   // bounds starvation under a pulse stream
    this.retry = const MemoryRetry.transient(),  // retryable IO only, never corrupt or conflict
    this.enabled = true,
  });
  static const replay = MemoryWritePolicy(enabled: false);
}
```

`remember` order: open (restore, with the observer down), hydrate,
attach. If hydrate or attach throws, close the cell (releasing an
owned store) and rethrow. The class doc states the crash window
honestly: with `debounced` or `explicit`, an unflushed value can be
lost with the process.

## 4. Envelope, codec and store contract

**Envelope (schema 2):** `id`, `revision`, `generation`, `updatedAt`,
`expiresAt?`, `codec`, `codecVersion`, `payload`, `sourceCellId?`
(refreshed from the domain id on every write), `meta?`. Schema 1 and
unknown top-level keys are `MemoryCorrupt`. Unknown `meta` keys are
ignored.

**Codec:**

- `MemoryCodec<T>`: `name`, `version`, `encode`, `decode`,
  `acceptsNull`, optional `migrate(fromVersion, payload)`.
- Typed constructors: `JsonMemoryCodec.value<T>()` for primitives,
  `.list<E>()`, `.map<V>()` (elements are cast, so `List<int>`
  loads), `.of<T>(toJson, fromJson, version, migrations)`.
- Null rule: a domain value of null with `acceptsNull` false writes
  nothing and reports `MemoryNotSerializable` once. A `project` that
  returns null is not an error; it suppresses the pulse.
- Error taxonomy: only `FormatException`, `TypeError` and
  `MemoryCorrupt` from `decode` classify as `MemoryCorrupt`. Any other
  exception propagates unchanged and is reported as a codec bug.
- An older `codecVersion` runs `migrate` and marks the record touched
  so the migrated payload is written back. A newer version is
  `MemoryCorrupt(unsupported)`.
- `verifyOnWrite` (on in debug and tests) asserts that
  `decode(encode(v))` equals `v`.
- Persistence of `T` goes through the codec only. `Cell.toJson`
  writes a cell, not a `T`.

**Store contract:**

```dart
abstract interface class MemoryStore {
  String get name;
  MemoryStoreCapabilities get capabilities;
  Future<MemoryEnvelope?> read(String id);                                    // absent or expired -> null
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}); // null = must be absent
  Future<void> remove(String id, {MemoryVersion? ifVersion});
  Future<List<String>> list();
  Future<int> purgeExpired({DateTime? now});
  Future<void> close();                                                       // idempotent
}
typedef MemoryVersion = ({int revision, String generation});
```

**`MemoryCas.decide(stored, draft, expected)`** is pure and returns
`commit(nextRevision)`, `alreadyApplied(stored)` or `conflict(stored?)`:

- `expected == null` and stored absent: commit revision 1.
- `expected == null` and stored present: `alreadyApplied` if the
  content matches at revision 1 (lost-response create), otherwise
  conflict.
- Generation mismatch: conflict (the ABA guard), unless
  `alreadyApplied`.
- `expected.revision == stored.revision`: commit `+1`.
- `expected.revision + 1 == stored.revision` with the same content:
  `alreadyApplied` (lost-response update).
- Anything else: conflict.
- Content equality means generation, codec, codec version and
  canonical payload. Revision and `updatedAt` are excluded.

**Clauses every store must satisfy** (all enforced by the conformance
battery):

| # | Clause |
| --- | --- |
| C1 | `read` is side-effect free and returns a defensive copy. A decoded value never aliases a stored row. |
| C2 | `write` is atomic per id and runs `MemoryCas.decide` inside the atomic section. The store assigns the revision. |
| C3 | Expired is equivalent to absent for read, write, CAS and list. Creating over an expired row succeeds. |
| C4 | Typed errors only: `MemoryCorrupt`, `MemoryConflict(stored?)`, `MemoryIoException(cause, retryable)`, and `StateError` after close. Invalid UTF-8 is `MemoryCorrupt`. |
| C5 | Ids are validated against `MemoryIdGrammar` before any IO, in every mode. |
| C6 | `close` is idempotent, drains admitted calls, and later calls throw `StateError`. |
| C7 | `list` is a settled snapshot, excludes expired rows, and names malformed entries in a `MemoryCorrupt`. |
| C8 | Cross-process atomicity is claimed only if `capabilities.crossProcessCas` is true. |

Shared helpers replace the code duplicated across the old stores:
`KeyedSerializer` (per-id chain, optional case folding) and
`StoreLifecycle`.

## 5. Runtime semantics

**Commands.** `load`, `save`, `resolve`, `unload`, `remove`,
`attach`, `detach` and `close` are `apply` tear-offs, so the framework
runs the gate, deputies and `Cell.transaction` over them. Each
admitted command runs as one turn on a FIFO mailbox and completes its
future exactly once, whether it succeeds, fails, is denied, or hits a
closed or invalidated cell. `close()` latches admission when it is
called; commands already queued drain first.

**Observer effect.** Synchronous adopt, enqueue-only IO. It never
awaits a write. Write errors go to `errors`, never into the broadcast.

1. If closed or closing, return. Cycle protection is the runtime's
   own echo guard, verified against the framework: the framework
   delivers only fresh-root pulses through a cell's own synapses (an
   in-wave descendant whose root already visited the emitting cell is
   terminated silently), so `applied` is built as a fresh root whose
   `source` is the memory cell, and a memory pulse whose source is
   the memory cell is never adopted again. The domain cell's own
   `TestCell` gate remains the second line of defense.
2. Run `project`. A null result suppresses the pulse.
3. Encode to verify serializability, increment the pulse counter, set
   `touched`, and emit `applied`.
4. If the domain cell is invalidated, a final flush runs on close and
   `unloaded` is emitted. The row is not deleted.
5. Otherwise schedule by mode: `immediate` enqueues one flush
   (coalesced while a write is in flight), `debounced` arms a debounce
   timer and a `maxWait` timer, `explicit` does nothing.
6. If `enabled` is false, nothing is scheduled.

**`flush`.**

1. Read the domain value now, not the value from the pulse that
   scheduled the write. Encode it. Apply the null rule.
2. If the payload key equals the baseline key, the cell is clean;
   return null.
3. A cell with no baseline and no touched pulse does not create: a
   plain `save()` on a fresh cell is a no-op. Only
   `open(persistInitial: true)` passes the create allowance.
4. Build a draft. The generation is the baseline's, or one pending
   generation minted once on create. Stamp `expiresAt = now + ttl`
   when `ttl` is set.
5. `store.write` with `expected` from the baseline, wrapped in the
   retry policy (retryable IO only).
6. On success, adopt the committed envelope. If the pulse counter
   moved during the write, stay touched and reschedule. Otherwise go
   clean. Emit `stored`.
7. On `MemoryConflict`, apply the conflict rules below.
8. On any other error, report it, emit `failed`, and complete the
   caller with the error. No retry beyond the policy, and no hot
   loop.

**Conflict rules.**

- *Row vanished* (`stored == null`): if `ttl` is set, recreate once
  with a fresh generation. Otherwise treat it as a conflict.
- *`fail`*: status `conflicted`, the stored row is held in the
  snapshot, autosave is suspended, and `save()` fails fast without IO
  until `resolve`.
- *`overwrite`*: rebase the baseline to the stored row and retry, at
  most 3 attempts, still CAS-protected.
- *`adopt`* (the default): decode the stored payload, hydrate the
  domain cell, set the baseline to it, and emit `conflicted` (carrying
  the local value) then `resolved` (carrying the adopted value). The
  local change is dropped. `adopt` needs `hydrate`: without one the
  default is `fail`, and choosing `adopt` explicitly is a construction
  error. If `hydrate` returns false the cell enters `conflicted`, as
  under `fail`.
- *`merge(fn)`*: compute `fn(local, remote)`, hydrate, rebase, write.
- `resolve(keepLocal | takeRemote | merge)` performs the same actions
  manually.

**`load()`.**

1. Capture the pulse counter, read the envelope, check the codec name,
   migrate, decode.
2. Adopt the baseline (revision, generation, payload key) before
   touching the domain.
3. If the counter moved during the read, the live value wins: do not
   hydrate, mark touched, schedule a write.
4. Otherwise call `hydrate(restored)`. A `false` result is
   [MemoryCorrupt] (the domain refused the restore) and fails the
   load; `applied` is only true when the hydrate accepted.
5. The hydration pulse finds equal keys at flush and writes nothing.
6. On a miss the baseline is absent. `persistInitial` writes the
   domain value once through the create allowance.

**`unload`, `remove`, `close`.**

- `unload`: flush when touched, detach, forget the baseline, emit
  `unloaded`, then latch closed. The domain value is untouched, and
  the durable record remains.
- `remove`: drain, `store.remove` under the baseline version guard
  (or an explicit `ifVersion`), baseline becomes absent, `touched =
  false`. It detaches by default. With `detach: false`, the next
  pulse recreates the row under a new generation.
- `close`: flush when loaded and touched, capturing any error. Detach,
  cancel timers, close the error stream, release the store only if
  owned, then rethrow the flush error. Idempotent, including two
  calls made before the first turn runs. The domain keeps its value,
  so the caller can retry with a new `MemoryCell`.

## 6. The four seams

| Seam | Where it lives |
| --- | --- |
| `Instruction` | Codec decorators (encrypt, compress, redact, migrate) for payloads, symmetric by construction. The `MemoryCell` receptor for emitted pulses. `project` for pulse admission. |
| `TestCell` | The domain cell's own rule gates `T`. The `MemoryCell`'s rule gates `MemoryAction`. Two real `TestCell`s, never one rule seeing both. Denial is `StateError('<action> rejected')` with no store call. |
| `Context` | Real context on the `MemoryCell`. A deputy outside its lineage gets the framework's causal-integrity error. It does not constrain the domain cell. |
| `EphemeralPolicy` | The domain cell's policy triggers the final flush and `unloaded`. `ttl` stamps `expiresAt`. A short-lived cell with a long `ttl` leaves the last value for the next process. |

Deputies share one runtime (store, codec, baseline, mailbox) and only
narrow. `deputy == principal` with the same `hashCode`, `Cell.id` and
`memoryId`, and `deputy()` with default arguments returns the same
instance. Observation stays directional: an action through a deputy is
mirrored to the principal's observers, not the reverse.
`unmodifiable` is a view whose mutators complete with
`UnsupportedError` futures — one failure shape on every path.

## 7. Packages and stores

| Package | Depends on | Ships |
| --- | --- | --- |
| `cell_memory` | `cell`, `meta` (web-safe) | Envelope, codec, policy, clock, scheduler, `MemoryCas`, store contract, `MemoryCell`, `remember`, `rememberState`, `InMemoryMemoryStore`. `cell_memory_io.dart` ships `FileMemoryStore`. |
| `cell_memory_conformance` | `cell_memory`, `test` | Store battery, `FlakyStore` fault injector, model-based fuzz harness. |
| `cell_memory_firebase` | `cell_memory`, `cloud_firestore` | `FirebaseMemoryStore`, ported. Firestore only. |

**Store notes.**

- *In-memory:* the reference. Full contract including expiry. A
  driver that disagrees with it is wrong.
- *File:* directory mode only. Tmp, flush, atomic rename, with unique
  tmp names so concurrent processes cannot clobber each other. Reads
  never mutate, and a lone tmp reads as absent because it was never
  acknowledged. A cached name index feeds the case-collision check on
  read, write and remove. Stale tmp files are swept on `list`.
  In-process CAS only (`crossProcessCas: false`). The class doc claims
  no more than: a torn file is never read as a record.
- *Firestore:* `runTransaction` with `txn.get`, then
  `MemoryCas.decide`. The transaction re-reads on every attempt and
  never reuses the first snapshot. The rules file changes in the same
  commit: `expiresAt` in `hasOnly`, generation frozen after create,
  revision moves by exactly one, `updatedAt` required. Documents over
  1 MiB fail as `MemoryNotSerializable`. No snapshot listener (it
  would echo `stored` back), no offline queue. About one sustained
  write per second per document, so the store's `recommendedPolicy`
  is debounced.
- *Deferred:* SQLite (`cell_memory_sqlite`, gate: two `Database`
  handles on one file, `BEGIN IMMEDIATE`, WAL, `busy_timeout`) and
  RTDB. The store contract is enough to add either later.

## 8. Test strategy

- **Conformance suite** is a package, so any store can run the same
  battery.
- **Fault injection** via `FlakyStore`: fail on the Nth call, drop
  the response after commit, slow calls to force interleavings.
- **Model-based fuzz** checks the runtime invariants: round-trip; no
  lost acknowledged write; revision monotonic per generation; no
  resurrection after remove; the domain is mutated only by hydrate;
  no store call after close; every admitted command's future
  completes.
- **Determinism:** virtual-time scheduler and clock, no real sleeps.
- **CI matrix:** ubuntu, macOS and Windows, SDK 3.5.0 and stable, a
  web-compile check of the core, repeated runs for flakiness, and an
  emulator job for Firestore.
