---
name: cell-flutter-lints-rules
description: >-
  Use and extend the package:cell_flutter_lints custom lint rules that guard
  the anti-patterns the cell_flutter docs warn about. Use when setting up
  linting for a cell_flutter app, triaging a lint failure, or adding a new
  rule.
---

# Custom lint rules — package:cell_flutter_lints

## Workflow

1. Add `custom_lint` and `cell_flutter_lints` to `dev_dependencies` and
   enable `custom_lint` as a plugin in `analysis_options.yaml`.
2. Run `dart run custom_lint` to see violations.
3. Match a violation to the rule that owns it, then apply the documented
   fix — the rules exist because the fix is mechanical.

## The four rules

| Rule | Anti-pattern it guards |
|---|---|
| `avoid_cell_creation_in_build` | Creating cells inside `build` — cells must be created in `initState`, a `late final`, or outside the widget |
| `collection_selector_without_equals` | Selecting over a collection cell without an equality policy — every rebuild re-renders |
| `forgotten_cell_dispose` | Subscriptions/controllers that are never disposed |
| `unkeyed_hook_builder` | Hook builders without stable keys, breaking hook identity |

## Hard rules

- Never silence a rule with `// ignore:` without a comment naming the
  specific reason; the rules encode the layer's invariants.
- New rules must ship with an `example/` fixture and an
  `expect_lint` entry — the test suite verifies every fixture is flagged.

## Minimal example

```yaml
# analysis_options.yaml
analyzer:
  plugins:
    - custom_lint
```

```bash
dart run custom_lint
```

## References

- `lib/src/rules/` — the rule implementations.
- `example/` — the lint fixtures the test suite verifies.
