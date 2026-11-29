# cell_flutter_persistence package - Test Verification Report

**Generated:** 2026-11-28
**Package:** cell_flutter_persistence (v0.1.1)
**Test Files Analyzed:** 1
**Total Tests:** 17 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [cell_persistence_test.dart](#file-1-cell_persistence_test.dart-17-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_flutter_persistence test suite contains **17 unit tests** across **1 files** in `test/`. Counts are `test(` declarations.

The library under test is **5 source files** in `lib/`: **5** in top-level barrel (`cell_flutter_persistence.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **red**: 0 passed, **0 failed** (exit 1).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 1 |
| **Total Tests** | 17 |
| **Skipped** | 0 |
| **Last full run** | 0 passed, 0 failed, 0 skipped (exit 1) |
| **Test Groups** | 3 (`group(` declarations) |
| **Async-ish tests** | ~16 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | cell_persistence_test.dart | 335 | 17 | 10.2 KB | cell persistence; groups: InMemoryAdapter, SharedPreferencesAdapter, PersistedCell |
| **Total** | | **335** | **17** | **10.2 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrel (`cell_flutter_persistence.dart`) | 5 | 404 | 12.4 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_flutter_persistence.dart` | 12 | 0.4 KB |
| `lib/src/cell_persistence_adapter.dart` | 39 | 1.3 KB |
| `lib/src/in_memory_adapter.dart` | 38 | 1.2 KB |
| `lib/src/persisted_cell.dart` | 188 | 5.4 KB |
| `lib/src/shared_preferences_adapter.dart` | 127 | 4.1 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: cell_persistence_test.dart (17 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 17 |
| InMemoryAdapter | |
| SharedPreferencesAdapter | |
| PersistedCell | |

**Tests**

- read, write, delete round-trip
- seeded contents are readable
- string round-trips
- int, bool, double round-trip
- List<String> round-trips
- custom types round-trip through JSON codecs
- custom types without codecs throw UnsupportedError
- factory produces a RestorableCell with the initial value
- load restores the persisted value
- load with no persisted data keeps the initial
- a failing adapter read is handled gracefully
- immediate mode writes on every change
- debounced mode writes after the quiet period
- debounced mode coalesces bursts into one write
- onAppPause mode writes only on handleAppPaused
- persistNow writes immediately
- dispose stops writes and cancels debounce

---

## Runtime Verification Status

Working directory: `packages/cell_flutter_persistence` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/cell_persistence_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 0 | 0 | 0 | 1 |

Status: **red**.

<details><summary>tail of test log</summary>

```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 93.0.0 (111.0.0 available)
  analyzer 10.0.1 (14.7.0 available)
! cell 2.2.0 from path ..\cell (overridden)
! cell_flutter 1.1.0 from path ..\cell_flutter (overridden)
  cli_util 0.6.0 (0.6.1 available)
  clock 1.1.2 (1.1.3 available)
  coverage 1.16.0 (1.16.2 available)
  flutter_hooks 0.20.5 (0.21.4 available)
  flutter_lints 4.0.0 (6.0.0 available)
  frontend_server_client 4.1.0 (4.2.0 available)
  lints 4.0.0 (6.1.0 available)
  matcher 0.12.19 (0.12.20 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  meta 1.17.0 (1.19.0 available)
  package_config 2.2.0 (3.0.0 available)
  platform 3.1.6 (3.2.0 available)
  shared_preferences_android 2.4.23 (2.5.5 available)
  shared_preferences_foundation 2.5.7 (2.6.2 available)
  stack_trace 1.12.1 (1.12.2 available)
  synchronized 3.4.0+1 (3.6.1+1 available)
  test 1.30.0 (1.33.0 available)
  test_api 0.7.10 (0.7.15 available)
  test_core 0.6.16 (0.6.21 available)
  vector_math 2.2.0 (2.4.4 available)
  web 1.1.1 (1.1.2 available)
Got dependencies!
23 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
Resolving dependencies in `.\example`...

Because every version of cell_flutter_persistence from path depends on cell ^2.2.0 which doesn't match any versions, cell_flutter_persistence from path is forbidden.
So, because cell_flutter_persistence_example depends on cell_flutter_persistence from path, version solving failed.
Failed to update packages.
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
├── cell_persistence_test.dart  (17 tests, 10.2 KB, 335 lines)
```

**Total lines of test code:** 335

*Generated 2026-11-28 by generate_test_verification.py*
