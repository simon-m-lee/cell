# cell_flutter_migration

Migration codemods for the `cell_flutter` 1.2.0 → 2.0.0 upgrade.

## What it migrates

| Rule ID | Change | Migration guide section |
|---|---|---|
| `devtools_barrel_import` | adds `import 'package:cell_flutter/devtools.dart';` when a file uses DevTools symbols through the main barrel | §2.1 |
| `record_error_pulses` | rewrites `recorder.pulses.where((p) => p.type == 'error')` into `recorder.recordErrorPulses()` | §5.2 |

## Usage

```bash
# Review a diff (does NOT modify files):
dart run cell_flutter_migration:migrate lib test

# Apply after review:
dart run cell_flutter_migration:migrate --apply lib test
```

Both transforms are idempotent: running them twice equals running them
once. Fixture coverage lives in `test/fixtures/` and is asserted by
`test/migration_test.dart` (the ≥90% mechanical-case gate).

## dart fix

`lib/fix_data.yaml` is shipped for `dart fix` compatibility. The 2.0
breaking surface contains **no rename-type changes** (see the audit in
`cell_flutter`'s `doc/rfc/migration-matrix.md`): the two breaks are an
import-site change and a call restructuring, which dart fix's change
kinds cannot express usage-gated. The standalone script above covers
them; future rename-type breaks should be added as `transforms` in
`fix_data.yaml`.

## Manual intervention (the documented ≤10%)

- Files that already import `devtools.dart` and mix both import styles by
  hand: review the diff; the codemod is a no-op there by design.
- `recordErrorPulses` rewrites only the canonical
  `.where((p) => p.type == 'error')` shape; renamed lambda parameters
  and helper-wrapped filters (`bool _isError(p)`) are left for manual
  review (the rewritten call sites remain compilable either way).
