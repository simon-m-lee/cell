---
name: cell-flutter-reactive-widgets
description: >-
  Build reactive Flutter UI with package:cell_flutter — CellBuilder,
  CellSelector, CellListener, CellAsyncBuilder, CellErrorBoundary, hooks,
  and the widget-testing surface. Use when a requirement or widget asks to
  render a Cell's value, listen to pulses, show async snapshots, or test a
  widget that reads cells.
---

# Reactive widgets — package:cell_flutter (Mitosis Flutter layer)

## Workflow

1. Choose the widget from the table below.
2. Keep cell creation **out of `build`** — create cells in `initState`,
   a `late final`, or outside the widget; the
   `avoid_cell_creation_in_build` lint enforces this.
3. Select narrow state with a selector (`CellSelector` / `useCell`) so a
   widget rebuilds only when its slice changes.
4. Compile-check under `flutter analyze` before finishing.

## Choosing a widget

| Need | API |
|---|---|
| Render a cell's value | `CellBuilder` / `CellSelector` |
| Side effect per pulse (navigation, snackbar) | `CellListener` |
| Async snapshot (loading / data / error) | `CellAsyncBuilder` |
| Catch a subtree error and show a fallback | `CellErrorBoundary` |
| Value in a `HookWidget` | `useCell` / `useCellValue` |
| Compose with other hooks | `useCellNotifier` |
| List of cells or values | `CellListView` |

## Hard rules

- Never create a `Cell` or `ValueCell` inside `build`.
- Use `CellSelector` (or `useCell` with a selector) for derived slices;
  reading a whole collection cell in every widget defeats the graph.
- `CellListener` runs side effects only — it never mutates the cell it
  listens to.
- Always dispose `CellNotifier` controllers and stop `EgressHandle`s in
  `dispose`.
- Widget tests import `package:cell_flutter/testing.dart` for the
  pump/settle helpers instead of hand-rolled `tester.pump` loops.

## Minimal example

```dart
import 'package:cell/cell.dart';
import 'package:cell_flutter/cell_flutter.dart';

final count = Cell.state<int>(initial: 0).cell;

// Inside a widget build:
CellBuilder(
  cell: count,
  builder: (context, value) => Text('count: $value'),
);

// Side effect per pulse:
CellListener(
  cell: count,
  onPulse: (pulse) => debugPrint('pulse: ${pulse.payload}'),
  child: const SizedBox.shrink(),
);
```

## References

- `package:cell_flutter/hooks.dart` — `useCell`, `useCellValue`,
  `useCellNotifier`, `useCellListener`, `useCellAsync`.
- `package:cell_flutter/testing.dart` — the widget-testing helpers.
