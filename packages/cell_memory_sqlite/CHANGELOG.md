## 0.1.1

- Longer pubspec description and a walk-through Flutter example
  (example/) for the full 160-point pub.dev score.

# Changelog

## 0.1.0 - The SQLite backend

First release of **cell_memory_sqlite**: the `SqliteMemoryStore` —
a Flutter-only SQLite backend for `cell_memory` built on `sqflite`.

### Added

- `SqliteMemoryStore.open(path:)` with `user_version = 1` migrations;
  opening any other `user_version` throws `MemoryCorrupt`.
- The full `MemoryStore` contract: `read`, `write` (compare-and-swap
  inside one `BEGIN IMMEDIATE` transaction, including the generation
  guard), `remove`, `list`, `close`.
- One store per path per process; a second open of a live path throws
  `StateError`, and a second `close` throws `StateError` — matching the
  shipped `cell_memory` stores.
- The envelope round-trips through the SQLite columns unchanged, so a
  `MemoryEnvelope` written here equals the one `FileMemoryStore`
  round-trips for the same fixture.
- Id grammar is the shared `MemoryIdGrammar` (including the Windows
  reserved-name rejection the file store applies).

### Not in this release

- `package:sqlite3` and a pure-Dart VM store — a later
  `cell_memory_sqlite3`.
- SQLCipher, history tables, multi-isolate writers, Firestore.
