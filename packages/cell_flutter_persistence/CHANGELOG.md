## 1.0.0

API freeze. The 0.1.1 surface ships unchanged as 1.0.0.

- Dependency floors raised for the cell_flutter 2.0.0-beta line:
  `cell: ^3.1.0` and `cell_flutter: ^2.0.0-0`.
- **Encryption adapter path documented** (the Phase 2.4b gap): the
  README now describes how to implement a `CellPersistenceAdapter`
  backed by an encrypted store. The contract to satisfy is
  `read()`/`write()` plus `load()`-never-throws; encryption-at-rest
  belongs inside the adapter, not in `PersistedCell`. No new crypto code
  ships in 1.0.0 — implementers bring their own key management.

### Migration from 0.1.1

No code changes. Consumers must resolve `cell_flutter: ^2.0.0-0`.

# Changelog

## 0.1.1

pub.dev scoring pass — no public API changes.

- **Example** — added `example/` with a runnable `lib/main.dart`
  (in-memory persisted counter), so pub.dev's "package has an example"
  check passes.

## 0.1.0

- Initial release: CellPersistenceAdapter interface, SharedPreferencesAdapter
  (primitive + JSON codecs), InMemoryAdapter, and PersistedCell / persistedState
  with immediate / debounced / onAppPause write modes.
