# Post-Release Notes — cell_flutter 2.0.0

(Phase 3 deliverable 3.5. Publication itself is a maintainer action;
everything here is prepared and waiting on the publish sequence in
`doc/RELEASE-POLICY.md`.)

## 1.x branch archive and security policy

- The `1.x` branch is to be cut from the last 1.x commit (`1.2.0`).
- Policy: security fixes only; no new features; dependency bumps only
  when required by a security fix. The branch must remain buildable.
- A note at the top of the 1.x README points to
  `doc/migration/1.2-to-2.0.md` and the 2.0.0 release.

## 2.1.0 milestone (populated)

- DevTools time-travel editing.
- DevTools screenshots (deferred from the original 1.1.0 roadmap).
- Release-mode DevTools connection verification (documented limitation;
  the in-process registry no-ops in release by design, and the extension
  connects over the VM service in debug mode).
- Official persistence encryption adapter (the path is documented in
  `cell_flutter_persistence` 1.0.0).
- `go_router` bound widening beyond 18.x once the toolchain reaches Dart
  3.12.
- Extraction of the test surface into `cell_flutter_test` (packaging-only
  change deferred from 2.0).
- Egress-handle pooling (deferred from beta.1 deliverable 1.7 with the
  plan's own fallback rationale).

## 2.0.x maintenance line

Bug fixes only. The release branch is `2.0.x`; `master` opens the 2.1.0
development line after the stable tag.

## Migration retrospective (template; to be filled two weeks after stable)

- Codemod usage: how many migrations applied `cell_flutter_migration`.
- Compat shim usage: how many consumers still import
  `cell_flutter_compat` at +2 weeks.
- Most-consulted migration guide sections (per issue/forum traffic).
- Top three reported migration problems and their fixes.
- Release checklist lessons: which gates caught real issues, which were
  noise, and what to automate next cycle (candidates: API-surface diff in
  CI, codemod idempotency in CI, publish-sequence rehearsal via
  `dart pub publish --dry-run`).

## Release checklist (template for the next major)

- [ ] All RFCs accepted; migration matrix row-count cross-checked.
- [ ] beta.1: breaking changes landed with updated test expectations.
- [ ] beta.2: feature freeze declared; quality gates green.
- [ ] API surface snapshot committed; freeze check active.
- [ ] Migration guide covers every matrix row; fixtures validate it.
- [ ] Full CI matrix: analysis, coverage ≥95%, benchmarks within
      per-scenario budgets, fuzz, leak, golden regeneration.
- [ ] Dependency audit: no prerelease pins, licenses compatible, no
      known critical CVEs.
- [ ] Release sequence rehearsed (`--dry-run`); sequence executed by one
      person, in `doc/RELEASE-POLICY.md` order.
- [ ] GitHub release + "What's new" post linked from the README.
- [ ] 1.x branch archived with the security policy; 2.1.0 milestone
      populated.
