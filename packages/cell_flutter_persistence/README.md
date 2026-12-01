# cell_flutter_persistence

Persistence adapters for [`cell_flutter`](https://pub.dev/packages/cell_flutter):
durable state backed by SharedPreferences or custom backends.

## What it provides

- `CellPersistenceAdapter<T>` — the adapter contract (read / write / remove).
- `SharedPreferencesAdapter<T>` — SharedPreferences-backed adapter with
  primitive and JSON codecs (`SharedPreferencesAdapter.string`,
  `.integer`, `.json`, …).
- `InMemoryAdapter<T>` — deterministic, test-friendly adapter.
- `PersistedCell<T>` / `persistedState` — a restorable state cell that
  hydrates from the adapter on `load()` and writes changes back in
  immediate, debounced, or on-app-pause modes.

## Install

```yaml
dependencies:
  cell: ^3.1.0
  cell_flutter: ^2.0.0
  cell_flutter_persistence: ^1.0.0
```

## Quick start

```dart
import 'package:cell_flutter_persistence/cell_flutter_persistence.dart';

final counter = persistedState<int>(
  restorationId: 'counter',
  initial: 0,
  adapter: SharedPreferencesAdapter.integer(prefs),
);

// In initState:
CellRestorationScope.maybeOf(context)?.register(counter.cell);
counter.load(); // async; the cell updates when the read completes.

// Everywhere else:
counter.cell.value = 5; // restored + persisted (per writeMode)
```

`WriteMode.immediate` writes every change; `WriteMode.debounced` (default,
1s) writes after a quiet period and coalesces bursts;
`WriteMode.onAppPause` writes when `handleAppPaused` is called from a
`WidgetsBindingObserver`.

See `test/` for the full contract coverage and the package
[CHANGELOG.md](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_persistence/CHANGELOG.md)
for release history.

## Encryption adapter path (documentation)

`PersistedCell` does not ship an encrypted adapter — encryption-at-rest
belongs inside the adapter, not in the persistence machinery. The contract
an encrypted adapter must satisfy:

- Implement `CellPersistenceAdapter.read()` / `write()` for one
  `String?`-typed cell payload.
- `PersistedCell.load()` must stay **never-throw**: a failing (or locked)
  key store returns `false` and leaves the cell untouched.
- `persistNow()` surfaces adapter errors to the caller.
- Key management (biometric unlock, hardware keystore, KMS) is the
  adapter's responsibility; `PersistedCell` only sees plaintext payloads.

```dart
class EncryptedAdapter implements CellPersistenceAdapter {
  EncryptedAdapter(this._encrypt, this._decrypt);
  final String Function(String plain) _encrypt;
  final String Function(String cipher) _decrypt;

  @override
  Future<String?> read() async { /* cipher → plain, null on failure */ }

  @override
  Future<void> write(String payload) async { /* plain → cipher */ }
}
```

Implementations are expected to bring their own encryption package
(`cryptography`, platform channels, …); this package deliberately adds no
crypto dependency.
