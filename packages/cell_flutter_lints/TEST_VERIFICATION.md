# cell_flutter_lints package - Test Verification Report

**Generated:** 2026-11-28
**Package:** cell_flutter_lints (v0.1.1)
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

The library under test is **5 source files** in `lib/`: **5** in top-level barrel (`cell_flutter_lints.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **red**: 0 passed, **1 failed** (exit 1).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 1 |
| **Total Tests** | 1 |
| **Skipped** | 0 |
| **Last full run** | 0 passed, 1 failed, 0 skipped (exit 1) |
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
| top-level barrel (`cell_flutter_lints.dart`) | 5 | 473 | 15.2 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_flutter_lints.dart` | 25 | 0.9 KB |
| `lib/src/rules/avoid_cell_creation_in_build.dart` | 89 | 2.8 KB |
| `lib/src/rules/collection_selector_without_equals.dart` | 103 | 3.4 KB |
| `lib/src/rules/forgotten_cell_dispose.dart` | 136 | 4.3 KB |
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
| 0 | 1 | 0 | 1 |

Status: **red**.

<details><summary>tail of test log</summary>

```

00:00 +0: loading test/expect_lint_test.dart                                                                                                                                                           
00:00 +0: every expect_lint fixture in example/ is fulfilled                                                                                                                                           
00:00 +0 -1: every expect_lint fixture in example/ is fulfilled [E]                                                                                                                                    
  custom_lint failed (exit 255):
  
  Because every version of cell_flutter from path depends on cell ^2.2.0 which doesn't match any versions, cell_flutter from path is forbidden.
  So, because cell_flutter_lints_example depends on cell_flutter from path, version solving failed.
  
  
  package:matcher                  fail
  test\expect_lint_test.dart 30:7  main.<fn>
  

To run this test again: D:\opt\flutter\flutter-3.41.9\bin\cache\dart-sdk\bin\dart.exe test test/expect_lint_test.dart -p vm --plain-name "every expect_lint fixture in example/ is fulfilled"

00:00 +0 -1: Some tests failed.                                                                                                                                                                        

Consider enabling the flag chain-stack-traces to receive more detailed exceptions.
For example, 'dart test --chain-stack-traces'.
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

*Generated 2026-11-28 by generate_test_verification.py*
