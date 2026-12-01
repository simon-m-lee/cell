## 0.1.0

First published version.

- Six A2UI catalog components over a `CellRegistry`: `CellValue`,
  `CellText`, `CellButton`, `CellTextField`, `CellList`, `CellAsync`.
- `MitosisMessageProcessor` pairs the basic catalog with the mitosis
  catalog; `MitosisA2uiSurface` renders a surface model.
- `CellDataModelAdapter` projects explicit bindings into the surface
  data model; components never write it.
- `MitoseSurfacePlan` + `MitoseA2ui` emitters with an optional Mitose
  presentation guide; `Demo.dart` stays free of Flutter.
- `CellRegistry` with typed lookup and `emitString`.
  `kMitosisCatalogId` is frozen for 0.x.

Also included from the unpublished 0.0.x line: the registry and its
exceptions, the catalog binding, the component factory, the
instructions constant, and the two demo apps.

## 0.0.1

- Add `CellRegistry` and the empty `mitosisCatalog()` binding.
- Not published.

## 0.0.2

- Add `CellValue`, `CellText`, `CellButton`, and `CellTextField` to
  `mitosisCatalog`.
- Add `MitosisMessageProcessor` and `MitosisA2uiSurface`.
- Add `kMitosisCatalogInstructions` and `CellRegistry.emitString`.
- `mitosisCatalog` is no longer empty.
- Add the `example/mixed_surface` demo app.

## 0.0.3

- Add `CellList` and `CellAsync`.
- `CellValue` and `CellText` take an optional `field`.
- Add `CellDataModelAdapter`. Components still do not write the data
  model.
- Add the `example/advanced_bindings` demo app.

## 0.0.4

- Add `MitoseSurfacePlan` and `MitoseA2ui` emitters.
- Add an optional Mitose presentation guide. Demo.dart stays free of
  Flutter.
