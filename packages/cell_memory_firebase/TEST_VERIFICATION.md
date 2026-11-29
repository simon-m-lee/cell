# cell_memory_firebase package - Test Verification Report

**Generated:** 2026-11-28
**Package:** cell_memory_firebase (v1.0.0)
**Test Files Analyzed:** 2
**Total Tests:** 40 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [firebase_store_test.dart](#file-1-firebase_store_test.dart-27-tests)
  - [mapping_test.dart](#file-2-mapping_test.dart-13-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_memory_firebase test suite contains **40 unit tests** across **2 files** in `test/`. Counts are `test(` declarations.

The library under test is **2 source files** in `lib/`: **2** in top-level barrel (`cell_memory_firebase.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **40 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 2 |
| **Total Tests** | 40 |
| **Skipped** | 0 |
| **Last full run** | 40 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 2 (`group(` declarations) |
| **Async-ish tests** | ~25 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | firebase_store_test.dart | 444 | 27 | 15.2 KB | firebase store |
| 2 | mapping_test.dart | 170 | 13 | 6.3 KB | mapping; groups: encodeDocument, decodeDocument |
| **Total** | | **614** | **40** | **21.5 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrel (`cell_memory_firebase.dart`) | 2 | 488 | 19.0 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_memory_firebase.dart` | 20 | 0.7 KB |
| `lib/src/firebase_store.dart` | 468 | 18.3 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: firebase_store_test.dart (27 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 27 |

**Tests**

- read of a missing document returns null and creates nothing
- create: expectedRevision 0 writes revision 1 with a JSON-string 
- round-trip: read returns the envelope with the payload decoded
- CAS: expecting 4 installs 5; a second writer still expecting 4 
- idempotent retry: this writer payload at expectedRevision + 1 
- lost race: a different payload at expectedRevision + 1 throws 
- an envelope numbered wrong throws MemoryCorrupt and never sets
- permission denied surfaces as MemoryIoException and is not 
- remove deletes the document; a second remove succeeds
- list returns ids under this uid only
- closed: read after close throws StateError; double close throws
- uid validation rejects empty ids and slashes
- memory id validation rejects hostile ids before any request
- the same envelope fixture round-trips through the file store and 
- a newer-schema document at the expected revision is corrupt, not 
- an unencodable payload fails before any transaction
- an oversized document fails with a clear error before any 
- list fails closed on an id the grammar rejects and deletes nothing
- a document that exists with null data is corrupt and is never set
- a schema-2 document with wrapHandlerErrors still surfaces as 
- close drains an in-flight write started before it
- the equal-revision retry shape is a no-op, matching the other 
- the equal-revision shape with a different payload is a conflict
- reads and lists use the configured source (server by default)
- permission-denied on read and list surfaces as MemoryIoException
- an update with a different generation at the right revision is 
- the stale generation after remove-and-recreate is a conflict, not 

### File 2: mapping_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |
| encodeDocument | |
| decodeDocument | |

**Tests**

- payload is always a JSON string, including null, list, map
- a string payload whose characters are [1, 2] stays a string
- omits null codec and sourceCellId; server-timestamps updatedAt
- the document contains the generation
- payload is stored canonically: {
- round-trips every JSON shape
- the string 
- a missing payload throws MemoryCorrupt
- a missing generation throws MemoryCorrupt
- a non-string payload throws MemoryCorrupt
- a schema other than 1 throws MemoryCorrupt
- an id that does not match the path throws MemoryCorrupt
- unknown keys throw MemoryCorrupt, matching the file envelope

---

## Runtime Verification Status

Working directory: `packages/cell_memory_firebase` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/firebase_store_test.dart \
  test/mapping_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 40 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
0:01 +27: ./test/mapping_test.dart: decodeDocument a missing generation throws MemoryCorrupt                                               
00:01 +28: ./test/firebase_store_test.dart: a schema-2 document with wrapHandlerErrors still surfaces as MemoryCorrupt and never sets       
00:01 +29: ./test/mapping_test.dart: decodeDocument a non-string payload throws MemoryCorrupt                                               
00:01 +30: ./test/firebase_store_test.dart: close drains an in-flight write started before it                                               
00:01 +31: ./test/firebase_store_test.dart: close drains an in-flight write started before it                                               
00:01 +32: ./test/firebase_store_test.dart: close drains an in-flight write started before it                                               
00:01 +33: ./test/mapping_test.dart: decodeDocument unknown keys throw MemoryCorrupt, matching the file envelope                            
00:01 +34: ./test/firebase_store_test.dart: the equal-revision retry shape is a no-op, matching the other stores                            
00:01 +35: ./test/firebase_store_test.dart: the equal-revision retry shape is a no-op, matching the other stores                            
00:01 +35: ./test/firebase_store_test.dart: the equal-revision shape with a different payload is a conflict                                 
00:01 +36: ./test/firebase_store_test.dart: the equal-revision shape with a different payload is a conflict                                 
00:01 +36: ./test/firebase_store_test.dart: reads and lists use the configured source (server by default)                                   
00:01 +37: ./test/firebase_store_test.dart: reads and lists use the configured source (server by default)                                   
00:01 +37: ./test/firebase_store_test.dart: permission-denied on read and list surfaces as MemoryIoException                                
00:01 +38: ./test/firebase_store_test.dart: permission-denied on read and list surfaces as MemoryIoException                                
00:01 +38: ./test/firebase_store_test.dart: ... generation at the right revision is MemoryConflict; the winner and its generation survive   
00:01 +39: ./test/firebase_store_test.dart: ... generation at the right revision is MemoryConflict; the winner and its generation survive   
00:01 +39: ./test/firebase_store_test.dart: the stale generation after remove-and-recreate is a conflict, not an ABA win                    
00:01 +40: ./test/firebase_store_test.dart: the stale generation after remove-and-recreate is a conflict, not an ABA win                    
00:02 +40: All tests passed!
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
├── firebase_store_test.dart  (27 tests, 15.2 KB, 444 lines)
├── mapping_test.dart  (13 tests, 6.3 KB, 170 lines)
```

**Total lines of test code:** 614

*Generated 2026-11-28 by generate_test_verification.py*
