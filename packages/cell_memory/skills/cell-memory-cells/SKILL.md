---
name: cell-memory-cells
description: >-
  Persist the latest value of a reactive cell durably with
  package:cell_memory — MemoryCell, remember, MemoryWritePolicy,
  MemoryStore, and the FileMemoryStore. Use when a requirement says
  remember the last settings across restarts, persist a counter, or follow
  a domain cell and save its accepted pulses.
---

# Durable memory cells — package:cell_memory (Mitosis Memory layer)

## Workflow

1. Pick an entry point from the table below.
2. Pair it with a `MemoryStore` backend — in-memory for tests,
   `FileMemoryStore.directory(root)` / `FileMemoryStore.file(file)` for
   `dart:io` hosts (import `cell_memory_io.dart`).
3. Let the graph drive writes: mutations go through `apply` and the
   `TestCell` gate like every other cell.
4. Give the UI a read-only handle (`.unmodifiable` or a load-only
   deputy), never the mutable cell.

## Entry points

| BRD sentence | First choice | Do NOT |
|---|---|---|
| "remember the last settings across restarts" | `remember` | hand-rolled file reads |
| "persist a counter / last-known value" | `MemoryCell.open` + `save()` | `Cell.state` alone |
| "follow a domain cell and persist its accepted pulses" | `remember(domain, ...)` | `Cell.observe` + manual file writes |
| "replay history without writing it back" | `MemoryWritePolicy.replay` + `loadOnOpen: false` | a hand-rolled "replay" flag |
| "UI gets a read-only handle" | `.unmodifiable` | the mutable cell |
| "only loading is allowed" | `.deputy(testRule: MemoryCell.allow({MemoryAction.load}))` | the mutable cell |

## Hard rules

- A `MemoryCell` retains the latest value; the ledger retains causality.
  Never expect a memory cell to replay history.
- `remember` persists an accepted domain pulse with `save()` after the
  memory cell's `TestCell` accepts it and the payload validates. Pass
  `skipSaveOnUpdate: true` to leave the write to `MemoryWritePolicy`.
- Never hold collections in a memory cell — that is `cell_tissue`.
- Writes are compare-and-swap on revision; a stale writer loses, so
  always read-then-write through the cell, not the store.
- The core library is pure Dart and web-safe. Only `cell_memory_io.dart`
  pulls `dart:io`; keep web builds importing the core library.

## Minimal example

```dart
import 'package:cell_memory/cell_memory.dart';

Future<void> main() async {
  final store = InMemoryMemoryStore();
  final memory = await MemoryCell.open<int>(
    id: 'counter',
    store: store,
    codec: JsonMemoryCodec<int>.identity(),
    initial: 0,
  );
  print(memory.value); // 0 — loaded or initial

  await memory.save();  // one compare-and-swap write
  await memory.close(); // flush once; release the cell
  await store.close();
}
```

## References

- `lib/src/memory_cell.dart` — `MemoryCell` and its live signature.
- `lib/cell_memory_io.dart` — the single-symbol `FileMemoryStore` export.
