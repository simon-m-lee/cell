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

final processor = MitosisMessageProcessor(registry: registry);

processor.processMessages([
  {'version': '1.0', 'createSurface': {
    'surfaceId': 'main', 'catalogId': kMitosisCatalogId,
  }},
  {'version': '1.0', 'updateComponents': {
    'surfaceId': 'main',
    'components': [
      // Basic-catalog components name their catalog explicitly on a
      // surface whose default catalog is the mitosis catalog.
      {'id': 'root', 'component': 'Column',
       '@catalogId':
           'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
       'children': ['count']},
      {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
    ],
  }},
]);
```

## What this package is

`mitosisCatalog()` always ships six components, in order: `CellValue`,
`CellText`, `CellButton`, `CellTextField`, `CellList`, `CellAsync`.
All six read and write the `CellRegistry`; writes go through the Cell
graph, never the A2UI data model. `CellValue` and `CellText` take an
optional literal `field` for one key of a map cell, `CellList`
virtualizes a `TissueList`, and `CellAsync` renders an async cell's
loading, data, and error states. `MitosisMessageProcessor` pairs
`basicCatalog()` with the mitosis catalog, and `MitosisA2uiSurface`
renders a surface model. See `example/mixed_surface` and
`example/advanced_bindings` for runnable demos without an API key.

**`cellId` is a literal registry key, not a data binding.** Agents may
not invent cell ids — they use only ids the host listed.

**Model projection is opt-in per binding.** Only the cells listed in a
`CellDataModelAdapter`'s `bindings` appear in the surface data model,
and the adapter is the only writer. Components never write the model,
and nothing is projected automatically.

## Mitose pipeline

The Mitose UI guide is **optional**: `doc/HowTo-Mitose-A2ui.md`
classifies BRD sentences as logic or presentation, and
`doc/A2UI-SURFACE-AI-Generator.md` fills a `MitoseSurfacePlan` that
`MitoseA2ui` turns into messages, catalog markdown, and a presentation
library. The fixture is `counter` in `test/mitose_fixture`; its pump
test executes the emitted messages and its JSON is the checked-in
generator lock. CI does not call a model, and verification of a UI row
requires an executed Flutter test — reading the generated Dart is not
Verified.

## Stable surface

- Phase 0: `CellRegistry` (`register`, `unregister`, `cell`, `anyCell`,
  `tryCell`, `emitString`, `contains`, `ids`, `length`, `isEmpty`,
  `dispose`), the three registry exceptions, `kMitosisCatalogId`,
  `MitosisCatalogBinding`, `mitosisCatalog()`
- Phase 1: `kMitosisCatalogInstructions`, `MitosisMessageProcessor`,
  `MitosisA2uiSurface`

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
  3.11.5 / Flutter 3.41.9, so this package pins the previous release
  line (0.8 / 0.4, floors Dart 3.10 / Flutter 3.38). Lifting to 0.9/0.5
  is a Phase 4 task gated on the toolchain upgrade.
- Resolved versions: `cell` 3.1.0 (local checkout), `cell_flutter`
  2.0.0 (local checkout), `a2ui_core` 0.8.0, `a2ui_flutter` 0.4.0.

## Resolved in 0.0.2 (T0 spike)

- `CellValueBuilder<V>` accepts **any** `Cell` and hands the builder a
  `V?`; `CellBuilder<V>` requires a `ValueCell<V>`. Display components
  therefore use `CellValueBuilder<Object?>` on one code path.
- `cell_flutter`'s own `CellTextField({required ValueCell<String> cell,
  InputDecoration? decoration})` covers two-way text with caret
  preservation; the component wraps it, passing
  `InputDecoration(labelText: label)`.
- `Cell.ingress<String>().cell` is a plain `CellBase` at runtime and the
  base `Cell` interface has no public `emit`. `CellRegistry.emitString`
  drives `CellBase.apply` with a command returning `Pulse<String>`,
  which the receptor routes to observers. It refuses stateful
  `ValueCell`s (`CellTypeException`).
- `ComponentProps.string` / `action` read non-throwing; missing props
  give null. Basic-catalog schemas include the `'component': {'const':
  ...}` property; parent names are `Column`, `Row`, `Card`, `List`.
- `A2uiSurface` takes `SurfaceModel<ComponentImplementation>`.
- A2UI v1.0 resolves a component against the catalog its payload names;
  a component from a non-default catalog must carry the reserved
  `@catalogId` key. Sample surfaces name the mitosis catalog and tag
  basic-catalog components explicitly.

## Resolved in 0.0.3 (T0 spike)

- `TissueList<E>` implements both `Cell` and `List<E>`, so it registers
  directly; `add(E)` is the mutation used. Its pulses are granular
  deltas (the changed element), **not** whole-list snapshots, so
  `CellList` bridges each delta to a full snapshot through one
  `Cell.observe` egress and feeds `CellListView` a `ValueCell` snapshot
  mirror. No hand-rolled `ListView.builder` exists in the package. The
  viewport is clamped to a 240-px maximum so the scrollable stays legal
  inside an unbounded flex parent.
- `CellListView.builder({required Cell cell, required itemBuilder})` is
  the index-keyed variant; `CellListView.keyed` requires a static
  `itemKey`, which cannot fall back to index keys for heterogeneous
  rows, so the component uses `.builder` and documents the limitation.
- `CellAsyncBuilder<V>({required Cell cell, required Widget
  Function(BuildContext, AsyncSnapshot<V>) builder})` distinguishes
  loading (`AsyncSnapshot.nothing()`), data (`hasData`), and error
  (`hasError`).
- `CellSelector<V, S>` requires a `ValueCell<V>`; its `select: S
  Function(V?)` plus default `==` equality gives `field` its rebuild
  granularity.
- `surface.dataModel` is a `DataModel` with `get(path)`, `set(path,
  value)`, and `subscribe<T>(path, onChange)`; `set` notifies
  subscribers, so two-way listen mode is supported (guarded against
  loops per binding).
- v1.0 dynamic strings bind with `{'@path': '/user/name'}`.
- `Cell.fromFuture(future, journal: RecordingJournal())` (from
  `package:cell/replay.dart`) is the async-cell factory used in tests;
  it completes on a later microtask.

## License

MIT OR Apache-2.0. See [LICENSE](LICENSE).
