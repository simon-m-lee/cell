---
name: cell-memory-sqlite-store
description: >-
  Use the SQLite MemoryStore for package:cell_memory — SqliteMemoryStore
  opening, single-owner rule, migrations, and corruption handling. Use when
  a requirement says persist memory cells to a local SQLite database or
  migrate an existing store.
---

# SQLite store — package:cell_memory_sqlite

## Workflow

1. `await SqliteMemoryStore.open(path: ...)` — opens or creates the
   database, runs the `user_version` migration, and returns the store.
2. Hand the store to `MemoryCell.open` / `remember` like any
   `MemoryStore`.
3. Close the store with the owner's lifecycle; the registry enforces one
   live owner per path.

## Hard rules

- One open store per path — a second `open` for the same path throws
  `StateError`; `sqflite` caches connections per path anyway.
- Migration table: `user_version` 0 creates the table + index in one
  transaction and sets version 1; 1 is a no-op; anything else throws
  `MemoryCorrupt` — **never `ALTER`** an unknown version.
- Store corruption surfaces as `MemoryCorrupt`; never attempt an ad-hoc
  repair in application code.
- This package is Flutter-only (`sqflite`); do not import it from pure
  Dart code.

## Minimal example

```dart
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';

final store = await SqliteMemoryStore.open(path: 'data/memory.db');
final memory = await MemoryCell.open<int>(
  id: 'counters/orders',
  store: store,
  codec: JsonMemoryCodec<int>.identity(),
  initial: 0,
);
```

## References

- `lib/src/sqlite_store.dart` — the open/migrate/close contract.
