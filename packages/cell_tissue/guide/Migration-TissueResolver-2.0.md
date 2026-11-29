# Migration: TissueResolver typedef → class (cell_tissue 2.0.0)

## Who is affected

Code that passes a bare lambda or named function to `cellResolver:` on
`decodeTissueNucleus`, `Tissue.fromJson`, or any `TissueXxx.fromJson` — and
code that assigns a bare lambda to a `TissueResolver`-typed declaration.

## What changed

`TissueResolver` was a function typedef
(`typedef TissueResolver = Cell? Function(String id);`). It is now a class
that extends `CellResolver` from `package:cell`. Because of that, one
resolver instance can serve both `Tissue.fromJson` **and** `Cell.fromJson`.

## Before / after

```dart
// before (cell_tissue 1.x):
TissueResolver resolver = (id) => graph[id];
decodeTissueNucleus(json, cellResolver: (id) => graph[id]);
final tissue = TissueList.fromJson(json, cellResolver: (id) => graph[id]);

// after (cell_tissue 2.0.0):
TissueResolver resolver = TissueResolver((id) => graph[id]);
decodeTissueNucleus(json, cellResolver: resolver);
final tissue = TissueList.fromJson(json, cellResolver: resolver);

// Or, using the general adapter from cell:
import 'package:cell/cell.dart' show FunctionCellResolver;
decodeTissueNucleus(json, cellResolver: FunctionCellResolver((id) => graph[id]));
```

## Choosing a wrapper

- `TissueResolver((id) => …)` — tissue-specific naming; the result can also
  be passed to `Cell.fromJson`.
- `FunctionCellResolver((id) => …)` — no tissue context; general adapter.
- A `CellResolver` subclass — when resolution logic needs state.

## What still works

- `TissueResolver` variables and instances passed to `cellResolver:`
  continue to work unchanged — the parameter type widened to
  `CellResolver?`.
- `FunctionCellResolver` and custom `CellResolver` subclasses are now
  accepted everywhere a `TissueResolver` was required.

## What no longer compiles

| Before | After |
|---|---|
| `cellResolver: (id) => x` | `cellResolver: TissueResolver((id) => x)` |
| `cellResolver: resolveCell` | `cellResolver: TissueResolver(resolveCell)` |
| `TissueResolver r = (id) => x;` | `TissueResolver r = TissueResolver((id) => x);` |

## Semver note

This is the single breaking change in `cell_tissue 2.0.0`. The migration is
mechanical; there is no deprecation shim.

## See also

- The `TissueResolver` doc comment.
- The `cell_tissue` CHANGELOG (2.0.0 entry).
