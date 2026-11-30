# cell_flutter_a2ui

Binds a Mitosis `CellRegistry` to an A2UI v1.0 catalog, so generative
UI surfaces can be backed by the Cell graph.

## Dependency block

```yaml
dependencies:
  cell: ^3.1.0
  cell_flutter: ^2.0.0
  a2ui_core: ^0.8.0
  a2ui_flutter: ^0.4.0
```

## Usage

```dart
final counter = Cell.state<int>(initial: 0);

final registry = CellRegistry()
  ..register('counter', counter.cell);

final binding = mitosisCatalog(registry: registry);

final processor = MessageProcessor<ComponentImplementation>(
  catalogs: [basicCatalog(), binding.catalog],
);
```

After this, `processor.model.getSurface('phase0')` is observable once a
`createSurface` message naming `kMitosisCatalogId` has been processed.

## What 0.0.1 is and is not

This version registers cells and exposes an **empty** A2UI v1.0
catalog. It does not draw widgets; no `CellValue`, `CellText`, or
other product components ship yet. Components arrive in 0.1.0.

## Stable for Phase 1

- `CellRegistry` (`register`, `unregister`, `cell`, `anyCell`,
  `tryCell`, `contains`, `ids`, `length`, `isEmpty`, `dispose`)
- `CellNotFoundException`, `CellAlreadyRegisteredException`,
  `CellTypeException`
- `kMitosisCatalogId`
- `MitosisCatalogBinding`, `mitosisCatalog()`

## Resolved in 0.0.1 (T0 spike, 2026-12-01)

- `Cell.state<int>(initial: 0)` returns a `StateHandle<int>` record;
  the node is its `cell` field, a `ValueCell<int>`.
- `cell` 3.1.0's `Cell` interface is non-generic, so the registry
  stores `Cell` and typed lookup is `ValueCell<T> cell<T>(String id)`
  with a reified `is ValueCell<T>` check — true after upcast to
  `Object`, verified with a five-line spike. `anyCell` covers
  non-`ValueCell` nodes such as ingress cells.
- `CatalogImplementation` (a `Catalog<ComponentImplementation,
  FunctionImplementation>`) accepts `id`, `protocolVersion`,
  `components` (empty is legal), `functions`, and `instructions`.
- `MessageProcessor<T>({required List<Catalog<T,
  FunctionImplementation>> catalogs})` exposes `model.getSurface(id)`
  and `dispose()`. `basicCatalog()` comes from
  `package:a2ui_flutter/basic_catalog.dart`.
- The plan's target pins `a2ui_core ^0.9.0` / `a2ui_flutter ^0.5.0`
  require Dart 3.13 / Flutter 3.47; the development toolchain is Dart
  3.11.5 / Flutter 3.41.9, so 0.0.1 pins the previous release line
  (0.8 / 0.4, floors Dart 3.10 / Flutter 3.38). Lifting to 0.9/0.5 is
  a Phase 4 task gated on the toolchain upgrade.
- Resolved versions: `cell` 3.1.0 (local checkout), `cell_flutter`
  2.0.0 (local checkout), `a2ui_core` 0.8.0, `a2ui_flutter` 0.4.0.

## License

MIT OR Apache-2.0. See [LICENSE](LICENSE).
