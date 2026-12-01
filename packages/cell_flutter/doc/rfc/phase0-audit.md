# Phase 0 Audit — ARCHITECTURE-flutter.md §11/§12 (+ §19/§20)

Status: **accepted** · Owner: architecture lead (executed 2026-11-30)

Input: `ARCHITECTURE-flutter.md` §11 "Status and known gaps" (line 441),
§12 "Design rules" (line 493), §19 "API stability" (line 661), §20
"Roadmap" (line 676), cross-checked against the actual code and the README
*Status* section. The plan files refer to "§11/§12" for the gap list and
the stability policy/roadmap; in the current document the stability policy
lives in §19 and the roadmap in §20, so this audit covers all four
sections.

## Audit method

Each gap below was verified against the code. Where the document and the
code disagree, the code wins (per §11's own rule) and the drift is listed
as a gap itself. Tags:

- **2.0 must** — blocks the 2.0.0 release.
- **2.0 optional** — should land in 2.0.0 if cheap; otherwise 2.1.0.
- **defer** — explicitly out of 2.0.0 scope.

## Known gaps and their 2.0 status

| # | Gap (source) | Verified code state | Tag | Rationale |
|---|---|---|---|---|
| 1 | Per-source error pulses: only `fromFuture` emits `type: 'error'`; `fromStream` errors are cancelled/ignored; `asyncMap` mapper failures are dropped (§11, README Status, `test/error_pulse_sources_test.dart`) | Confirmed in `cell/lib/src/internal/operator/operator_stream_future.dart` (`onError` only cancels) and `operator_async_map.dart` (mapper failure only `_fail`s the source pulse). `CellAsyncBuilder.snapshotForPulse` **already** decodes `type: 'error'` → `AsyncSnapshot.withError`. | **2.0 must** | RFC-001. This is the largest correctness gap: async failures are invisible to the widget layer for two of the three async operators. The decoder needs no change; the core operators do. |
| 2 | `useCellAsync` keeps the previous snapshot across a cell swap (§11, §12 rule 7, README, `use_cell_async.dart` docs) | Confirmed: `useState` seed runs once; the subscription effect only rebinds. The old test literally asserts "snapshot does not reset on cell swap". | **2.0 must** | RFC-002. The widget layer (`CellAsyncBuilder.didUpdateWidget`) already resets; the hook must match (rule 7: "A hook and its equivalent widget must behave identically"). |
| 3 | `useCell` shows the previous slice for one frame after a swap (§12 rule 7 only) | **Already fixed in 1.x.** `use_cell.dart` keys its recompute effect on `[select, eq, notifier]`; the body re-runs synchronously during the build that registers the changed keys, so the first build returns the new slice. Verified by `test/hooks/use_cell_test.dart` ("swap (no flash)"). | **2.0 must** (doc-only) | RFC-002. §12 rule 7 still lists this as a live caveat — a documentation/behavior drift, which rule 8 calls a release blocker. The fix is to correct §12, not the code. |
| 4 | `CellListView` diffing: §20 "Later" promises "diffing optimizations"; Plan 0.3 assumes a naive implementation | Reality is ahead of the plan: `CellListView.keyed` already implements a widget cache + `KeyedSubtree` + `findChildIndexCallback` with state preservation and duplicate-key detection; `reverse` already composes with both variants (since 1.1.0). | **2.0 optional** | RFC-003. The 2.0 work is surface unification (a `.diffed` alias with `keyOf:`, explicit diffing contract, benchmark scenarios) — not a from-scratch reconciler. Removing `reverse` is **rejected** (live-feed consumers exist: `cell_skin` Echo Home). |
| 5 | `emitAndSettle` does not wait for timers (§11) | Confirmed in `src/testing/emit_and_settle.dart`; documented. | **2.0 must** (helper, not fix) | The workaround is hand-rolled pump loops. RFC-005/1.5 ships `pumpCellAsync` so tests stop hand-rolling; `emitAndSettle` semantics stay unchanged (non-breaking). |
| 6 | Font loading for goldens (§11) | Confirmed; `loadAppFonts()` requirement documented. | defer | Tooling comfort, not API. 1.x pattern keeps working unchanged in 2.0. |
| 7 | Concurrent `asyncMap` effect attribution is tracked separately / not claimed (§11, README "does not claim") | Confirmed: `cell` refuses ledgered concurrent modes loudly (`StateError`) and does not verify attribution end-to-end. | defer | Owned by the core `cell` team; RFC-001 defines the **pulse ordering contract** for errors but does not claim replay attribution. Re-verified for 2.0 via the concurrent-failure test matrix (1.1c). |
| 8 | Error pulses are not journalled — replay cannot reconstruct failures (`operator_stream_future.dart` headers, §11) | Confirmed for `fromFuture` today; the RFC-001 change extends the same limitation to `fromStream`/`asyncMap` error pulses. | defer | Documented limitation carried forward. Journaling error pulses ("error-pulse reconstruction") is core-package work for a later revision, not a 2.0 blocker. |
| 9 | The browser DevTools extension is deferred (§20 1.0.x line; §14 describes the in-app registry + overlay only) | `devtools.dart` ships `CellRegistry` / `CellPulseRecord` / `CellInspectorOverlay`; one test is intentionally skipped for the release-mode devtools path (README Status). | **2.0 must** | Phase 2 deliverable 2.2 ships the minimal extension; the skipped test must be unskipped or re-documented (2.0b). |
| 10 | Forms: no multi-cell aggregation controller | `CellTextField`, `CellFormField<T>`, `cellEditingController` exist (0.9.0); there is **no** `CellFormController` for aggregating several `ValueCell`s with a validation pipeline, dirty tracking, and submission gating. | **2.0 must** | RFC-004 → Phase 2 deliverable 2.1. The plan's question "do these components exist?" is answered: yes — the new controller federates them, it does not replace them. |
| 11 | Egress churn: every mount/unmount re-registers an `EgressHandle` (no pooling) | Confirmed: every widget/hook opens one `Cell.observe` per mount and stops it on unmount. List-heavy UIs pay registration churn on scroll. | **2.0 optional** | Internal deliverable 1.7. Non-API; can be dropped from beta.1 if the fuzz suite shows instability (documented fallback). |
| 12 | `cell_flutter.dart` still re-exports the DevTools surface for 1.x compatibility ("scheduled for removal in 2.0") | Confirmed in the barrel and `devtools.dart`. No `@Deprecated` annotations exist anywhere in `lib/` (grep: only `ignore: deprecated_member_use` comments). | **2.0 must** | Deliverable 1.4. The removal is the single largest source-level breaking change; the `cell_flutter_compat` shim covers it. |
| 13 | `flutter_test` is a regular dependency of `cell_flutter` (because `testing.dart` imports it from `lib/`) | Confirmed in `pubspec.yaml` comments: extraction into `cell_flutter_test` is "scheduled for 2.0". | **2.0 optional** | The API-freeze-safe extraction keeps `testing.dart` as a re-export shim. If it risks the beta.1 schedule, defer to 2.1 — it is packaging, not behavior. |
| 14 | Benchmark gate is global, not per-scenario (§18/§20) | Partially ahead of plan: `tool/benchmark.dart` + `benchmark/baseline.json` already implement a 15% **and** 300µs noise floor gate. Per-scenario budgets are still missing. | **2.0 must** | Deliverable 1.6b — per-scenario budgets + the two new targeted benchmarks (CellSelector fast path, CellBuilder VLB direct path). Note: `CellBuilder` already uses `ValueListenableBuilder` directly (1.6c is a benchmark, not an implementation change). |
| 15 | `cell_flutter_lints` ships 4 rules; no rules for the 2.0 patterns | Confirmed (ARCHITECTURE §15). | **2.0 must** | RFC-005 → Phase 2 deliverable 2.4c (three new rules: prefer `CellForm`, prefer `pumpCellAsync`, key `CellListView` in diffing mode). |
| 16 | Ecosystem packages are 0.x: `cell_flutter_router` 0.1.1, `cell_flutter_persistence` 0.1.1 (§16/§17, README) | Confirmed. Router pins `go_router >=14 <18` (18 needs Dart 3.12; repo toolchain is Dart 3.11.5 — widening blocked). | **2.0 must** | Phase 2 deliverable 2.4. The `go_router` widening is a **toolchain** constraint, not a choice: document it and ship the bound unchanged until Dart 3.12. |

## §12 Design-rule conflicts introduced by 2.0

| Rule | 2.0 interaction | Resolution |
|---|---|---|
| 7 (hooks mirror widgets) | RFC-002 eliminates the last documented divergence (`useCellAsync` snapshot retention). After 2.0 the rule holds with **zero** caveats. | Update rule text; keep "key the HookWidget for a full reset" as a general flutter_hooks idiom, not a cell-flutter caveat. |
| 8 (doc/behavior drift is a release blocker) | Gap #3 is a live drift (§12 says `useCell` flashes; code/docs say it doesn't). | Fix §12 during beta.1; the RFC-001 doc sweep removes the "only fromFuture emits" statements everywhere. |

## Roadmap items promoted / deferred

| Roadmap item (§20) | 2.0 decision |
|---|---|
| `CellListView` diffing optimizations (Later) | **Promoted** — surface unification only (RFC-003); the O(n) cache is kept, benchmarked. |
| Form-field federation (Later) | **Promoted** — `CellFormController` (RFC-004). |
| Official persistence encryption adapter (Later) | **Defer to 2.1.0** — Phase 2.4b documents the adapter *path*, ships no new crypto code. |
| DevTools screenshots, per-platform goldens (1.1.0) | **Defer to 2.1.0** — scope discipline (risk register). |
| Browser DevTools extension (1.0.x) | **Promoted** — minimal viable inspector only; time-travel editing and screenshots deferred to 2.1.0. |
| Router bound widening (1.1.0) | **Defer** — blocked on Dart 3.12 toolchain. |

## Exit criteria check

- [x] At least 10 known gaps listed with tags and rationale (16 listed).
- [x] Every 2.0-must item maps to an RFC or a Phase 1/2 deliverable.
- [x] Drift between ARCHITECTURE §12 and the code identified (gap #3).

## Decision log

| Date | Decision | Decided by | Notes |
|---|---|---|---|
| 2026-11-30 | Audit accepted; gap list frozen as the RFC input | AI executor on behalf of architecture lead | Code state, not plan assumptions, is the source of truth. |
