---
name: cell-flutter-persistence-adapters
description: >-
  Persist cell_flutter state durably with package:cell_flutter_persistence —
  PersistedCell, SharedPreferencesAdapter, custom CellPersistenceAdapter,
  and WriteMode. Use when a requirement says survive restart, restore last
  value, or persist settings across app launches.
---

# Persistence adapters — package:cell_flutter_persistence

## Workflow

1. Choose an adapter: `SharedPreferencesAdapter.<type>(prefs)` for the
   common case, or implement `CellPersistenceAdapter<T>` for a custom
   backend.
2. Create the cell with `persistedState<T>(restorationId: ...,
   adapter: ..., initial: ...)`; register `counter.cell` with
   `CellRestorationScope.maybeOf(context)?.register(...)` in `initState`.
3. Call `load()` once — it never throws; a failing read returns `false`
   and leaves the current value.
4. Choose a `WriteMode` and call `persistNow()` when you need the write
   now.

## Write cadence

| Mode | Behaviour |
|---|---|
| `WriteMode.immediate` | writes every change |
| `WriteMode.debounced` | default (1 s quiet period); coalesces bursts |
| `WriteMode.onAppPause` | writes when `handleAppPaused` is called — wire it from `WidgetsBindingObserver.didChangeAppLifecycleState` for `AppLifecycleState.paused` |

## Hard rules

- `load()` is async — render the initial value and let the cell update
  when the read completes; never block startup on it.
- `persistNow()` surfaces adapter errors to the caller; `load()` does
  not.
- Never read the adapter directly for the UI value — read the cell.

## Minimal example

```dart
import 'package:cell_flutter_persistence/cell_flutter_persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

final prefs = await SharedPreferences.getInstance();
final counter = persistedState<int>(
  restorationId: 'counter',
  adapter: SharedPreferencesAdapter.integer(prefs),
  initial: 0,
);

// In initState:
CellRestorationScope.maybeOf(context)?.register(counter.cell);
counter.load(); // async; the cell updates when the read completes.

// Everywhere else:
counter.cell.value = 5; // restored + persisted per writeMode
```

## References

- `lib/src/persisted_cell.dart` — `PersistedCell` and `WriteMode`.
- `lib/src/cell_persistence_adapter.dart` — the custom-backend contract.
