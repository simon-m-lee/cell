# Migrating from a hand-rolled catalog

For code that already wrote a `ComponentImplementation` closing over a
`Cell` — the shape of the earlier counter sketch.

## Steps

1. Put those cells in a `CellRegistry` under the ids the agent will
   say.
2. Delete the private catalog if the component is one of the six
   built-ins. Use `mitosisCatalog` or `MitosisMessageProcessor`.
3. Keep a private `ComponentImplementation` only for widgets this
   package does not have. Pass it as `extraComponents`. It closes over
   the registry, not over a global.
4. Replace hand-written message maps with `MitoseSurfacePlan` when the
   ids came from a WalkThrough. Otherwise keep the maps. Either way,
   `cellId` is a literal.
5. Do not point the old component at the A2UI data model and also at
   the cell. Pick the cell. Add `CellDataModelAdapter` only for the
   pointers the rest of the surface must read.

## Before

A private counter component carrying its own rule:

```dart
final counter = Cell.state<int>(initial: 0);
final counterComponent = ComponentImplementation(
  name: 'Counter',
  schema: Schema.object(),
  builder: (context, node, props, buildChild) {
    // The rule lived inside the widget.
    return FilledButton(
      onPressed: () => counter.update(counter.cell.value! + 1),
      child: Text('${counter.cell.value}'),
    );
  },
);
```

## After

See the README quickstart: the cell registers under `counter`, an
ingress registers under `commands`, the surface uses `CellValue` and
`CellButton`, and the observer — outside every component — is the rule.
Differences:

1. The button no longer increments; it emits `increment` into
   `commands`.
2. The display is a catalog component, not a closure.
3. The observer lives in the host, labeled as the business rule.
4. The id `counter` is a WalkThrough name, and `cellId` is a literal.
5. If the surface data model must mirror a cell, the host adds a
   `CellDataModelAdapter` binding — the component still never writes
   the model.
