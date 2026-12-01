# What's new in cell_flutter 2.0

Draft for the release post / video script (Phase 3 deliverable 3.2e).

## One paragraph

`cell_flutter` 2.0 closes the two largest correctness gaps of the 1.x
line — async failures that were invisible for two of the three async
operators, and hook state that disagreed with the widget layer on cell
swap — then layers the additive surface: a real form federation
controller, two interop widgets, migration tooling, ecosystem 1.0
releases, and a DevTools story. The breaking-change list is short by
design: one import split, and two behavior improvements that almost
nobody has to change code for.

## The seven things

1. **Unified async error propagation.** `Cell.fromStream` and
   `Cell.asyncMap` now emit `type: 'error'` pulses on failure (core
   `cell` 3.1.0), so `CellAsyncBuilder` / `useCellAsync` show `hasError`
   for all three async sources. Errors are retained for late
   subscribers; concurrent mapper failures follow completion order.
2. **Hooks stabilization.** Both historical cell-swap caveats are gone:
   `useCell` returns the new cell's slice and `useCellAsync` resets the
   snapshot to the new cell's seed on the first frame of a swap.
   `useCellKey` remains for the full-reset idiom.
3. **`CellListView.diffed`.** An explicit opt-in spelling of keyed
   reconciliation (`keyOf:`), state-preserving across reorders and
   mutations; `.builder`, `.keyed`, and `reverse` are unchanged.
4. **`CellFormController`.** Aggregate cells, run a sync-then-async
   validation pipeline with stale-result discard, track dirtiness, and
   gate submission — without replacing `Form` / `FormField`.
5. **Adapter widgets.** `CellAnimatedBuilder` (cell → `Animation<double>`)
   and `CellStreamBuilder` (cell → `Stream` with automatic egress
   disposal).
6. **Migration tooling.** `cell_flutter_compat` restores the 1.x import
   shape during the window; `cell_flutter_migration` codemods the two
   mechanical changes with a review-first diff; the migration guide
   covers every row of the migration matrix.
7. **Ecosystem and DevTools.** `cell_flutter_router` 1.0.0,
   `cell_flutter_persistence` 1.0.0 (encryption adapter path documented),
   `cell_flutter_lints` 1.2.0 (four new rules), and the
   `cell_flutter_devtools` extension entry point.

## Should I upgrade?

- **You use only `CellBuilder` / `CellSelector` / `CellValueBuilder`:**
  the migration is mechanical (one import split if you touch DevTools;
  otherwise nothing). Upgrade with confidence.
- **You use `CellListView` with `reverse`:**
  nothing changes — `reverse` still composes with the diffing variants.
- **You use `fromStream` / `asyncMap`:**
  no code change; your `hasError` branches now actually fire. Update
  tests that asserted the old silent-failure behavior (§3 of the
  migration guide).
- **You use `useCellAsync` and keyed widgets to reset it:**
  remove the workaround keys if you want; they still work.
- **You use `CellFormField` / `CellTextField`:**
  signatures unchanged; `CellFormController` is additive.

## Links

- Migration guide: `doc/migration/1.2-to-2.0.md`
- Design record: `doc/rfc/` (RFC-001 … RFC-005)
- Changelog: `CHANGELOG.md` §2.0.0
