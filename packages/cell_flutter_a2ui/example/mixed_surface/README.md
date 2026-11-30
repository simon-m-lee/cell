# mixed_surface

Runs `cell_flutter_a2ui` without an LLM or an API key.

The app registers three cells — a counter state, a message state, and a
commands ingress — feeds a const A2UI message list through
`MitosisMessageProcessor`, and renders `MitosisA2uiSurface`. The surface
mixes basic-catalog layout (`Column`, `Card`, `Text`) with the four
mitosis components (`CellValue`, `CellText`, `CellButton`,
`CellTextField`); basic-catalog components carry the v1.0 `@catalogId`
key because the surface names the mitosis catalog.

The `Increment` button emits `'increment'` into the commands ingress; an
app-level `Cell.observe` (the stand-in for a Mitose-generated graph)
increments the counter, which `CellValue` displays.

```console
flutter run
```
