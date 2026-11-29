---
name: cell-flutter-devtools-extension-ui
description: >-
  Work on the cell_flutter_devtools extension web app — the DevTools iframe
  that polls ext.cell.getLedger and renders the ledger timeline. Use when
  editing LedgerView, the service ledger client, or the extension manifest
  and connection wiring.
---

# DevTools extension UI — package:cell_flutter_devtools_extension

## Workflow

1. Entry point is `lib/main.dart`: `DevToolsExtension(child: LedgerView(...))`.
2. `ServiceLedgerClient` owns the VM-service `ext.cell.getLedger` call;
   `LedgerView` polls it and renders `LedgerModel` rows.
3. Keep polling concerns in the client/model layer — `LedgerView` stays a
   pure widget over a `fetch` function.
4. Test view logic with a fake `fetch`; never hit the VM service in unit
   tests.

## Hard rules

- The app runs inside DevTools as an iframe — no assumptions about the
  host shell, and no direct `dart:io`.
- Every poll failure must surface as an error state in the view, not a
  silent empty list.
- This package is `publish_to: none`; it is consumed through the parent
  `cell_flutter_devtools` extension, not published on its own.

## Minimal example

```dart
import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

class CellDevToolsExtension extends StatelessWidget {
  const CellDevToolsExtension({super.key});

  @override
  Widget build(BuildContext context) =>
      DevToolsExtension(child: LedgerView(fetch: ServiceLedgerClient().fetch));
}
```

## References

- `lib/src/ledger_client.dart` — the VM-service client contract.
- `lib/src/ledger_model.dart` — the row model the view renders.
