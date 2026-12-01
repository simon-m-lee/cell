# cell_memory_sqlite

The **Flutter-only** SQLite backend for `cell_memory`: one
`SqliteMemoryStore` over `sqflite`, with the envelope's compare-and-swap
running inside one SQLite transaction. For a pure-Dart server store, see
the later `cell_memory_sqlite3` — this package does not pretend `sqflite`
opens a database on a CLI host.

## Add it

```bash
flutter pub add cell_memory_sqlite
```

## Use it

Open a path your app computed (for example under the app documents
directory) and pass the store to `cell_memory`:

```dart
import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';

Future<void> boot(String dbPath) async {
  final store = await SqliteMemoryStore.open(path: dbPath);
  final counter = Cell.state<int>(initial: 0);
  final memory = await remember<int>(
    counter.cell,
    id: 'counter',
    store: store,
    codec: JsonMemoryCodec<int>.identity(),
    project: (pulse) => pulse.payload as int? ?? 0,
    initial: 0,
  );
  // mutate counter.cell ... memory.save() persists the latest value
  await memory.save();
  await store.close();
}
```

## Ownership

One store per file: `SqliteMemoryStore.open` owns the connection and
`close` is the only close. A second `open` of a live path, and a second
`close`, throw `StateError` — matching the shipped `cell_memory` stores.
Do not call `openDatabase` on the same path yourself while a store owns
it.

## Compare-and-swap

`write` requires `expectedRevision` and runs the compare and the write
in one `BEGIN IMMEDIATE` transaction. If the stored revision differs,
the write throws `MemoryConflict` — another writer committed — and the
cell keeps its in-memory value, the same rule as the file store. A
stale generation after a remove-and-recreate also conflicts, carrying
the winner's row. A retry of a committed record is a successful no-op;
an envelope numbered anything but `expectedRevision + 1` throws
`MemoryCorrupt`.

## Verified against

- `cell_memory` 1.0.0 (the envelope, the codec, and the `MemoryStore`
  contract)
- `sqflite` 2.4.2+1 (dev: `sqflite_common_ffi` 2.4.0+3,
  `sqlite3_flutter_libs` 0.5.42)
- Flutter 3.41.9, Dart 3.14.1
