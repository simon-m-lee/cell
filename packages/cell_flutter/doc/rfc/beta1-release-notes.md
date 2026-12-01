# 2.0.0-beta.1 Release Notes (draft for review)

Date: 2026-11-30 · See `CHANGELOG.md` §2.0.0-beta.1 for the terse
version; `doc/migration/1.2-to-2.0.md` is the migration guide.

## Breaking changes (with migration path)

| Change | Migration |
|---|---|
| DevTools symbols removed from `cell_flutter.dart` | Add `import 'package:cell_flutter/devtools.dart';` — or switch to the `cell_flutter_compat` shim during the window (codemod `devtools_barrel_import` ships in beta.2) |
| `Cell.fromStream` / `Cell.asyncMap` now emit `type: 'error'` pulses (core `cell` 3.1.0) | No code change; update tests that asserted the old silent-error behavior. Requires `cell: ^3.1.0` |
| `useCellAsync` resets its snapshot on cell swap | No code change; remove `HookWidget` cell-keying if it was only a workaround |

## New in beta.1

- `CellListView.diffed(keyOf:)` — explicit diffing factory (alias of `.keyed`).
- `useCellKey(Object key)` — full-reset escape hatch for `flutter_hooks`.
- Test helpers: `expectCellError`, `pumpCellAsync`,
  `PulseRecorder.recordErrorPulses()`, `CellTestHarness.disposeAsync()`.
- `CellSelector` identical-value fast path (skip `select` on identical
  emissions from mirror-type cells).
- Benchmark gate now has per-scenario budgets (default 15% + 300µs) and
  two new scenarios (selector fast path, builder VLB direct path).

## What to test

1. **Unified error path** — `CellAsyncBuilder`/`useCellAsync` over a
   failing `fromStream` and a throwing `asyncMap` mapper; concurrent
   mapper ordering; late-subscriber error seeding.
2. **Hooks cell swap** — swap the cell of a live `HookWidget`; first
   frame must show the new cell's state for both `useCell` and
   `useCellAsync`.
3. **CellListView** — `.diffed` state preservation across reorder /
   head-insert / tail-append; `reverse` live feeds unchanged.
4. **DevTools import split** — the production example and DevTools tests
   import `devtools.dart` explicitly; the compat shim restores the 1.x
   shape.

## Deferred from beta.1 (explicit, with rationale)

- **Egress handle pooling (internal deliverable 1.7)** — deferred per the
  plan's own fallback. The pooling cache would introduce a new lifecycle
  class (reuse-after-dispose, double-dispose) requiring a fuzz harness the
  plan budgets separately; shipping it half-validated in an "unstable
  foundation" beta trades one risk for another. Re-evaluate in beta.2/2.1.
- **Error-pulse journaling for replay** — core-package limitation carried
  forward unchanged (documented in `cell` 3.1.0).

## Not in this beta (by design)

`CellFormController`, `CellAnimatedBuilder`, `CellStreamBuilder`,
`cell_flutter_devtools`, migration codemods, ecosystem 1.0 — all land in
beta.2.
