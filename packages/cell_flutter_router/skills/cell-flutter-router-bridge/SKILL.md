---
name: cell-flutter-router-bridge
description: >-
  Bridge go_router and cell_flutter with package:cell_flutter_router —
  CellRouterScope, CellRouterState, and the useCellRouter hook. Use when a
  requirement mentions routes, navigation, deep links, or reading the
  current route reactively in widgets.
---

# go_router bridge — package:cell_flutter_router

## Workflow

1. Build a `GoRouter` and a `ValueCell<CellRouterState>` that mirrors it.
2. Wrap the app in `CellRouterScope(router: router, stateCell: stateCell,
   child: ...)` — `useCellRouter` throws without it.
3. Read route state reactively with `useCellRouter()` (or
   `CellRouterScope.maybeOf(context)` for non-hook widgets).
4. Navigate through the returned `CellRouterController` — its `go` /
   `push` / `replace` / `pop` delegate one-to-one to the `GoRouter`.

## Hard rules

- One scope at the app root; nested scopes are not a supported pattern.
- The `stateCell` must be the single mirror of the router — do not
  maintain a second source of truth for the current route.
- Never call `GoRouter` methods directly in widgets when the controller
  is available; the controller is the reactive seam.

## Minimal example

```dart
import 'package:cell_flutter_router/hooks.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

class RouterButton extends HookWidget {
  const RouterButton({super.key});

  @override
  Widget build(BuildContext context) {
    final router = useCellRouter();
    return Column(children: [
      Text('at: ${router.state.location}'),
      TextButton(
        onPressed: () => router.go('/settings'),
        child: const Text('go to settings'),
      ),
    ]);
  }
}
```

## References

- `lib/src/cell_router_scope.dart` — the scope and controller.
- `lib/src/cell_router_state.dart` — the route-state mirror.
- `lib/hooks.dart` — the `useCellRouter` hook.
