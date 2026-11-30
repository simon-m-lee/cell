# advanced_bindings

Shows the Phase 2 bindings without an LLM or API key:

- `CellValue` with the literal `field: name` reading one key of a map
  cell.
- `CellList` virtualizing a `TissueList` of `{id, label}` maps with
  `titleField` and `subtitleField`.
- `CellAsync` bound to an async cell that completes when the app's
  `Complete quote` button is pressed.
- `CellDataModelAdapter` projecting `user` and `bags` into the surface
  data model; the basic-catalog `Text` below the field proves the push
  by reading `/user/name` with a v1.0 `@path` dynamic string.

The `Add bag` and `Complete quote` buttons are app `FilledButton`s
outside `MitosisA2uiSurface`, showing a tissue update crossing into the
catalog without an A2UI action.

```console
flutter run
```
