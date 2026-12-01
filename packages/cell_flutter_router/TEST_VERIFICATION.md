# cell_flutter_router package - Test Verification Report

**Generated:** 2026-12-01
**Package:** cell_flutter_router (v1.0.0)
**Test Files Analyzed:** 1
**Total Tests:** 6 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [cell_router_test.dart](#file-1-cell_router_test.dart-6-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_flutter_router test suite contains **6 unit tests** across **1 files** in `test/`. Counts are `test(` declarations.

The library under test is **6 source files** in `lib/`: **6** in top-level barrels (`cell_flutter_router.dart`, `hooks.dart`).

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **20 passed**, 0 failed (exit 0).

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 1 |
| **Total Tests** | 6 |
| **Skipped** | 0 |
| **Last full run** | 20 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 4 (`group(` declarations) |
| **Async-ish tests** | ~0 (heuristic) |
| **Line coverage (`lib/`)** | *(pass `--coverage` or provide lcov.info)* |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | cell_router_test.dart | 476 | 6 | 14.6 KB | cell router; groups: CellRouterState, Cell.routerState, CellRouterStateMirror, CellRouterScope + useCellRouter |
| **Total** | | **476** | **6** | **14.6 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_flutter_router.dart`, `hooks.dart`) | 6 | 418 | 13.5 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_flutter_router.dart` | 11 | 0.4 KB |
| `lib/hooks.dart` | 12 | 0.4 KB |
| `lib/src/cell_router_scope.dart` | 97 | 3.0 KB |
| `lib/src/cell_router_state.dart` | 86 | 2.7 KB |
| `lib/src/cell_router_state_mirror.dart` | 147 | 4.7 KB |
| `lib/src/use_cell_router.dart` | 65 | 2.3 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: cell_router_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |
| CellRouterState | |
| Cell.routerState | |
| CellRouterStateMirror | |
| CellRouterScope + useCellRouter | |

**Tests**

- construction, equality, and hash
- toJson/fromJson round-trips location and query params
- extra is deliberately excluded from persistence
- non-JSON-safe extras are detected
- toString is readable
- creates a restorable cell with the initial location

---

## Runtime Verification Status

Working directory: `packages/cell_flutter_router` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/cell_router_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 20 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
e:flutter/src/scheduler/binding.dart:1430:15)
#465    SchedulerBinding.handleDrawFrame (package:flutter/src/scheduler/binding.dart:1345:9)
#466    AutomatedTestWidgetsFlutterBinding.pump.<anonymous closure> (package:flutter_test/src/binding.dart:1960:9)
#469    TestAsyncUtils.guard (package:flutter_test/src/test_async_utils.dart:74:41)
#470    AutomatedTestWidgetsFlutterBinding.pump (package:flutter_test/src/binding.dart:1949:27)
#471    WidgetTester.pumpWidget.<anonymous closure> (package:flutter_test/src/widget_tester.dart:598:22)
#474    TestAsyncUtils.guard (package:flutter_test/src/test_async_utils.dart:74:41)
#475    WidgetTester.pumpWidget (package:flutter_test/src/widget_tester.dart:595:27)
#476    main.<anonymous closure>.<anonymous closure> (file:///./test/cell_router_test.dart:331:20)
#477    testWidgets.<anonymous closure>.<anonymous closure> (package:flutter_test/src/widget_tester.dart:192:29)
<asynchronous suspension>
#478    TestWidgetsFlutterBinding._runTestBody (package:flutter_test/src/binding.dart:1682:5)
<asynchronous suspension>
<asynchronous suspension>
(elided 5 frames from dart:async and package:stack_trace)

════════════════════════════════════════════════════════════════════════════════════════════════════
══╡ EXCEPTION CAUGHT BY RENDERING LIBRARY ╞═════════════════════════════════════════════════════════
The following assertion was thrown during layout:
A RenderFlex overflowed by 99400 pixels on the bottom.

The relevant error-causing widget was:
  Column
  Column:file:///./test/cell_router_test.dart:337:42

The overflowing RenderFlex has an orientation of Axis.vertical.
The edge of the RenderFlex that is overflowing has been marked in the rendering with a yellow and
black striped pattern. This is usually caused by the contents being too big for the RenderFlex.
Consider applying a flex factor (e.g. using an Expanded widget) to force the children of the
RenderFlex to fit within the available space instead of being sized to their natural size.
This is considered an error condition because it indicates that there is content that cannot be
seen. If the content is legitimately bigger than the available space, consider clipping it with a
ClipRect widget before putting it in the flex, or using a scrollable container rather than a Flex,
like a ListView.
The specific RenderFlex in question is: RenderFlex#26611 OVERFLOWING:
  needs compositing
  creator: Column ← Builder ← DefaultSelectionStyle ← _ScaffoldMessengerScope ← ScaffoldMessenger ←
    DefaultSelectionStyle ← IconTheme ← IconTheme ← InheritedCupertinoTheme ← CupertinoTheme ←
    _InheritedTheme ← Theme ← ⋯
  parentData: <none> (can use size)
  constraints: BoxConstraints(w=800.0, h=600.0)
  size: Size(800.0, 600.0)
  direction: vertical
  mainAxisAlignment: start
  mainAxisSize: max
  crossAxisAlignment: center
  verticalDirection: down
  spacing: 0.0
◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤
════════════════════════════════════════════════════════════════════════════════════════════════════

00:02 +19: CellRouterScope + useCellRouter useCellRouter throws without a scope                                                                                                                        
00:02 +19: CellRouterScope + useCellRouter controller pop delegates to go_router                                                                                                                       
00:02 +20: CellRouterScope + useCellRouter controller pop delegates to go_router                                                                                                                       
00:02 +20: All tests passed!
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
├── cell_router_test.dart  (6 tests, 14.6 KB, 476 lines)
```

**Total lines of test code:** 476

*Generated 2026-12-01 by generate_test_verification.py*
