# cell_memory package - Test Verification Report

**Generated:** 2026-12-02
**Package:** cell_memory (v1.0.2)
**Test Files Analyzed:** 17
**Total Tests:** 146 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [clock_test.dart](#file-1-clock_test.dart-3-tests)
  - [codec_test.dart](#file-2-codec_test.dart-15-tests)
  - [envelope_test.dart](#file-3-envelope_test.dart-12-tests)
  - [file_store_test.dart](#file-4-file_store_test.dart-14-tests)
  - [framework_contract_test.dart](#file-5-framework_contract_test.dart-7-tests)
  - [from_nucleus_test.dart](#file-6-from_nucleus_test.dart-5-tests)
  - [fuzz_test.dart](#file-7-fuzz_test.dart-1-tests)
  - [guide_snippet_test.dart](#file-8-guide_snippet_test.dart-1-tests)
  - [in_memory_store_test.dart](#file-9-in_memory_store_test.dart-2-tests)
  - [instruction_catalog_test.dart](#file-10-instruction_catalog_test.dart-9-tests)
  - [memory_pulse_test.dart](#file-11-memory_pulse_test.dart-5-tests)
  - [memory_snapshot_test.dart](#file-12-memory_snapshot_test.dart-6-tests)
  - [policy_test.dart](#file-13-policy_test.dart-6-tests)
  - [runtime_test.dart](#file-14-runtime_test.dart-28-tests)
  - [scheduler_test.dart](#file-15-scheduler_test.dart-9-tests)
  - [store_contract_suite.dart](#file-16-store_contract_suite.dart-21-tests)
  - [store_lifecycle_test.dart](#file-17-store_lifecycle_test.dart-2-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_memory test suite contains **146 unit tests** across **17 files** in `test/`. Counts are `test(` declarations.

The library under test is **33 source files** in `lib/`: **31** in top-level barrels (`cell_memory.dart`, `cell_memory_io.dart`); **2** in `lib/src/stores/` and `lib/src/store.dart` — the MemoryStore contract and backends.

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **173 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 17 |
| **Total Tests** | 146 |
| **Skipped** | 0 |
| **Last full run** | 173 passed, 0 failed, 1 skipped (exit 0) |
| **Test Groups** | 31 (`group(` declarations) |
| **Async-ish tests** | ~92 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | clock_test.dart | 35 | 3 | 1.2 KB | clock; groups: ManualMemoryClock, SystemMemoryClock |
| 2 | codec_test.dart | 171 | 15 | 5.7 KB | codec; groups: JsonMemoryCodec.value, JsonMemoryCodec.list and .map, JsonMemoryCodec.of, serialisability |
| 3 | envelope_test.dart | 245 | 12 | 7.3 KB | envelope; groups: MemoryEnvelope |
| 4 | file_store_test.dart | 265 | 14 | 9.3 KB | file store; groups: FileMemoryStore.directory |
| 5 | framework_contract_test.dart | 205 | 7 | 7.9 KB | framework contract; groups: framework contract |
| 6 | from_nucleus_test.dart | 172 | 5 | 5.7 KB | from nucleus; groups: MemoryCell.fromNucleus |
| 7 | fuzz_test.dart | 318 | 1 | 9.5 KB | fuzz; groups: runtime fuzz |
| 8 | guide_snippet_test.dart | 631 | 1 | 20.9 KB | guide snippet |
| 9 | in_memory_store_test.dart | 67 | 2 | 2.0 KB | in memory store; groups: InMemoryMemoryStore |
| 10 | instruction_catalog_test.dart | 463 | 9 | 15.1 KB | instruction catalog; groups: instruction catalog |
| 11 | memory_pulse_test.dart | 121 | 5 | 3.8 KB | memory pulse |
| 12 | memory_snapshot_test.dart | 78 | 6 | 2.6 KB | memory snapshot; groups: MemorySnapshot, MemoryConflictPolicy, MemoryResolution, LoadResult |
| 13 | policy_test.dart | 57 | 6 | 1.9 KB | policy; groups: MemoryWritePolicy, MemoryRetry |
| 14 | runtime_test.dart | 1,118 | 28 | 33.7 KB | runtime; groups: open / restore, flush and dirtiness, mailbox, attach / detach, lifecycle, conflicts… |
| 15 | scheduler_test.dart | 145 | 9 | 4.7 KB | scheduler; groups: ManualScheduler, TimerScheduler |
| 16 | store_contract_suite.dart | 341 | 21 | 12.4 KB | store contract suite; groups: $name: store contract |
| 17 | store_lifecycle_test.dart | 53 | 2 | 1.7 KB | store lifecycle; groups: StoreLifecycle |
| **Total** | | **4,485** | **146** | **145.3 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_memory.dart`, `cell_memory_io.dart`) | 31 | 7,066 | 257.6 KB |
| `lib/src/stores/` and `lib/src/store.dart` — the MemoryStore contract and backends | 2 | 571 | 18.4 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_memory.dart` | 209 | 8.5 KB |
| `lib/cell_memory_io.dart` | 120 | 5.8 KB |
| `lib/src/clock.dart` | 81 | 3.0 KB |
| `lib/src/codec.dart` | 455 | 14.1 KB |
| `lib/src/envelope.dart` | 353 | 12.5 KB |
| `lib/src/id.dart` | 85 | 3.5 KB |
| `lib/src/instruction/apply_instruction.dart` | 117 | 4.2 KB |
| `lib/src/instruction/attach_instruction.dart` | 80 | 2.7 KB |
| `lib/src/instruction/close_instruction.dart` | 79 | 2.5 KB |
| `lib/src/instruction/detach_instruction.dart` | 66 | 2.1 KB |
| `lib/src/instruction/load_instruction.dart` | 113 | 3.9 KB |
| `lib/src/instruction/memory_instruction_base.dart` | 75 | 3.0 KB |
| `lib/src/instruction/remove_instruction.dart` | 90 | 3.0 KB |
| `lib/src/instruction/resolve_instruction.dart` | 105 | 3.6 KB |
| `lib/src/instruction/save_instruction.dart` | 255 | 9.1 KB |
| `lib/src/instruction/unload_instruction.dart` | 83 | 2.7 KB |
| `lib/src/keyed_serializer.dart` | 65 | 2.3 KB |
| `lib/src/memory_action.dart` | 62 | 2.2 KB |
| `lib/src/memory_cell.dart` | 1,110 | 42.4 KB |
| `lib/src/memory_cell_chain.dart` | 162 | 6.3 KB |
| `lib/src/memory_cell_config.dart` | 241 | 8.6 KB |
| `lib/src/memory_cell_deputy.dart` | 168 | 6.1 KB |
| `lib/src/memory_cell_nucleus.dart` | 294 | 10.2 KB |
| `lib/src/memory_flush.dart` | 229 | 7.9 KB |
| `lib/src/memory_pulse.dart` | 821 | 31.6 KB |
| `lib/src/memory_snapshot.dart` | 224 | 6.5 KB |
| `lib/src/policy.dart` | 251 | 10.4 KB |
| `lib/src/remember.dart` | 167 | 6.3 KB |
| `lib/src/scheduler.dart` | 308 | 9.7 KB |
| `lib/src/store.dart` | 362 | 12.5 KB |
| `lib/src/store_lifecycle.dart` | 236 | 10.6 KB |
| `lib/src/stores/file_store.dart` | 393 | 12.6 KB |
| `lib/src/stores/in_memory_store.dart` | 178 | 5.7 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: clock_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |
| ManualMemoryClock | |
| SystemMemoryClock | |

**Tests**

- starts at the Unix epoch and only moves when told
- set moves the instant to an arbitrary point
- tracks the wall clock

### File 2: codec_test.dart (15 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 15 |
| JsonMemoryCodec.value | |
| JsonMemoryCodec.list and .map | |
| JsonMemoryCodec.of | |
| serialisability | |

**Tests**

- round-trips int, String, bool and null
- a failed decode cast throws MemoryCorrupt
- List<int> loads from a stored JSON array
- Map<String, int> loads from a stored JSON object
- a map payload decoded as a list throws MemoryCorrupt
- round-trips through toJson / fromJson
- a newer codecVersion is rejected as corrupt
- an older codecVersion runs the migration step
- decode error taxonomy: FormatException and TypeError become 
- a closure is rejected with MemoryNotSerializable
- a nested closure inside a map is rejected
- encode returns a deep copy, so payloads never alias the value 
- a double codec decodes an int payload (web writes 1.0 as 1)
- an int codec still rejects a fractional payload
- verifyOnWrite catches a round-trip violation in tests

### File 3: envelope_test.dart (12 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 12 |
| MemoryEnvelope | |

**Tests**

- round-trips through toJson / fromJson
- mintGeneration returns 32 lowercase hex characters, unique
- omits null optionals
- key order is stable: schema, id, revision, generation, updatedAt, 
- constructor mistakes are ArgumentError, not MemoryCorrupt
- updatedAt has no default and is normalized to UTC
- stored-data problems are MemoryCorrupt
- unknown meta keys are ignored on read
- sameContent is false when only the generation differs
- sameContent ignores revision and updatedAt but not the codec 
- two maps that differ only by key order have the same canonical 
- non-string payload map keys are rejected, never stringified

### File 4: file_store_test.dart (14 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 14 |
| FileMemoryStore.directory | |

**Tests**

- writes pretty JSON with the documented key order
- no temp file remains after a commit
- a lone temp file reads as absent and is swept by list
- invalid JSON throws MemoryCorrupt and is left in place
- invalid UTF-8 throws MemoryCorrupt
- a schema-1 envelope is rejected as corrupt
- rejects hostile and Windows-reserved ids before any IO
- round-trips a typed map with nested map, list, and JSON null
- a directory file whose JSON id disagrees with the filename fails 
- case-distinct names are refused on case-sensitive filesystems
- a bad id file fails list closed and deletes nothing
- reopen reads the same envelope
- CAS conflict leaves the winner unchanged
- list returns ids from *.json only and sweeps stale tmp files

### File 5: framework_contract_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |
| framework contract | |

**Tests**

- observe runs synchronously and the pulse source is the domain 
- state handles expose a synchronous ValueCell read and a bool 
- an ingress cell is not a ValueCell; the synchronous read type 
- a synchronous effect may re-enter through domain.update: the 
- rule denial through apply is an ApplyRejected outcome and a 
- a hop-retired governed pulse delivers no observation and no 
- an evolved pulse shares its root, and a collective bundles its 

### File 6: from_nucleus_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |
| MemoryCell.fromNucleus | |

**Tests**

- a view over a manually built nucleus is a full durability link
- the static type erases the durability surface
- two views over one nucleus share the same runtime link
- a partial catalog is fail-closed for missing actions
- a custom catalog view replaces one capability

### File 7: fuzz_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |
| runtime fuzz | |

**Tests**

- seed $seed satisfies the invariants

### File 8: guide_snippet_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- every guide snippet compiles and behaves as claimed

### File 9: in_memory_store_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| InMemoryMemoryStore | |

**Tests**

- never aliases caller state: mutating a written payload or a read 
- per-id chains do not serialize different ids

### File 10: instruction_catalog_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |
| instruction catalog | |

**Tests**

- a custom save instruction interposes and the default body runs
- a partial override leaves the other actions on their defaults
- a deputy gate still rejects before a custom instruction runs
- the default catalog classes are exported and constructible
- a writeTurn override sees saves and the unload flush barrier
- a writeTurn override can fully replace persistence
- a deep replacement writes a transformed payload through the 
- unload
- a custom apply turn governs attached ingress

### File 11: memory_pulse_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- a loaded pulse has payload, revision, memory id and implements Pulse
- evolve returns a pulse whose parent is the original
- withStep keeps the memory fields
- unmodifiable preserves memory fields
- applied is a fresh root whose source is the memory cell (the 

### File 12: memory_snapshot_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |
| MemorySnapshot | |
| MemoryConflictPolicy | |
| MemoryResolution | |
| LoadResult | |

**Tests**

- defaults describe an unloaded record
- withStatus copies every field and replaces the status
- equality is structural
- the factories produce the four shapes
- the factories produce the three shapes
- carries the restored value and the applied flag

### File 13: policy_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |
| MemoryWritePolicy | |
| MemoryRetry | |

**Tests**

- defaults to immediate with maxWait and transient retries
- debounced mode carries its own timing budget
- replay is a disabled policy
- transient retries three times with a 200 ms interval
- none disables retries
- custom attempts and interval are preserved

### File 14: runtime_test.dart (28 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 28 |
| open / restore | |
| flush and dirtiness | |
| mailbox | |
| attach / detach | |
| lifecycle | |
| conflicts | |
| seams | |
| remember / rememberState | |

**Tests**

- a miss keeps the domain value and creates nothing
- a hit hydrates the domain through hydrate
- load() reports restored and applied
- a corrupt row fails the open and an owned store is closed
- a codec mismatch is MemoryCorrupt
- immediate mode coalesces: two same-value pulses write one 
- an equal codec payload is clean: save() writes nothing
- explicit mode writes only on save()
- debounced mode writes after the quiet period, and maxWait 
- a retryable write failure retries and then commits
- a non-serialisable ingress is rejected before commit and 
- commands run in arrival order
- close latches admission and drains the queue
- remove drains an in-flight write; nothing resurrects
- attach follows accepted domain pulses
- a null projection suppresses the pulse
- attaching twice throws StateError
- unload flushes, emits unloaded, and keeps the record
- close is idempotent and closes the store only when it owns it
- remove clears the baseline; a create after starts at revision 1
- fail policy suspends autosave and reports the conflict
- adopt policy hydrates the stored row and resolves
- overwrite policy rebases and retries
- resolve(keepLocal:) rebases and writes; resolve(takeRemote:) 
- a load-only deputy can load but not save
- the unmodifiable view completes durability methods with 
- allow() denies unrecognized objects (fail closed)
- rememberState restores the stored value and follows updates

### File 15: scheduler_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |
| ManualScheduler | |
| TimerScheduler | |

**Tests**

- fires a due timer in order and never early
- elapse() advances to the earliest pending timer
- elapse(dt) is advance(dt) and does not fire early
- several timers due at the same instant fire in schedule order
- a callback scheduling a new timer participates in the advance
- handles cancel exactly their own timer
- cancel drops every pending timer; dispose idempotent
- advance rejects negative durations
- fires a timer on real time and supports handle cancel

### File 16: store_contract_suite.dart (21 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 21 |
| $name: store contract | |

**Tests**

- read of a missing id returns null
- a create commits revision 1
- expected N installs N+1; a stale writer gets MemoryConflict and 
- a retry at the same expected revision commits the next revision
- the lost-response retry of a create is a successful no-op
- a different payload against a stale expected version is a 
- remove deletes and a second remove succeeds
- remove(ifVersion) refuses a stale version and leaves the row
- list returns the stored ids
- close is idempotent; later calls throw StateError
- create with G, then revision 2 with G
- revision 2 with a different generation at the right expected 
- remove, create a new life, advance it; the stale writer sends the 
- a retry of the same content at the same revision commits the 
- retry with the same payload and a new generation conflicts
- hostile ids are rejected before any IO
- reads return defensive copies (payload aliasing is impossible)
- expired rows read as absent and a create succeeds over them
- expired rows are excluded from list and purgeExpired removes 
- a stale writer after expiry conflicts instead of reviving the 
- a new codec version round-trips through the envelope

### File 17: store_lifecycle_test.dart (2 tests)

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
  test/clock_test.dart \
  test/codec_test.dart \
  test/envelope_test.dart \
  test/file_store_test.dart \
  test/framework_contract_test.dart \
  test/from_nucleus_test.dart \
  test/fuzz_test.dart \
  test/guide_snippet_test.dart \
  test/in_memory_store_test.dart \
  test/instruction_catalog_test.dart \
  test/memory_pulse_test.dart \
  test/memory_snapshot_test.dart \
  test/policy_test.dart \
  test/runtime_test.dart \
  test/scheduler_test.dart \
  test/store_contract_suite.dart \
  test/store_lifecycle_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 173 | 0 | 1 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
:03 +168 ~1: test/fuzz_test.dart: runtime fuzz seed 991 satisfies the invariants                                                                                                                     
00:03 +168 ~1: test/fuzz_test.dart: runtime fuzz seed 424242 satisfies the invariants                                                                                                                  
00:04 +168 ~1: test/fuzz_test.dart: runtime fuzz seed 424242 satisfies the invariants                                                                                                                  
00:05 +168 ~1: test/fuzz_test.dart: runtime fuzz seed 424242 satisfies the invariants                                                                                                                  
00:05 +169 ~1: test/fuzz_test.dart: runtime fuzz seed 424242 satisfies the invariants                                                                                                                  
00:05 +169 ~1: test/fuzz_test.dart: runtime fuzz seed 20261130 satisfies the invariants                                                                                                                
00:06 +169 ~1: test/fuzz_test.dart: runtime fuzz seed 20261130 satisfies the invariants                                                                                                                
00:06 +170 ~1: test/fuzz_test.dart: runtime fuzz seed 20261130 satisfies the invariants                                                                                                                
00:06 +170 ~1: test/fuzz_test.dart: runtime fuzz seed 24301 satisfies the invariants                                                                                                                   
00:07 +170 ~1: test/fuzz_test.dart: runtime fuzz seed 24301 satisfies the invariants                                                                                                                   
00:07 +171 ~1: test/fuzz_test.dart: runtime fuzz seed 24301 satisfies the invariants                                                                                                                   
00:07 +171 ~1: test/fuzz_test.dart: runtime fuzz seed 1234567 satisfies the invariants                                                                                                                 
00:08 +171 ~1: test/fuzz_test.dart: runtime fuzz seed 1234567 satisfies the invariants                                                                                                                 
00:08 +172 ~1: test/fuzz_test.dart: runtime fuzz seed 1234567 satisfies the invariants                                                                                                                 
00:08 +172 ~1: test/fuzz_test.dart: runtime fuzz seed 89 satisfies the invariants                                                                                                                      
00:09 +172 ~1: test/fuzz_test.dart: runtime fuzz seed 89 satisfies the invariants                                                                                                                      
00:10 +172 ~1: test/fuzz_test.dart: runtime fuzz seed 89 satisfies the invariants                                                                                                                      
00:10 +173 ~1: test/fuzz_test.dart: runtime fuzz seed 89 satisfies the invariants                                                                                                                      
00:10 +173 ~1: 1 skipped test.                                                                                                                                                                         

00:10 +173 ~1: All other tests passed!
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
├── clock_test.dart  (3 tests, 1.2 KB, 35 lines)
├── codec_test.dart  (15 tests, 5.7 KB, 171 lines)
├── envelope_test.dart  (12 tests, 7.3 KB, 245 lines)
├── file_store_test.dart  (14 tests, 9.3 KB, 265 lines)
├── framework_contract_test.dart  (7 tests, 7.9 KB, 205 lines)
├── from_nucleus_test.dart  (5 tests, 5.7 KB, 172 lines)
├── fuzz_test.dart  (1 tests, 9.5 KB, 318 lines)
├── guide_snippet_test.dart  (1 tests, 20.9 KB, 631 lines)
├── in_memory_store_test.dart  (2 tests, 2.0 KB, 67 lines)
├── instruction_catalog_test.dart  (9 tests, 15.1 KB, 463 lines)
├── memory_pulse_test.dart  (5 tests, 3.8 KB, 121 lines)
├── memory_snapshot_test.dart  (6 tests, 2.6 KB, 78 lines)
├── policy_test.dart  (6 tests, 1.9 KB, 57 lines)
├── runtime_test.dart  (28 tests, 33.7 KB, 1,118 lines)
├── scheduler_test.dart  (9 tests, 4.7 KB, 145 lines)
├── store_contract_suite.dart  (21 tests, 12.4 KB, 341 lines)
├── store_lifecycle_test.dart  (2 tests, 1.7 KB, 53 lines)
```

**Total lines of test code:** 4,485

*Generated 2026-12-02 by generate_test_verification.py*
