# pana baseline — cell_flutter_a2ui

Captured 2026-12-01 on the Phase 4 branch, before the 0.1.0 tag.

## Current score

**Not measurable yet.** `pana --no-warning .` aborts during the
repository check: the `repository:` URL
(`https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_a2ui`)
404s because this branch is not pushed to GitHub, and pana crashes with
`LateInitializationError` in `checkRepository`. Re-run pana after the
release commit is pushed.

## Deductions expected once pana runs

| Category (max) | Current deduction | Why |
|---|---|---|
| Follow Dart file conventions (30) | none expected | Description is 116 characters (60–180), `LICENSE` (MIT text, matching the mitosis packages) and `CHANGELOG.md` present |
| Provide documentation (20) | none expected | All public members have dartdoc; `example/` has `pubspec.yaml` + `lib/main.dart` |
| Platform support (20) | none expected | No `dart:io` under `lib/` |
| Pass static analysis (50) | none expected | `flutter analyze --fatal-infos` is clean |
| Support up-to-date dependencies (40) | **expected deductions** | `a2ui_core` pinned at 0.8.0 while 0.9.0 is latest, and `a2ui_flutter` at 0.4.0 while 0.5.0 is latest. The 0.9/0.5 line requires Dart >= 3.13 / Flutter >= 3.47; the local toolchain is Dart 3.11.5 / Flutter 3.41.9. See "Lift gate" below. |

On release day the "Current score" line must read **160** for the tag
checklist to pass.

## `flutter pub outdated` (T0)

- `a2ui_core`: 0.8.0, latest 0.9.0 (not resolvable on Dart 3.11).
- `a2ui_flutter`: 0.4.0, latest 0.5.0 (not resolvable on Flutter 3.41).
- `cell`: 3.1.0 local override; latest on pub.dev is 3.0.0.
- `cell_flutter`: 2.0.0 local override; latest on pub.dev is 1.2.0.
- `cell_tissue`: 3.0.1 local override; latest on pub.dev is 3.0.0.
- Transitives: several patch-level updates are newer than resolved
  (clock, meta, flutter_hooks, matcher, ...), constrained by Flutter.

## `dart pub publish --dry-run` (T0)

**Rejected**: "Non-dev dependencies are overridden in pubspec.yaml.
... your package is missing some requirements and can't be published
yet." pub does not allow `dependency_overrides` over non-dev
dependencies in a published pubspec.

## Publish blockers (all must clear before the tag)

1. **Dependencies must be on pub.dev.** `cell` 3.1.0, `cell_flutter`
   2.0.0, and `cell_tissue` 3.0.1 exist only in this monorepo today.
   Once they are published, delete the local-path
   `dependency_overrides` from the pubspec; local development can move
   them to `pubspec_overrides.yaml` if needed.
2. **Repository URL must resolve.** Push the release commit so the
   `repository:` tree URL stops 404ing (also unblocks pana).
3. **Lift gate.** To reach 160, the toolchain must be at least Dart
   3.13 / Flutter 3.47 so the pubspec can move to `a2ui_core ^0.9.0` /
   `a2ui_flutter ^0.5.0` (the plan's original pins) and re-run all
   suites. Until then the dependency category is capped below its
   maximum and the checklist row stays unchecked.
4. **Human dry run.** After 1–3 clear, a person repeats the name check
   (`https://pub.dev/api/packages/cell_flutter_a2ui` returned 404 at
   T0), runs the release job once by hand dispatch, checks
   `doc/release/0.1.0-checklist.md`, tags `v0.1.0`, and only then runs
   `dart pub publish`.
