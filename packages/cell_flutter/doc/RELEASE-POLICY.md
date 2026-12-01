# Release Policy — cell_flutter

## API freeze (2.0.0 line)

The public surface of `lib/cell_flutter.dart`, `lib/hooks.dart`,
`lib/testing.dart`, and `lib/devtools.dart` is frozen as of
`2.0.0-beta.2` and locked by `2.0.0`:

1. No new public symbol may be added; no public signature may change.
2. Only critical bug fixes that do not alter the public API are accepted.
3. Any change that could alter observable behavior requires a decision
   log entry signed by the release lead (see `doc/rfc/`).
4. Mechanical enforcement: `dart run tool/api_surface_check.dart`
   compares the barrels against the committed `api_surface.json`
   snapshot. A mismatch fails unless the PR carries an explicit
   `breaking-change-approved` decision (release lead + architecture
   lead), which triggers a re-snapshot (`--update`) and a migration
   guide update in the same PR.

The freeze is lifted after the stable tag. The 2.1.0 development line
opens on `master`; 2.0.x maintenance happens on the `2.0.x` release
branch.

## Release sequence (deterministic)

1. `cell` (the core dependency floor first — 3.1.0 for this cycle).
2. `cell_flutter` 2.0.0.
3. `cell_flutter_compat` 2.0.0.
4. `cell_flutter_migration` 1.0.0.
5. `cell_flutter_router` 1.0.0 and `cell_flutter_persistence` 1.0.0.
6. `cell_flutter_lints` 1.2.0.
7. `cell_flutter_devtools` 0.2.0 (+ the extension web app).

Downstream packages declare `cell_flutter: ^2.0.0`; pub.dev resolves
that constraint only after step 2 publishes. Steps 3–7 must not be
reordered.

## Publication

Actual publication to pub.dev is a **maintainer action** requiring
publisher credentials. The repository workflow
(`.github/workflows/cell_flutter_publish.yml`) performs publish
dry-runs; the release lead executes `dart pub publish` for each package
in the sequence above, one package at a time, from a clean checkout of
the release tag.

## RC policy

- `2.0.0-rc.1` is tagged only after the full quality gates pass
  (analysis, coverage, benchmarks, fuzz, leak, golden regeneration,
  dependency audit).
- An `rc.2` is justified **only** by a critical regression (documented
  behavior broken, or data loss). Non-critical bugs ship in 2.0.x.
