# Performance notes

What the code does, stated as facts. Where nothing was measured, it says
"not measured".

## Rebuild granularity

- A component rebuilds because its `cell_flutter` builder subscribed to
  a cell, not because the surface rebuilt. Do not wrap
  `MitosisA2uiSurface` in a `CellBuilder`.
- `CellValue` and `CellText` without `field` listen to the whole cell;
  any pulse on that cell rebuilds the row.
- With `field`, they use `CellSelector` and rebuild only when the
  selected value for that one key changes. `field` is one key, not a
  path.
- `CellList` uses `CellListView` (the index-keyed builder variant).
  Rows whose elements have no `id` field are keyed by index; reorder
  cost is the widget's, not something this package diffs.
- The tissue-to-list bridge opens exactly one `Cell.observe` egress per
  `CellList` element and rewrites a snapshot mirror per delta pulse.
  Every tissue delta rebuilds the list widget's rows; per-row diffing
  is `CellListView`'s.

## Adapter writes

- `CellDataModelAdapter` writes the whole JSON pointer value on each
  pulse. It is not a patch. Lists are rewritten. The expected size is
  the size of a screen model, not a log.
- The adapter never runs inside component build methods; component
  builders never touch the data model.
- Model-change subscriptions and cell observers are guarded per
  binding, so one user change produces exactly one write in the other
  store.

## Not measured

Rebuild counts, frame times, and memory were not benchmarked for this
release. The statements above follow from the widgets used
(`CellValueBuilder`, `CellSelector`, `CellListView`, `CellAsyncBuilder`)
and their documented contracts.
