# cell_memory package - Test Verification Report

**Generated:** 2026-11-28
**Package:** cell_memory (v1.1.0)
**Test Files Analyzed:** 15
**Total Tests:** 155 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [attach_test.dart](#file-1-attach_test.dart-13-tests)
  - [codec_test.dart](#file-2-codec_test.dart-8-tests)
  - [concurrency_test.dart](#file-3-concurrency_test.dart-2-tests)
  - [deputy_test.dart](#file-4-deputy_test.dart-4-tests)
  - [envelope_test.dart](#file-5-envelope_test.dart-16-tests)
  - [file_store_test.dart](#file-6-file_store_test.dart-19-tests)
  - [in_memory_store_test.dart](#file-7-in_memory_store_test.dart-9-tests)
  - [memory_cell_chain_test.dart](#file-8-memory_cell_chain_test.dart-8-tests)
  - [memory_cell_deputy_test.dart](#file-9-memory_cell_deputy_test.dart-13-tests)
  - [memory_cell_nucleus_test.dart](#file-10-memory_cell_nucleus_test.dart-7-tests)
  - [memory_cell_test.dart](#file-11-memory_cell_test.dart-32-tests)
  - [memory_pulse_test.dart](#file-12-memory_pulse_test.dart-4-tests)
  - [replay_silence_test.dart](#file-13-replay_silence_test.dart-2-tests)
  - [store_contract_suite.dart](#file-14-store_contract_suite.dart-16-tests)
  - [store_lifecycle_test.dart](#file-15-store_lifecycle_test.dart-2-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_memory test suite contains **155 unit tests** across **15 files** in `test/`. Counts are `test(` declarations.

The library under test is **17 source files** in `lib/`: **15** in top-level barrels (`cell_memory.dart`, `cell_memory_io.dart`); **2** in `lib/src/stores/` and `lib/src/store.dart` — the MemoryStore contract and backends.

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **170 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 15 |
| **Total Tests** | 155 |
| **Skipped** | 0 |
| **Last full run** | 170 passed, 0 failed, 1 skipped (exit 0) |
| **Test Groups** | 23 (`group(` declarations) |
| **Async-ish tests** | ~132 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | attach_test.dart | 385 | 13 | 12.7 KB | attach; groups: attach, remember |
| 2 | codec_test.dart | 123 | 8 | 3.8 KB | codec; groups: JsonMemoryCodec.identity, JsonMemoryCodec.mapped, serialisability |
| 3 | concurrency_test.dart | 169 | 2 | 4.8 KB | concurrency; groups: concurrency |
| 4 | deputy_test.dart | 88 | 4 | 3.2 KB | deputy; groups: deputy |
| 5 | envelope_test.dart | 207 | 16 | 6.6 KB | envelope; groups: MemoryEnvelope |
| 6 | file_store_test.dart | 321 | 19 | 13.2 KB | file store; groups: FileMemoryStore.directory, FileMemoryStore.file |
| 7 | in_memory_store_test.dart | 118 | 9 | 4.7 KB | in memory store; groups: InMemoryMemoryStore |
| 8 | memory_cell_chain_test.dart | 337 | 8 | 11.1 KB | memory cell chain; groups: MemoryCell chain |
| 9 | memory_cell_deputy_test.dart | 423 | 13 | 14.4 KB | memory cell deputy; groups: MemoryCell deputy |
| 10 | memory_cell_nucleus_test.dart | 205 | 7 | 6.5 KB | memory cell nucleus; groups: MemoryCellNucleus |
| 11 | memory_cell_test.dart | 1,109 | 32 | 36.8 KB | memory cell; groups: open / load, ingress / save, unload / remove, transaction (Phase 0 branch: receptor-based), code review regressions, second review regressions |
| 12 | memory_pulse_test.dart | 92 | 4 | 2.9 KB | memory pulse |
| 13 | replay_silence_test.dart | 82 | 2 | 2.4 KB | replay silence; groups: replay silence |
| 14 | store_contract_suite.dart | 221 | 16 | 8.0 KB | store contract suite; groups: $name: store contract |
| 15 | store_lifecycle_test.dart | 49 | 2 | 1.5 KB | store lifecycle; groups: StoreLifecycle |
| **Total** | | **3,929** | **155** | **132.7 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_memory.dart`, `cell_memory_io.dart`) | 15 | 6,445 | 274.0 KB |
| `lib/src/stores/` and `lib/src/store.dart` — the MemoryStore contract and backends | 2 | 600 | 21.3 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_memory.dart` | 158 | 7.3 KB |
| `lib/cell_memory_io.dart` | 117 | 5.7 KB |
| `lib/src/codec.dart` | 171 | 5.9 KB |
| `lib/src/envelope.dart` | 306 | 11.6 KB |
| `lib/src/id.dart` | 85 | 3.6 KB |
| `lib/src/memory_cell.dart` | 2,093 | 87.0 KB |
| `lib/src/memory_cell_chain.dart` | 425 | 18.7 KB |
| `lib/src/memory_cell_deputy.dart` | 346 | 15.5 KB |
| `lib/src/memory_cell_nucleus.dart` | 566 | 24.8 KB |
| `lib/src/memory_pulse.dart` | 740 | 29.2 KB |
| `lib/src/policy.dart` | 254 | 12.0 KB |
| `lib/src/remember.dart` | 263 | 12.2 KB |
| `lib/src/scheduler.dart` | 205 | 8.1 KB |
| `lib/src/store.dart` | 487 | 21.6 KB |
| `lib/src/store_lifecycle.dart` | 229 | 10.7 KB |
| `lib/src/stores/file_store.dart` | 429 | 14.2 KB |
| `lib/src/stores/in_memory_store.dart` | 171 | 7.1 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: attach_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |
| attach | |
| remember | |

**Tests**

- an upstream Cell.state update changes value and emits applied 
- a custom project maps the upstream pulse
- detach stops delivery
- attach throws on a closed cell; unload detaches
- echo: an upstream pulse equal to this cell emission is not 
- an attached upstream writing while replay-policy is set performs 
- saveOnUpdate writes a gate-accepted payload and skips a rejected 
- seed pushes the loaded value into the domain before attach; the 
- without seed the domain is unchanged and no write happens until 
- seed that throws, ownsStore: remember throws and releases the 
- an accepted domain pulse is saved without an explicit save
- skipSaveOnUpdate adopts the domain pulse and does not save
- a payload the projector rejects is not saved

### File 2: codec_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |
| JsonMemoryCodec.identity | |
| JsonMemoryCodec.mapped | |
| serialisability | |

**Tests**

- round-trips int, String, Map, List, bool, null
- a failed decode cast throws MemoryCorrupt
- round-trips through toJson / fromJson
- a closure is rejected with MemoryNotSerializable before the store
- a nested closure inside a map is rejected
- encode returns a deep copy, so payloads never alias the value 
- a double cell decodes an int payload (web writes 1.0 as 1)
- an int cell still rejects a fractional payload

### File 3: concurrency_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| concurrency | |

**Tests**

- a load that started first does not overwrite an applied value, 
- two memory cells on one store write in parallel without sharing 

### File 4: deputy_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |
| deputy | |

**Tests**

- the deputy is a MemoryCell sharing the principal runtime; the 
- a read-only deputy rejects apply; the principal still accepts
- principal and deputy see the same value through the bind view
- no-narrowing deputy returns the identical principal

### File 5: envelope_test.dart (16 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 16 |
| MemoryEnvelope | |

**Tests**

- round-trips through toJson / fromJson, including generation
- mintGeneration returns 32 lowercase hex characters, unique
- omits null optionals
- key order is stable: schema, id, kind, revision, generation, 
- a missing generation is MemoryCorrupt
- an uppercase generation is MemoryCorrupt
- a 31-character generation is MemoryCorrupt
- kind pulse is MemoryCorrupt
- sameContent is false when only the generation differs
- two maps that differ only by key order have the same canonical 
- unknown schema throws MemoryCorrupt
- unknown key throws MemoryCorrupt
- missing id throws MemoryCorrupt
- missing payload throws MemoryCorrupt
- updatedAt is UTC
- revision 0 is rejected

### File 6: file_store_test.dart (19 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 19 |
| FileMemoryStore.directory | |
| FileMemoryStore.file | |

**Tests**

- writes pretty JSON with the documented key order
- rejects ../x, a/b, backslash, and empty ids before any IO
- read with tmp + json deletes tmp and keeps json
- tmp only throws MemoryCorrupt and does not promote it
- round-trips a typed map with nested map, list, and JSON null
- a stale lone tmp does not brick the id: write discards it and 
- rejects Windows reserved device names before any IO
- a directory file whose JSON id disagrees with the filename fails 
- case-distinct names are refused: Cart then cart throws 
- a bad id file fails list closed and deletes nothing
- File.rename replaces an existing record on this platform
- a failed write leaves the original json unchanged
- reopen reads the same envelope
- CAS conflict leaves the winner unchanged
- list returns ids from *.json only
- stores one envelope, enforces its id, and unload does not delete 
- a second envelope id cannot overwrite the stored record
- list returns the stored id or an empty list
- corrupt JSON throws MemoryCorrupt and is left in place

### File 7: in_memory_store_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |
| InMemoryMemoryStore | |

**Tests**

- never aliases caller state: mutating a written payload or a read 
- read of a missing id returns null
- CAS installs revision 1 from expected 0
- a second writer still expecting 0 gets MemoryConflict
- equal payload at the same expected revision is a no-op
- an envelope numbered wrong throws MemoryCorrupt
- remove deletes; a second remove succeeds
- list returns the stored ids
- close is one-shot; the second call throws

### File 8: memory_cell_chain_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |
| MemoryCell chain | |

**Tests**

- load and a domain apply each deliver one resumed MemoryPulse, 
- a probe action that also calls synapses.call delivers twice — the 
- an echo of this cell emitted MemoryPulse does not re-adopt or 
- a governed pulse runs the apply action and schedules one write
- two overlapping saves serialize on the turn chain with one 
- save after close is the same StateError and the store flushed 
- attach after a seed writes nothing for the seed and once for the 
- a rejected tear-off never enters the instruction

### File 9: memory_cell_deputy_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |
| MemoryCell deputy | |

**Tests**

- deputy() with default arguments returns the same instance, on the 
- a context that is not a child of the current context throws the 
- a load-only deputy loads the principal value, rejects save without 
- a deputy of a deputy can only narrow further
- a context-only deputy save writes once and both registries observe 
- the same observer on both registries receives two calls
- the unmodifiable view seals the durability methods and never 
- the unmodifiable view reads the principal value after a save
- observers of the unmodifiable view do not hear principal saves
- Cell.transaction commit through a load-only deputy and through the 
- close() on the principal does not set isInvalidated
- a deputy whose EphemeralPolicy is already invalidated rejects the 
- two opens: a deputy of one does not share the other runtime

### File 10: memory_cell_nucleus_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |
| MemoryCellNucleus | |

**Tests**

- two opens get two runtimes; setting one value leaves the other 
- clone and evolve share the principal runtime, store, and queues
- a pulse through the existing receptor behaves as before the 
- close leaves a shared store open when ownsStore is false
- close closes an owned store exactly once
- Cell.id and memoryId stay different namespaces
- deputy() returns a memory-typed view sharing the principal runtime

### File 11: memory_cell_test.dart (32 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 32 |
| open / load | |
| ingress / save | |
| unload / remove | |
| transaction (Phase 0 branch: receptor-based) | |
| code review regressions | |
| second review regressions | |

**Tests**

- a miss keeps initial and creates nothing
- a hit restores value and revision and emits one loaded pulse
- a corrupt load does not emit and leaves the previous value
- an accepted ingress emits applied and one write (immediate)
- a second save of the same value does not bump revision
- explicit mode writes only on save
- debounced: two pulses inside the window produce one write at the 
- unload cancels the debounce and flushes once
- revision does not advance when apply accepts; only when write 
- unload flushes, keeps the record, and stops the cell
- remove deletes the record and emits removed
- close is idempotent and closes the store only when it owns it
- commit writes the envelope; rollback writes nothing
- H1: queued writes re-check dirty; two same-value pulses in 
- H3: remove drains in-flight writes; no resurrection and the next 
- H4: unload still closes and detaches when the final flush fails, 
- unload whose write throws, ownsStore: the store stays open and 
- two close() calls with no await between them, ownsStore: both 
- H5: an in-place mutation of a retained List is still written
- M2: a non-serialisable ingress is rejected before commit and 
- M3: removed/unloaded pulses from a chained memory cell are not 
- a relayed withStep echo does not write a second revision
- a pulse that arrives after close() has latched ingress is not a 
- a pulse accepted before close() is flushed once
- save returns the envelope of the value it captured and leaves 
- remove fences a write queued during its drain: no resurrection
- close with ownsStore closes the store after the flush
- open(initial:) on an empty store does not persist until a pulse 
- a real conflict stays failed without a hot loop; the caller 
- a conflict whose stored payload is our own write adopts the 
- recovery while a newer value is already in memory adopts the 
- a codec rejection does not change value, revision, or dirty

### File 12: memory_pulse_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- a loaded pulse has payload, revision, memory id and implements Pulse
- evolve returns a pulse whose parent is the original
- withStep keeps the memory fields
- unmodifiable preserves memory fields

### File 13: replay_silence_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| replay silence | |

**Tests**

- with MemoryWritePolicy.replay, domain pulses perform zero writes 
- save and unload also refuse to write under replay

### File 14: store_contract_suite.dart (16 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 16 |
| $name: store contract | |

**Tests**

- read of a missing id returns null
- expected 0 installs revision 1
- expected N installs N+1; a stale writer gets MemoryConflict and 
- an equal payload at the same expected revision is a no-op
- the lost-response retry (own payload at expected + 1) is a 
- a different payload at expected + 1 is a conflict, not a retry
- an envelope numbered wrong throws MemoryCorrupt and writes 
- remove deletes and a second remove succeeds
- list returns the stored ids
- close is one-shot; later calls throw StateError
- create with G, then revision 2 with G
- revision 2 with a different generation at the right expected 
- remove, create a new life, advance it until its revision equals 
- retry of the same revision, generation, and payload leaves one 
- retry with the same payload and a new generation at expected + 1 
- hostile ids are rejected before any write

### File 15: store_lifecycle_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| StoreLifecycle | |

**Tests**

- a run waiting on a Completer is in inflight before the first 
- a synchronous op() failure is a failed future and does not wedge 

---

## Runtime Verification Status

Working directory: `packages/cell_memory` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/attach_test.dart \
  test/codec_test.dart \
  test/concurrency_test.dart \
  test/deputy_test.dart \
  test/envelope_test.dart \
  test/file_store_test.dart \
  test/in_memory_store_test.dart \
  test/memory_cell_chain_test.dart \
  test/memory_cell_deputy_test.dart \
  test/memory_cell_nucleus_test.dart \
  test/memory_cell_test.dart \
  test/memory_pulse_test.dart \
  test/replay_silence_test.dart \
  test/store_contract_suite.dart \
  test/store_lifecycle_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 170 | 0 | 1 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
:00 +162 ~1: test/file_store_test.dart: FileMemoryStore.directory File.rename replaces an existing record on this platform                                                                           
00:00 +162 ~1: test/file_store_test.dart: FileMemoryStore.directory a failed write leaves the original json unchanged                                                                                  
00:00 +163 ~1: test/file_store_test.dart: FileMemoryStore.directory a failed write leaves the original json unchanged                                                                                  
00:00 +163 ~1: test/file_store_test.dart: FileMemoryStore.directory reopen reads the same envelope                                                                                                     
00:00 +164 ~1: test/file_store_test.dart: FileMemoryStore.directory reopen reads the same envelope                                                                                                     
00:00 +164 ~1: test/file_store_test.dart: FileMemoryStore.directory CAS conflict leaves the winner unchanged                                                                                           
00:00 +165 ~1: test/file_store_test.dart: FileMemoryStore.directory CAS conflict leaves the winner unchanged                                                                                           
00:00 +165 ~1: test/file_store_test.dart: FileMemoryStore.directory list returns ids from *.json only                                                                                                  
00:01 +165 ~1: test/file_store_test.dart: FileMemoryStore.directory list returns ids from *.json only                                                                                                  
00:01 +166 ~1: test/file_store_test.dart: FileMemoryStore.directory list returns ids from *.json only                                                                                                  
00:01 +166 ~1: test/file_store_test.dart: FileMemoryStore.file stores one envelope, enforces its id, and unload does not delete it                                                                     
00:01 +167 ~1: test/file_store_test.dart: FileMemoryStore.file stores one envelope, enforces its id, and unload does not delete it                                                                     
00:01 +167 ~1: test/file_store_test.dart: FileMemoryStore.file a second envelope id cannot overwrite the stored record                                                                                 
00:01 +168 ~1: test/file_store_test.dart: FileMemoryStore.file a second envelope id cannot overwrite the stored record                                                                                 
00:01 +168 ~1: test/file_store_test.dart: FileMemoryStore.file list returns the stored id or an empty list                                                                                             
00:01 +169 ~1: test/file_store_test.dart: FileMemoryStore.file list returns the stored id or an empty list                                                                                             
00:01 +169 ~1: test/file_store_test.dart: FileMemoryStore.file corrupt JSON throws MemoryCorrupt and is left in place                                                                                  
00:01 +170 ~1: test/file_store_test.dart: FileMemoryStore.file corrupt JSON throws MemoryCorrupt and is left in place                                                                                  
00:01 +170 ~1: 1 skipped test.                                                                                                                                                                         

00:01 +170 ~1: All other tests passed!
```

</details>

---

## Recommendations

1. Keep this report generated — do not hand-count `test(`.
2. CI should run `dart test` from the package root (the explicit file list above excludes shared helpers without a `main()`).
3. The egress pairing tests (`egress_cell_test.dart`) are the receipt-provenance contract: every state change must pair with its own ledger entry's receipt — never a borrowed one.
4. The REST conformance tests run over real sockets; keep the security posture assertions (auth, method, content-type, origin, body cap) in sync with `lib/src/adapters/rest/rest_adapter.dart`.
5. The in-process acceptance test (`replay_integration_test.dart`) is the membrane/replay contract: membrane-driven applies must replay into a fresh graph with zero divergences.
6. The two review-regression suites (`code_review_test.dart`, `code_review_grok_test.dart`) encode the findings of the external reviews — extend them when a new review lands.
7. The example's widget tests are Flutter tests in `example/test/` and are tracked separately from this report (`cd example && flutter test`).

---

## Appendix: File Locations

```
test/
├── attach_test.dart  (13 tests, 12.7 KB, 385 lines)
├── codec_test.dart  (8 tests, 3.8 KB, 123 lines)
├── concurrency_test.dart  (2 tests, 4.8 KB, 169 lines)
├── deputy_test.dart  (4 tests, 3.2 KB, 88 lines)
├── envelope_test.dart  (16 tests, 6.6 KB, 207 lines)
├── file_store_test.dart  (19 tests, 13.2 KB, 321 lines)
├── in_memory_store_test.dart  (9 tests, 4.7 KB, 118 lines)
├── memory_cell_chain_test.dart  (8 tests, 11.1 KB, 337 lines)
├── memory_cell_deputy_test.dart  (13 tests, 14.4 KB, 423 lines)
├── memory_cell_nucleus_test.dart  (7 tests, 6.5 KB, 205 lines)
├── memory_cell_test.dart  (32 tests, 36.8 KB, 1,109 lines)
├── memory_pulse_test.dart  (4 tests, 2.9 KB, 92 lines)
├── replay_silence_test.dart  (2 tests, 2.4 KB, 82 lines)
├── store_contract_suite.dart  (16 tests, 8.0 KB, 221 lines)
├── store_lifecycle_test.dart  (2 tests, 1.5 KB, 49 lines)
```

**Total lines of test code:** 3,929

*Generated 2026-11-28 by generate_test_verification.py*
