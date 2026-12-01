# Migration Matrix — cell_flutter 1.2.0 → 2.0.0

Derived from `public-symbol-inventory.yaml` (Task 1.2). Row set =
every inventory symbol tagged `remove`, `signature-change`,
`behavior-change`, plus every 2.0 `add`. Pure `keep` rows are omitted
("no action needed" for the user).

| 1.2.0 Symbol | 2.0.0 Status | 2.0.0 Replacement | Break Type | Needs Compat Shim | Codemod Rule ID | Migration Guide Section |
|---|---|---|---|---|---|---|
| `CellRegistry` / `CellRegistryEntry` / `CellPulseRecord` / `CellInspectorOverlay` (via `cell_flutter.dart`) | remove | import `package:cell_flutter/devtools.dart` | import-site | yes (beta.1) | `devtools_barrel_import` | §2.1 |
| `Cell.fromStream` error behavior | behavior-change | none — errors now emit `type: 'error'` pulses (retained) | behavior | no | — | §3.1 |
| `Cell.asyncMap` error behavior | behavior-change | none — mapper failures emit `type: 'error'` pulses on the output cell, completion order | behavior | no | — | §3.2 |
| `CellAsyncBuilder` / `useCellAsync` error visibility | behavior-change | none — `hasError` now reachable for all three async sources | behavior | no | — | §3.3 |
| `useCellAsync` snapshot retention on cell swap | behavior-change | none — snapshot resets to the new cell's seed on swap (parity with `CellAsyncBuilder`) | behavior | no | — | §4.1 |
| `useCell` stale-slice caveat (doc-only drift) | behavior-fix | none — already correct in 1.2.0; §12 rule 7 corrected | behavior (non-API) | no | — | §4.2 |
| `recordPulses` "error-type filter" workaround | signature-change (helper added) | `recordErrorPulses` (new first-class helper) | additive | no | `record_error_pulses` | §5.2 |
| `CellListView` constructors | keep + add | `CellListView.diffed(keyOf: ...)` added; `.builder` / `.keyed` / `.reverse` unchanged | additive | no | — | §2.3 |
| `CellFormField<T>` | signature-change (optional params added) | `CellFormField(controller: ..., name: ...)` — existing call sites unchanged | additive | no | — | §6.1 |
| `CellTestHarness` teardown | behavior-change (internal) | none — async-aware teardown | internal | no | — | §5.3 |
| `flutter_test` regular dependency / `testing.dart` layout | keep | extraction to `cell_flutter_test` deferred to 2.1 (packaging, not API) | deferred | no | — | §8 |
| (new) `useCellKey` | add | `Key useCellKey(Object key)` — optional full-reset escape hatch | additive | no | — | §4.3 |
| (new) `expectCellError` | add | asserts an async cell emitted an error pulse | additive | no | — | §5.1 |
| (new) `pumpCellAsync` | add | pumps until an async cell settles (timeout) | additive | no | — | §5.1 |
| (new) `recordErrorPulses` | add | error-only view over `recordPulses` | additive | no | `record_error_pulses` | §5.2 |
| (new) `CellFormController` + `CellFormSubmitResult` | add | multi-cell aggregation, validation pipeline, dirty tracking, submission gate | additive | no | — | §6 |
| (new) `CellAnimatedBuilder` / `CellStreamBuilder` | add | adapter widgets (Phase 2.3) | additive | no | — | §7 |
| (new) `registerCellDevTools` | add | DevTools extension entry point | additive | no | — | §7.3 |

## Checks

- [x] Every `remove` row has a compat-shim name recorded (the shim
      re-exports the 2.0 symbol under the 1.x import shape — see §2.1 of
      the migration guide).
- [x] Every behavior change that needs **no user code change** is grouped
      in the migration guide under "No action needed, behavior improved".
- [x] Codemod rule IDs (`devtools_barrel_import`, `record_error_pulses`)
      are unique and do not collide with the `cell_flutter_lints` rule
      namespace (`cell_*`).
- [x] Row count matches the inventory's non-`keep` + `add` rows.

## Notes on plan assumptions that did not survive the audit

1. **`CellScope.of` → `CellScope.valueOf`** (Plan.md 2.5 example) — no
   such deprecated pair exists in `lib/src/cell_scope.dart`. Dropped from
   the codemod set.
2. **`CellListView.reverse` removal** (Plan.md 0.3/1.3) — rejected by
   RFC-003; kept and composed with diffing.
3. **`CellListView` diffing rewrite** (Plan.md 1.3) — RFC-003 scoped it to
   the `.diffed` alias plus explicit tests; the diffing machinery already
   existed in `.keyed`.
4. **`useCell` one-frame stale slice** (Plan.md 0.2/1.2) — already fixed
   in 1.2.0; the matrix row is a documentation-drift fix.
