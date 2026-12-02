# cell_memory_firebase package - Test Verification Report

**Generated:** 2026-12-02
**Package:** cell_memory_firebase (v1.0.2)
**Test Files Analyzed:** 6
**Total Tests:** 43 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [cell_guide_memory_snippets_test.dart](#file-1-cell_guide_memory_snippets_test.dart-1-tests)
  - [cell_tissue_memory_guide_test.dart](#file-2-cell_tissue_memory_guide_test.dart-1-tests)
  - [firebase_store_test.dart](#file-3-firebase_store_test.dart-21-tests)
  - [guide_firebase_snippets_test.dart](#file-4-guide_firebase_snippets_test.dart-1-tests)
  - [mapping_test.dart](#file-5-mapping_test.dart-14-tests)
  - [tissue_firebase_test.dart](#file-6-tissue_firebase_test.dart-5-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_memory_firebase test suite contains **43 unit tests** across **6 files** in `test/`. Counts are `test(` declarations.

The library under test is **2 source files** in `lib/`: **2** in top-level barrel (`cell_memory_firebase.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **43 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 6 |
| **Total Tests** | 43 |
| **Skipped** | 0 |
| **Last full run** | 43 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 8 (`group(` declarations) |
| **Async-ish tests** | ~28 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | cell_guide_memory_snippets_test.dart | 44 | 1 | 1.5 KB | cell guide memory snippets |
| 2 | cell_tissue_memory_guide_test.dart | 44 | 1 | 1.4 KB | cell tissue memory guide |
| 3 | firebase_store_test.dart | 310 | 21 | 9.7 KB | firebase store; groups: read, write, remove, list / purgeExpired, contract surface |
| 4 | guide_firebase_snippets_test.dart | 139 | 1 | 4.8 KB | guide firebase snippets |
| 5 | mapping_test.dart | 231 | 14 | 7.3 KB | mapping; groups: encodeDocument / decodeDocument, document wire shape |
| 6 | tissue_firebase_test.dart | 290 | 5 | 9.6 KB | tissue firebase; groups: cell_tissue_memory × cell_memory_firebase |
| **Total** | | **1,058** | **43** | **34.3 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrel (`cell_memory_firebase.dart`) | 2 | 660 | 24.0 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_memory_firebase.dart` | 20 | 0.7 KB |
| `lib/src/firebase_store.dart` | 640 | 23.3 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: cell_guide_memory_snippets_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- cell guide §7: a cell syncs through Firestore

### File 2: cell_tissue_memory_guide_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- cell_tissue_memory guide §7: a tissue syncs through Firestore

### File 3: firebase_store_test.dart (21 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 21 |
| read | |
| write | |
| remove | |
| list / purgeExpired | |
| contract surface | |

**Tests**

- a missing document returns null and creates nothing
- a hit returns the envelope with the JSON-decoded payload
- an expired row reads as absent
- a document with null data is MemoryCorrupt, not absent
- permission-denied surfaces as a non-retryable MemoryIoException
- a create commits revision 1 and returns the committed envelope
- a create carries a caller-supplied generation
- an update on the expected version commits the next revision
- a stale expected version conflicts and the winner remains
- a lost response retried with equal content is alreadyApplied
- a create over an expired row wins and removes the stale document
- a create with expiresAt commits and reads until expiry
- an unencodable payload is MemoryNotSerializable before I/O
- an oversized document is MemoryNotSerializable with a clear error
- deletes the document and succeeds on a missing id
- ifVersion guards the delete
- list returns live ids and excludes expired rows
- list fails closed on an invalid id
- purgeExpired deletes only expired rows and reports the count
- capabilities describe Firestore
- close is idempotent; later calls throw StateError

### File 4: guide_firebase_snippets_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- guide snippets: construction, sync, race, remove, list, purge

### File 5: mapping_test.dart (14 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 14 |
| encodeDocument / decodeDocument | |
| document wire shape | |

**Tests**

- a full envelope round-trips every field
- the payload is always a JSON string, including null
- null optionals are omitted on the wire
- a DateTime expiresAt is accepted on decode (test doubles)
- unknown keys are MemoryCorrupt
- a schema other than the current one is MemoryCorrupt
- an id that does not match the path is MemoryCorrupt
- an invalid revision is MemoryCorrupt
- a generation outside the 32-hex grammar is MemoryCorrupt
- a missing or empty codec, or a bad codecVersion, is MemoryCorrupt
- a non-string payload is MemoryCorrupt
- an invalid updatedAt or expiresAt is MemoryCorrupt
- a non-map meta or non-string meta keys are MemoryCorrupt
- encodes the documented key order for the rules

### File 6: tissue_firebase_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |
| cell_tissue_memory × cell_memory_firebase | |

**Tests**

- a list tissue remembers, restores, and removes through Firestore
- value and map tissues round-trip through Firestore
- two tissues on one project race through the CAS protocol
- a deep replacement writes a transformed snapshot through the 
- a tissue surface reconstructed from a Firestore-backed nucleus 

---

## Runtime Verification Status

Working directory: `packages/cell_memory_firebase` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/cell_guide_memory_snippets_test.dart \
  test/cell_tissue_memory_guide_test.dart \
  test/firebase_store_test.dart \
  test/guide_firebase_snippets_test.dart \
  test/mapping_test.dart \
  test/tissue_firebase_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 43 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
34: ./test/firebase_store_test.dart: list / purgeExpired list fails closed on an invalid id                                          
00:02 +35: ./test/firebase_store_test.dart: list / purgeExpired list fails closed on an invalid id                                          
00:02 +35: ./test/firebase_store_test.dart: list / purgeExpired purgeExpired deletes only expired rows and reports the count                
00:02 +36: ./test/firebase_store_test.dart: list / purgeExpired purgeExpired deletes only expired rows and reports the count                
00:02 +36: ./test/firebase_store_test.dart: contract surface capabilities describe Firestore                                                
00:02 +37: ./test/firebase_store_test.dart: contract surface capabilities describe Firestore                                                
00:02 +37: ./test/firebase_store_test.dart: contract surface close is idempotent; later calls throw StateError                              
00:02 +38: ./test/firebase_store_test.dart: contract surface close is idempotent; later calls throw StateError                              
00:02 +38: loading ./test/tissue_firebase_test.dart                                                                                         
00:02 +38: ./test/tissue_firebase_test.dart: ... Ã— cell_memory_firebase a list tissue remembers, restores, and removes through Firestore    
00:02 +39: ./test/tissue_firebase_test.dart: ... Ã— cell_memory_firebase a list tissue remembers, restores, and removes through Firestore    
00:02 +39: ./test/tissue_firebase_test.dart: cell_tissue_memory Ã— cell_memory_firebase value and map tissues round-trip through Firestore   
00:02 +40: ./test/tissue_firebase_test.dart: cell_tissue_memory Ã— cell_memory_firebase value and map tissues round-trip through Firestore   
00:02 +40: ./test/tissue_firebase_test.dart: ... Ã— cell_memory_firebase two tissues on one project race through the CAS protocol            
00:02 +41: ./test/tissue_firebase_test.dart: ... Ã— cell_memory_firebase two tissues on one project race through the CAS protocol            
00:02 +41: ./test/tissue_firebase_test.dart: ... a deep replacement writes a transformed snapshot through the tissue layer onto Firestore   
00:02 +42: ./test/tissue_firebase_test.dart: ... a deep replacement writes a transformed snapshot through the tissue layer onto Firestore   
00:02 +42: ./test/tissue_firebase_test.dart: ... a tissue surface reconstructed from a Firestore-backed nucleus composes with fromNucleus   
00:02 +43: ./test/tissue_firebase_test.dart: ... a tissue surface reconstructed from a Firestore-backed nucleus composes with fromNucleus   
00:02 +43: All tests passed!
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
├── cell_guide_memory_snippets_test.dart  (1 tests, 1.5 KB, 44 lines)
├── cell_tissue_memory_guide_test.dart  (1 tests, 1.4 KB, 44 lines)
├── firebase_store_test.dart  (21 tests, 9.7 KB, 310 lines)
├── guide_firebase_snippets_test.dart  (1 tests, 4.8 KB, 139 lines)
├── mapping_test.dart  (14 tests, 7.3 KB, 231 lines)
├── tissue_firebase_test.dart  (5 tests, 9.6 KB, 290 lines)
```

**Total lines of test code:** 1,058

*Generated 2026-12-02 by generate_test_verification.py*
