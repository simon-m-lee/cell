---
name: cell-flutter-devtools-registration
description: >-
  Register the package:cell_flutter_devtools DevTools extension in a Flutter
  app so the ledger timeline can inspect ApplyReceipt ledgers live. Use when
  wiring DevTools inspection into main(), exposing a receipt source, or
  debugging why the extension tab shows no ledger.
---

# DevTools registration — package:cell_flutter_devtools

## Workflow

1. Add `cell_flutter_devtools` to `dependencies`.
2. Call `registerCellDevTools(receipts: ...)` in `main()` — it is
   `assert`-wrapped, so release builds strip it; calling it
   unconditionally is safe.
3. Return the live `List<ApplyReceipt>` the extension should inspect
   (usually the framework ledger tail).
4. Run the app in debug/profile and open the Cell tab in DevTools.

## Hard rules

- Register exactly once, from `main()`, before `runApp` is not required —
  any point after startup works, but registration must happen before the
  DevTools tab queries the extension.
- `receipts` must read the **live** ledger at call time; returning a
  cached list hides new entries.
- The `rejections` callback is optional — omit it unless the app records
  `CellDevtoolsRejection` rows.

## Minimal example

```dart
import 'package:cell_flutter_devtools/cell_flutter_devtools.dart';

void main() {
  registerCellDevTools(
    receipts: () => ledger.tail.toList(),
  );
  runApp(const MyApp());
}
```

## References

- `registerCellDevTools` doc comment in
  `package:cell_flutter_devtools/src/cell_devtools.dart` — the exact
  signature and the debug/profile-only contract.
