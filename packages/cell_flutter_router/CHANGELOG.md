## 1.0.0

API freeze. The 0.1.1 surface ships unchanged as 1.0.0.

- Dependency floors raised for the cell_flutter 2.0.0-beta line:
  `cell: ^3.1.0` (unified async error pulses) and
  `cell_flutter: ^2.0.0-0`.
- `go_router` bound stays `>=14.0.0 <19.0.0` — the current line. Widening
  beyond 18.x requires Dart 3.12, which is newer than the repository
  toolchain; the CI matrix widens the bound when the toolchain moves.

### Migration from 0.1.1

No code changes: the public surface (`CellRouterState`,
`CellRouterStateMirror`, `CellRouterScope`, `useCellRouter`) is unchanged.
Consumers must resolve `cell_flutter: ^2.0.0-0` (beta.2 or later) or the
1.0.0 constraint will not resolve.

# Changelog

## 0.1.1

pub.dev scoring pass — no public API changes.

- **Example** — added `example/` with a runnable `lib/main.dart`
  (location mirror + go_router navigation), so pub.dev's "package has
  an example" check passes.
- **`go_router` constraint** widened to `'>=14.0.0 <19.0.0'` so the
  latest `18.x` release is supported; the full suite passes against
  `go_router` `18.1.4`.

## 0.1.0

- Initial release: CellRouterState, CellRouterStateMirror,
  CellRouterScope, CellRouterController / useCellRouter, and the
  restorable routerState() factory over go_router.
