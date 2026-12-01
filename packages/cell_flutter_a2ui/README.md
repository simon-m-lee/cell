# cell_flutter_a2ui

A2UI surfaces whose components read and write a Mitosis `CellRegistry`.
Cells stay the source of truth; the A2UI data model is an optional,
explicit projection, never a competing store.

## Install

```yaml
dependencies:
  cell: ^3.1.0
  cell_flutter: ^2.0.0
  cell_tissue: ^3.0.1
  a2ui_core: ^0.8.0
  a2ui_flutter: ^0.4.0
  cell_flutter_a2ui: ^0.1.0
```

## Quickstart

`example/lib/main.dart` is this quickstart. One value cell, one ingress,
one surface, one button.

```dart
final counter = Cell.state<int>(initial: 0);
final commands = Cell.ingress<String>();

// This observer is the business rule; the button does not contain it.
Cell.observe<Pulse<String>>(
  source: commands.cell,
  effect: (pulse) {
    if (pulse.payload == 'increment') {
      counter.update((counter.cell.value ?? 0) + 1);
    }
  },
);

final registry = CellRegistry()
  ..register('counter', counter.cell)
  ..register('commands', commands.cell);

final processor = MitosisMessageProcessor(registry: registry);
processor.processMessages([
  {'version': '1.0', 'createSurface': {
    'surfaceId': 'main', 'catalogId': kMitosisCatalogId,
  }},
  {'version': '1.0', 'updateComponents': {
    'surfaceId': 'main', 'components': [
      {'id': 'root', 'component': 'Column',
       '@catalogId':
           'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
       'children': ['count', 'inc']},
      {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
      {'id': 'inc', 'component': 'CellButton', 'cellId': 'commands',
       'label': 'Increment', 'payload': 'increment'},
    ],
  }},
]);

runApp(MaterialApp(
  home: Scaffold(
    body: MitosisA2uiSurface(
      surface: processor.model.getSurface('main')!,
      registry: registry,
    ),
  ),
));
```

Generated code binds a registry the host already filled. It does not
recreate the Cell graph and it does not contain the business rule.

## Components

| Component | Purpose | Key props |
|---|---|---|
| `CellValue` | show a cell's value | `cellId`, optional `field` |
| `CellText` | value with prefix, suffix, empty | `cellId`, `field`, `prefix`, `suffix`, `empty` |
| `CellButton` | emit a payload into an ingress | `cellId`, `label`, `payload` |
| `CellTextField` | two-way string field | `cellId`, `label` |
| `CellList` | virtualized `TissueList` rows | `cellId`, `titleField`, `subtitleField` |
| `CellAsync` | loading / data / error | `cellId`, `empty` |

`cellId` is always a literal registry key, never a data binding.

## Mitose

The Mitose presentation guide is **optional**: it runs after the Demo,
classifies BRD sentences as logic or presentation, and never imports
Flutter into `<stem>-Demo.dart`. See
[doc/HowTo-Mitose-A2ui.md](doc/HowTo-Mitose-A2ui.md). An upstream hook
paragraph for mitosis maintainers lives in
[doc/upstream/mitose-ui-hook.md](doc/upstream/mitose-ui-hook.md).

## Limitations

- No per-row A2UI templates; `CellList` rows are plain list tiles.
- Data-model projection is opt-in per binding, through
  `CellDataModelAdapter`. Components never write the model.
- Two-way adapter bindings are scalar-only; lists reject `both` at
  `start()`.
- `field` is one map key, not a path.
- UI ledger rows are Verified only after an executed Flutter test, not
  by reading generated Dart.

## Further reading

- [doc/performance.md](doc/performance.md) — rebuild granularity and
  what is not measured.
- [doc/migrating-from-custom-catalogs.md](doc/migrating-from-custom-catalogs.md)
  — moving a hand-rolled catalog to this package.
- [example/](example/) — the counter quickstart, plus the
  `mixed_surface` and `advanced_bindings` demos.

## License

MIT OR Apache-2.0. See [LICENSE](LICENSE).
