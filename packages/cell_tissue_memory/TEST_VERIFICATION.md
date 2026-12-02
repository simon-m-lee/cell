# cell_tissue_memory package - Test Verification Report

**Generated:** 2026-12-02
**Package:** cell_tissue_memory (v0.1.2)
**Test Files Analyzed:** 3
**Total Tests:** 19 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [from_nucleus_tissue_test.dart](#file-1-from_nucleus_tissue_test.dart-7-tests)
  - [guide_howto_memory_test.dart](#file-2-guide_howto_memory_test.dart-1-tests)
  - [memory_tissue_test.dart](#file-3-memory_tissue_test.dart-11-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_tissue_memory test suite contains **19 unit tests** across **3 files** in `test/`. Counts are `test(` declarations.

The library under test is **2 source files** in `lib/`: **2** in top-level barrels (`cell_skin.dart`, `cell_skin_rest.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **19 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 3 |
| **Total Tests** | 19 |
| **Skipped** | 0 |
| **Last full run** | 19 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 6 (`group(` declarations) |
| **Async-ish tests** | ~19 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | from_nucleus_tissue_test.dart | 300 | 7 | 9.5 KB | from nucleus tissue; groups: MemoryTissue.fromNucleus, tissue-layer discipline through open, MemoryTissueValue.fromNucleus |
| 2 | guide_howto_memory_test.dart | 241 | 1 | 8.2 KB | guide howto memory |
| 3 | memory_tissue_test.dart | 285 | 11 | 9.0 KB | memory tissue; groups: MemoryTissue (collections), MemoryTissueValue (scalar), MemoryTissueMap (keyed) |
| **Total** | | **826** | **19** | **26.7 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_skin.dart`, `cell_skin_rest.dart`) | 2 | 804 | 27.8 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_tissue_memory.dart` | 47 | 2.2 KB |
| `lib/src/memory_tissue.dart` | 757 | 25.6 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: from_nucleus_tissue_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |
| MemoryTissue.fromNucleus | |
| tissue-layer discipline through open | |
| MemoryTissueValue.fromNucleus | |

**Tests**

- a view over a manually built nucleus is a full durability link
- the static type erases the durability surface
- two tissue views over one nucleus share the same runtime link
- a partial catalog is fail-closed for missing actions
- a custom catalog view replaces one capability
- a deep replacement writes a transformed snapshot through the 
- a scalar view over a manually built nucleus persists

### File 2: guide_howto_memory_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- every non-Firestore guide snippet compiles and behaves as claimed

### File 3: memory_tissue_test.dart (11 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 11 |
| MemoryTissue (collections) | |
| MemoryTissueValue (scalar) | |
| MemoryTissueMap (keyed) | |

**Tests**

- openList restores the stored snapshot into the tissue
- a MemoryTissue is a MemoryCell of the snapshot
- rememberList persists every mutation as the snapshot
- openSet and openQueue round-trip their snapshots
- a governed deputy keeps the tissue type and narrows permissions
- the unmodifiable view keeps the tissue type and rejects writes
- a stored snapshot refused by collection governance fails the 
- a stored map refused by governance fails the open as corrupt
- open restores the stored value and remembers updates
- a value refused by tissue governance fails the open as corrupt
- open restores keys and remember persists the map snapshot

---

## Runtime Verification Status

Working directory: `packages/cell_tissue_memory` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/from_nucleus_tissue_test.dart \
  test/guide_howto_memory_test.dart \
  test/memory_tissue_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 19 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
ry_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +3: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +4: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +5: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +6: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +7: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +8: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +9: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                         
00:00 +10: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +11: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +12: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +13: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +14: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +15: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +16: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +17: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +17: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
All guide snippets verified.

00:00 +18: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +19: test/guide_howto_memory_test.dart: every non-Firestore guide snippet compiles and behaves as claimed                                                                                        
00:00 +19: All tests passed!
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
├── from_nucleus_tissue_test.dart  (7 tests, 9.5 KB, 300 lines)
├── guide_howto_memory_test.dart  (1 tests, 8.2 KB, 241 lines)
├── memory_tissue_test.dart  (11 tests, 9.0 KB, 285 lines)
```

**Total lines of test code:** 826

*Generated 2026-12-02 by generate_test_verification.py*
