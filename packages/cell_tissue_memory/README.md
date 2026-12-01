# cell_tissue_memory

Durable Tissue persistence for the Cell framework.

`MemoryTissue` links a governed reactive collection (`TissueList`,
`TissueSet`, `TissueQueue`) or scalar (`TissueValue`, `TissueMap`) to a
`MemoryStore` with entity-aware hydration and optimistic concurrency.
Every wrapper implements `MemoryCell`, so it can be passed anywhere a
memory cell is expected; the wrapper exposes no handle back to either
concrete tissue class.

## Quickstart

```dart
import 'package:cell_tissue_memory/cell_tissue_memory.dart';

final store = InMemoryMemoryStore();
final source = TissueList.of(<int>[0]);

final tissue = await MemoryTissue.openList<int>(
  source,
  record: MemoryRecord<List<int>>(
    id: 'tasks',
    store: store,
    codec: JsonListMemoryCodec<int>(),
  ),
);

// The tissue you passed in is the same governed collection; a stored
// restored it on open, and governed mutations persist per the
// MemoryStrategy.
await tissue.close();
```

## What it adds on top of cell_memory

- `MemoryTissue.open` / `openList` / `openSet` / `openQueue` — hydrate a
  collection from a `MemoryRecord`.
- `MemoryTissueValue` and `MemoryTissueMap` — the scalar and keyed
  counterparts.
- `remember` / `rememberList` / ... — open and attach in one call, so
  governed mutations persist automatically.

## See also

- `packages/cell_memory` — the `MemoryStore` / `MemoryCell` runtime.
- `packages/cell_tissue` — the governed collections.
- `guide/` — the package HowTo and worked examples.

## License

MIT OR Apache-2.0. See [LICENSE](LICENSE).
