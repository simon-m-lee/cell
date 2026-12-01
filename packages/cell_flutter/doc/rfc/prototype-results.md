# Prototype Validation Summary — Phase 0 Week 4

Compiled 2026-11-30 from the working-tree prototypes. Every command below
was run on this machine; outputs are quoted verbatim (tails).

## RFC-001 prototype — unified async error propagation

**Prototype:** `fromStream` error-pulse emission in
`packages/cell/lib/src/internal/operator/operator_stream_future.dart`;
`asyncMap` error-pulse emission in
`operator_async_map.dart`; expectations updated in
`packages/cell/test/operators_async_routing_test.dart` and the
authoritative `packages/cell_flutter/test/error_pulse_sources_test.dart`.

| Command | Result |
|---|---|
| `cd packages/cell && dart test test/operators_async_routing_test.dart` | **PASS** — `00:02 +63: All tests passed!` |
| `cd packages/cell_flutter && flutter test test/error_pulse_sources_test.dart` | **PASS** — `00:00 +12: All tests passed!` |

End-to-end coverage: `fromStream` error pulse with
`cancelOnError: false`/`true`, `asyncMap` throw and `Future.error` paths,
error retention for late subscribers, `recordPulses` capture, and the
`fromFuture` seed path unchanged. **Blocks beta.1? No** — the primary
path (core change) is feasible and validated; Plan B is not needed.

## RFC-002 prototype — hooks layer stabilization

**Prototype:** ref-based in-build snapshot reset in
`packages/cell_flutter/lib/src/hooks/use_cell_async.dart`; the swap test
rewritten in `test/hooks/use_cell_async_test.dart` to assert reset parity
with `CellAsyncBuilder`.

| Command | Result |
|---|---|
| `cd packages/cell_flutter && flutter test test/hooks/use_cell_async_test.dart test/hooks/use_cell_test.dart` | **PASS** — `00:00 +33: All tests passed!` |

The swap test renders the new cell's seed (`ConnectionState.none`) on the
first frame after the swap and rejects old-cell pulses afterwards. The
existing `useCell` "swap (no flash)" test passes unchanged — the
`flutter_hooks` call-order assertion environment reports no violations.
**Blocks beta.1? No** — automatic reset works; `useCellKey` remains an
optional escape hatch.

## RFC-003 prototype — CellListView diffing

**Prototype:** validation of the existing keyed reconciliation (widget
cache + `KeyedSubtree` + `findChildIndexCallback`) against the plan's
three scenarios. The `.diffed` alias is a Phase 1 surface addition.

| Command | Result |
|---|---|
| `cd packages/cell_flutter && flutter test test/list_view/cell_list_view_test.dart` | **PASS** — `00:06 +17: All tests passed!` |

Covered scenarios: pure reorder (state preserved through keys), head
insertion and tail append (only the new item rebuilds), replacement,
duplicate-key `StateError`, scroll-position survival, 10,000-item scroll,
and `reverse` live-feed pinning (builder, keyed, live feed).
**Blocks beta.1? No** — the diffing approach is already proven no worse
than the plan's baseline; 1.3 reduces to the additive `.diffed` alias.

## RFC-004 prototype — CellForm API

Stub signature compilation deferred to Phase 2 (2.1a) per the plan; the
RFC carries the full API draft and the three example shapes. **Blocks
beta.2? No** — CellForm is a beta.2 feature by design.

## Failures / risks found

1. Two `flutter test` processes running concurrently in the same package
   collided on `build/unit_test_assets` (Flutter tool limitation, not a
   product defect). Prototype runs are therefore **serialized** in this
   session.
2. The core test suite locked the old error contract in two places
   (`asyncMap handles errors gracefully (no emission)`, `fromStream with
   cancelOnError handles errors`) — both expectations were updated to the
   unified contract. This is the expected breaking-change churn, not a
   surprise.

## Exit-gate mapping

- [x] RFC-001 prototype proves the `fromStream` error → `hasError` path (and more).
- [x] RFC-002 prototype proves first-frame correctness after cell swap.
- [x] RFC-003 prototype data shows the diffing approach is no worse than `.keyed`.
- [x] No prototype failure blocks beta.1; beta.2 (CellForm) is unaffected.
