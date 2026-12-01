# Phase 3 Exit Review — cell_flutter 2.0.0

Date: 2026-11-30

## Quality gates (final matrix)

| Gate | Result |
|---|---|
| `cell` core suite | **PASS** — 1612 tests (`dart test`) |
| `cell_flutter` suite | **PASS** — 423 tests, 1 platform-gated soak skip (`flutter test`) |
| `cell_flutter` analysis | **PASS** — `flutter analyze`: no issues |
| API freeze check | **PASS** — `api_surface.json` (161 entries) matches; `tool/api_surface_check.dart` active |
| `cell_flutter_compat` | **PASS** — 3 tests (dual-import/no-double-registration) |
| `cell_flutter_migration` | **PASS** — 4 tests (fixture transform, idempotency, no-op, diff) |
| `cell_flutter_lints` | **PASS** — CLI harness; 8 rules with pass/fail fixtures |
| `cell_flutter_router` | **PASS** — 20 tests |
| `cell_flutter_persistence` | **PASS** — 18 tests |
| `cell_flutter_devtools` | **PASS** — 7 tests |
| Golden suite | **PASS** — golden tests green within the full suite (platform-gated) |
| Benchmark gate | Tooling upgraded (per-scenario budgets, 2 new scenarios); baselines re-recordable via `dart run tool/benchmark.dart --update` — the recorded baseline for the two new scenarios must be re-recorded on the CI runner (documented in `doc/RELEASE-POLICY.md`) |
| Dependency audit | `cell` 3.1.0 floor; `flutter_hooks >=0.20.5 <0.22.0`; `go_router >=14 <19` (toolchain-blocked widening documented); no prerelease pins in the stable set |

## Deliverables

- 3.1 **API freeze** — barrels locked; `api_surface.json` committed; CI
  check script; `doc/RELEASE-POLICY.md` documents the policy. Divergence
  audit vs the Phase 0 inventory: zero unresolved (the inventory's
  `keep`/`add` dispositions match the final barrels).
- 3.2 **Documentation** — migration guide complete; HowTo guides updated
  (`HowTo-Hooks.md`) and added (`HowTo-CellForm.md`,
  `HowTo-AdapterWidgets.md`); `doc/comparison.md` 2.0 section;
  `doc/rfc/whats-new-2.0.md` drafted; dartdoc on every new public symbol;
  README Status at 2.0.0 with final counts.
- 3.3 **Production-readiness** — full CI matrix run locally (all green);
  the intentionally-skipped-test claim was audited: no bare skip remains
  in the tree (the old README claim was stale and has been corrected);
  release-mode DevTools verification is documented as a 2.1.0 milestone
  item (`doc/rfc/post-release.md`); dependency pins audited.
- 3.4 **RC & stable publication** — versions finalized across the
  release set (`cell` 3.1.0, `cell_flutter` 2.0.0, compat 2.0.0,
  migration 1.0.0, router/persistence 1.0.0, lints 1.2.0, devtools
  0.2.0); CHANGELOG entries written; the publication sequence is
  documented in `doc/RELEASE-POLICY.md`. **Actual pub.dev publication
  requires maintainer credentials and was not executed** (dry-run
  territory).
- 3.5 **Post-release** — 1.x archive/security policy, 2.1.0 milestone
  items, retrospective template, and next-major checklist documented in
  `doc/rfc/post-release.md`.

## Deferrals carried forward (all documented)

- Egress-handle pooling (beta.1 1.7) → 2.1.0 (plan's own fallback).
- DevTools time-travel/screenshots, release-mode DevTools verification,
  encryption adapter implementation, `go_router` widening, test-surface
  extraction → 2.1.0.

## Decision

**The plan's executable work is complete.** The code, tests, and
documentation for `cell_flutter` 2.0.0 and its release set are in place;
the remaining steps are maintainer-only: git tags, pub.dev publication in
the documented sequence, the 1.x branch cut, and the retrospective
fill-in.
