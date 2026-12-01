# cell_memory_sqlite package - Test Verification Report

**Generated:** 2026-12-02
**Package:** cell_memory_sqlite (v0.1.1)
**Test Files Analyzed:** 2
**Total Tests:** 30 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [reopen_test.dart](#file-1-reopen_test.dart-1-tests)
  - [sqlite_store_test.dart](#file-2-sqlite_store_test.dart-29-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `flutter test`](#last-flutter-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_memory_sqlite test suite contains **30 unit tests** across **2 files** in `test/`. Counts are `test(` / `testWidgets(` declarations.

The library under test is **2 source files** in `lib/`: **1** in top-level barrels (`cell_flutter.dart`, `hooks.dart`, `testing.dart`); **1** in `lib/src/` — widget layer.

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(` / `testWidgets(`.

### Snapshot

Last `flutter test` is **red**: 0 passed, **0 failed** (exit 1).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 2 |
| **Total Tests** | 30 |
| **Skipped** | 0 |
| **Last full run** | 0 passed, 0 failed, 0 skipped (exit 1) |
| **Test Groups** | 1 (`group(` declarations) |
| **Async-ish tests** | ~30 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | reopen_test.dart | 60 | 1 | 1.9 KB | reopen |
| 2 | sqlite_store_test.dart | 522 | 29 | 18.8 KB | sqlite store; groups: SqliteMemoryStore |
| **Total** | | **582** | **30** | **20.7 KB** | |

---

## Source Under Test (`lib/`)

The whole binding surface is inventoried: the top-level barrels, the widget layer, and the devtools / forms / hooks / testing sub-libraries.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_flutter.dart`, `hooks.dart`, `testing.dart`) | 1 | 14 | 0.5 KB |
| `lib/src/` — widget layer | 1 | 448 | 15.1 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_memory_sqlite.dart` | 14 | 0.5 KB |
| `lib/src/sqlite_store.dart` | 448 | 15.1 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: reopen_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- write, close, reopen the same path, read — the envelope is 

### File 2: sqlite_store_test.dart (29 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 29 |
| SqliteMemoryStore | |

**Tests**

- open creates the table and sets user_version to 2
- opening a database with any other user_version throws 
- a Map payload with source cell and meta survives write then read
- a List payload survives as JSON text
- a null payload is the JSON token null, not SQL NULL
- reading a missing id returns null and inserts no row
- the first write installs revision 1 and returns the envelope
- compare-and-swap: the second stale writer gets MemoryConflict 
- a retry of the committed record is a no-op: the revision does 
- remove deletes the row; a second remove succeeds
- remove(ifVersion) refuses a stale version and leaves the row
- a row whose payload is not JSON throws MemoryCorrupt on read 
- hostile ids are rejected with ArgumentError before any 
- a second close returns the first close future and later calls 
- a second open of a live path throws StateError before opening 
- capabilities declare the cross-process CAS and native TTL
- the same fixture round-trips identically through 
- reads return defensive copies (payload aliasing is impossible)
- a retry at the same expected revision commits the next revision
- the lost-response retry of a create is a successful no-op
- a different payload against a stale expected version is a 
- revision 2 with a different generation at the right expected 
- remove, create a new life, advance it; the stale writer sends the 
- a retry of the same content at the same revision commits the 
- retry with the same payload and a new generation conflicts
- expired rows read as absent and a create succeeds over them
- expired rows are excluded from list and purgeExpired removes 
- a stale writer after expiry conflicts instead of reviving the 
- a new codec version round-trips through the envelope

---

## Runtime Verification Status

Working directory: `packages/cell_memory_sqlite` (package-relative; host paths omitted).

`flutter test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/fuzz/fuzz_harness.dart` that have no `main()`).

```bash
flutter pub get
flutter test \
  test/reopen_test.dart \
  test/sqlite_store_test.dart
```

### Last `flutter test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 0 | 0 | 0 | 1 |

Status: **red**.

<details><summary>tail of test log</summary>

```
Resolving dependencies in `.
Downloading packages...
  _fe_analyzer_shared 91.0.0 (111.0.0 available)
  _flutterfire_internals 1.3.59 (1.4.0 available)
  analyzer 8.4.1 (14.7.0 available)
  cli_util 0.6.1 (0.6.2 available)
  clock 1.1.2 (1.1.3 available)
  cloud_firestore 5.6.12 (7.2.0 available)
  cloud_firestore_platform_interface 6.6.12 (8.2.0 available)
  cloud_firestore_web 4.4.12 (5.9.0 available)
  code_assets 1.2.1 (2.2.0 available)
  crypto 3.0.7 (3.0.8 available)
  firebase_auth 5.7.0 (7.1.0 available)
  firebase_auth_platform_interface 7.7.3 (9.2.0 available)
  firebase_auth_web 5.15.3 (6.4.0 available)
  firebase_core 3.15.2 (5.2.0 available)
  firebase_core_platform_interface 6.0.3 (8.2.0 available)
  firebase_core_web 2.24.1 (4.2.0 available)
  frontend_server_client 4.0.0 (4.2.0 available)
  hooks 2.0.2 (2.2.0 available)
  http_multi_server 3.2.2 (3.2.3 available)
  matcher 0.12.19 (0.12.20 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  meta 1.17.0 (1.19.0 available)
  native_toolchain_c 0.19.2 (0.19.6 available)
  package_config 2.2.0 (3.0.0 available)
  platform 3.1.6 (3.2.0 available)
  record_use 0.6.0 (1.1.1 available)
  shelf 1.4.2 (1.4.3 available)
  shelf_static 1.1.3 (1.2.0 available)
  sqflite 2.4.2+1 (2.4.6 available)
  sqflite_android 2.4.2+3 (2.4.6 available)
  sqflite_common 2.5.8 (2.5.17 available)
  sqflite_common_ffi 2.4.0+3 (2.4.7 available)
  sqflite_darwin 2.4.2 (2.4.6 available)
  sqflite_platform_interface 2.4.0 (2.4.4 available)
  sqlite3 3.5.2 (3.9.2 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  stack_trace 1.12.1 (1.12.2 available)
  synchronized 3.4.0+1 (3.6.1+1 available)
  test 1.30.0 (1.33.0 available)
  test_api 0.7.10 (0.7.15 available)
  test_core 0.6.16 (0.6.21 available)
  vector_math 2.2.0 (2.4.4 available)
  vm_service 14.3.1 (15.4.0 available)
  web 1.1.1 (1.1.2 available)
Got dependencies in `.
44 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
Resolving dependencies in `..\..\packages\cell_memory_sqlite\example`...

Because cell_memory_sqlite_example depends on cell_memory ^1.0.2 which doesn't match any versions, version solving failed.
Failed to update packages.
```

</details>

---

## Recommendations

1. Keep this report generated — do not hand-count `test(` / `testWidgets(`./ `testWidgets(`.
2. CI should run `flutter test` from the package root (or the explicit file list above) so widget tests, goldens, fuzz, and soak all run.
3. Golden suites (`test/golden/`) are regeneration-checked — run the golden regeneration task and commit the images when a widget's rendering changes.
4. The fuzz and soak suites are CI-only or long-running; keep the deterministic smoke variants in the default `flutter test` run.
5. Coverage targets should be tracked per sub-library (`lib/src/`, `lib/src/hooks/`, `lib/src/testing/`, …), not just the whole `lib/` average.
6. Migration-guide fixtures (`test/migration/`) verify every before/after snippet pair compiles and renders — keep them in sync when the guides change.

---

## Appendix: File Locations

```
test/
├── reopen_test.dart  (1 tests, 1.9 KB, 60 lines)
├── sqlite_store_test.dart  (29 tests, 18.8 KB, 522 lines)
```

**Total lines of test code:** 582

*Generated 2026-12-02 by generate_test_verification.py*
