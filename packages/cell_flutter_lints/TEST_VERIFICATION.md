# cell_flutter_lints package - Test Verification Report

**Generated:** 2026-12-01
**Package:** cell_flutter_lints (v1.2.0)
**Test Files Analyzed:** 1
**Total Tests:** 1 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [expect_lint_test.dart](#file-1-expect_lint_test.dart-1-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_flutter_lints test suite contains **1 unit tests** across **1 files** in `test/`. Counts are `test(` declarations.

The library under test is **9 source files** in `lib/`: **9** in top-level barrel (`cell_flutter_lints.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **1 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 1 |
| **Total Tests** | 1 |
| **Skipped** | 0 |
| **Last full run** | 1 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 0 (`group(` declarations) |
| **Async-ish tests** | ~1 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | expect_lint_test.dart | 38 | 1 | 1.3 KB | expect lint |
| **Total** | | **38** | **1** | **1.3 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrel (`cell_flutter_lints.dart`) | 9 | 786 | 25.8 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_flutter_lints.dart` | 34 | 1.3 KB |
| `lib/src/rules/avoid_cell_creation_in_build.dart` | 89 | 2.8 KB |
| `lib/src/rules/collection_selector_without_equals.dart` | 103 | 3.4 KB |
| `lib/src/rules/compat_dual_import.dart` | 54 | 1.9 KB |
| `lib/src/rules/forgotten_cell_dispose.dart` | 136 | 4.3 KB |
| `lib/src/rules/keyed_diffing_list.dart` | 65 | 2.3 KB |
| `lib/src/rules/prefer_form_controller.dart` | 61 | 2.2 KB |
| `lib/src/rules/prefer_pump_cell_async.dart` | 124 | 3.7 KB |
| `lib/src/rules/unkeyed_hook_builder.dart` | 120 | 3.9 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: expect_lint_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- every expect_lint fixture in example/ is fulfilled

---

## Runtime Verification Status

Working directory: `packages/cell_flutter_lints` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/expect_lint_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 1 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
0:13 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:14 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:15 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:16 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:17 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:18 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:19 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:20 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:21 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:22 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:23 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:24 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:25 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:26 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:27 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:28 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:29 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:30 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:30 +1: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:30 +1: All tests passed!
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
├── expect_lint_test.dart  (1 tests, 1.3 KB, 38 lines)
```

**Total lines of test code:** 38

*Generated 2026-12-01 by generate_test_verification.py*
