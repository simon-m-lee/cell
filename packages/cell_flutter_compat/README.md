# cell_flutter_compat

**Temporary bridge for the `cell_flutter` 1.x → 2.0 migration — not a
long-term solution.**

In `cell_flutter` 2.0.0 the DevTools symbols (`CellRegistry`,
`CellRegistryEntry`, `CellPulseRecord`, `CellInspectorOverlay`) were
removed from the main `package:cell_flutter/cell_flutter.dart` barrel.

```dart
// 1.x import shape, restored by this shim:
import 'package:cell_flutter_compat/cell_flutter_compat.dart';
```

The shim is a pure re-export of

- `package:cell_flutter/cell_flutter.dart`, and
- `package:cell_flutter/devtools.dart`

so every 1.x name resolves exactly as before — same declarations, no
runtime behavior, no double registration. The library itself is marked
`@Deprecated`: importing it produces a deprecation warning, which is
deliberate.

## Migrate away

```dart
import 'package:cell_flutter/cell_flutter.dart';
import 'package:cell_flutter/devtools.dart'; // only if you use DevTools
```

`cell_flutter_lints` 1.2 ships the `cell_compat_dual_import` rule, which
warns when the shim and the core barrel are imported in the same file.

## Lifecycle

- Published alongside `cell_flutter` 2.0.0-beta.1 (and refreshed per
  beta).
- Not covered by the API-freeze guarantee; it exists only for the
  migration window and will be archived once 2.0 adoption completes.
