## Mitosis (3.4.0) - cell_flutter 2.0 family release

The **widget layer ships 2.0.0** and the core moves to the **unified
async error-pulse** generation:

- **`cell` `3.1.0`** — `Cell.fromStream` and `Cell.asyncMap` now emit
  `Pulse(type: 'error')` on their failure paths (retained for late
  subscribers), completing the unified error taxonomy with
  `Cell.fromFuture`. Behavior change only; no new public API.
- **`cell_flutter` `2.0.0`** — unified async error propagation reaches
  `CellAsyncBuilder` / `useCellAsync` (`hasError` for all three async
  sources); the hooks layer's two cell-swap caveats are closed
  (`useCellKey` remains the full-reset escape hatch);
  `CellListView.diffed(keyOf:)`; `CellFormController` (multi-cell form
  federation with sync/async validation, dirty tracking, and a
  submission gate); `CellAnimatedBuilder` / `CellStreamBuilder`
  adapters; new test helpers (`expectCellError`, `pumpCellAsync`,
  `recordErrorPulses`, `CellTestHarness.disposeAsync`). The DevTools
  symbols moved out of the main barrel into
  `package:cell_flutter/devtools.dart`.
- **Ecosystem**: `cell_flutter_router` `1.0.0`, `cell_flutter_persistence`
  `1.0.0` (encryption adapter path documented), `cell_flutter_lints`
  `1.2.0` (four new 2.0-pattern rules), `cell_flutter_devtools` `0.2.0`,
  plus the migration pair — `cell_flutter_compat` `2.0.0` (1.x import
  shape shim) and `cell_flutter_migration` `1.0.0` (codemods).
- **Durable-state family joins the package set**: `cell_memory` `1.0.1`
  (`MemoryCell` with in-memory and file `MemoryStore` backends) is
  admitted to the published set together with `cell_memory_firebase`
  `1.0.0` (Firestore-backed store), `cell_memory_sqlite` `0.1.0`
  (SQLite-backed store for Flutter), and `cell_tissue_memory` `0.1.0`
  (durable persistence for `TissueList` / `TissueSet` / `TissueQueue` /
  `TissueValue` / `TissueMap` over a `MemoryStore`). Each ships the
  four-artifact release set (test verification, Agent Skill, regression
  benchmark, CHANGELOG).
- **`cell_skin` `1.1.2`** — dependency floors only (`cell ^3.1.0`); the
  Echo Home example imports the DevTools surface from the 2.0 import
  site.
- **Dependency-floor sweep** — `cell_flow` `1.3.1`, `cell_tissue`
  `3.0.1`, `cell_memory` `1.0.1`, `cell_memory_live_demo` `0.1.1`, and
  `cell_flutter_audit` `0.1.4` raise their `cell` floors to `^3.1.0`
  (and the Flutter-facing floors to the 2.0.0 line); the repository-wide
  version sweep (`tool/check_release_versions.py`) is green.

The re-exported surface of `mitosis` is unchanged; the bump is **MINOR
(3.3.0 → 3.4.0)** — driven by the package set, not by the Mitose
pipeline.

## Mitosis (3.3.0) - cell_skin joins pub.dev

The **network boundary ships**: **`cell_skin` `1.1.0`** is now
published — the first public release of the package. It bundles the
cell-shaped client generation and the PulseObservation migration on one
version against `cell: 3.0.0`: the `Pulse<WireMessage>` wire vocabulary
(frozen at `wire: "1"`), the four-cell membrane (ingress → router →
egress/outbound), the binding table with exposure whitelist, strict
cursors and idempotency stores, `RestAdapter` (REST + SSE) and the MCP
seam, receipt-paired egress and ledger streams, and the cell-shaped
clients (`SkinClient`, `RemoteClient`, `ManifestCell` / `LedgerCell` /
`EgressCell`). Its 15 `guide/HowTo-*.md` guides ship in the dual
audience format with compile-validated snippets. The re-exported surface
of `mitosis` is unchanged, so the bump is **MINOR (3.2.0 → 3.3.0)** —
driven by the package set, not by the Mitose pipeline.
**`cell_memory` stays repository-private for now.**

- **Version sweep:** pins and status claims brought current
  (`mitosis` `3.3.0`, `cell_skin` `1.1.0` published; the pub.dev status
  note now names the actual stable set).

## Mitosis (3.2.0) - PulseObservation family release

The core family moves to the **PulseObservation** generation: **`cell`
`3.0.0`** (breaking: `Pulse.governed` / `Pulse.batch` /
`CollectivePulse.governed` / `Pulse.fromJson` lose `onComplete` /
`onError` / `onProgress`; the sealed `PulseObservation` hierarchy —
`PulseProgress | PulseComplete | PulseError` — arrives on the canonical
`onObservation` channel, with a per-pulse terminal latch, zone-routed
late events, and orthogonal `PulseEphemeralPolicy` invalidation),
**`cell_flow` `1.3.0`** (re-publish against `cell 3.0.0`; no API
change), and **`cell_tissue` `3.0.0`** (breaking: the same legacy
callbacks removed from `TissuePulse.batch` / `CollectiveTissuePulse.governed`;
dependency floors `cell ^3.0.0` and `cell_flow ^1.3.0`). The
re-exported surface of `mitosis` is unchanged, so the bump is
**MINOR (3.1.0 → 3.2.0)** — driven by the package set, not by the Mitose
pipeline.

- **Docs:** `HowTo-Pulse.md` and `HowTo-Instruction.md` were rewritten
  from scratch for the dual audience (human guide + AI coding-agent
  decision tree) against `cell 3.0.0`, with every snippet validated
  against the live API; `doc/migration/pulse-observation.md` carries the
  removal migration.
- **Version sweep:** dependency floors, version pins, and status claims
  across the monorepo were brought current (`cell` `3.0.0`, `cell_flow`
  `1.3.0`, `cell_tissue` `3.0.0`).
- **Benchmark gate note (recorded honestly).** All three PR suites ran.
  The compare gates on this Windows development machine flag the same
  environment-offset keys that flagged in pre-release runs of the same
  code — `cell`'s `asyncMap` spin-loop keys and the marginal
  `receptor.async serialized` key, `cell_flow`'s combine/zip family, and
  `cell_tissue`'s `TissueValue`/`TissueMap` write keys. The affected
  code paths are unchanged by this release (the `cell` settlement
  addition is an O(1) mask check on the observation channel); the
  offsets follow the Windows timer granularity in the benchmark spin
  loops. The repository's rebaseline workflow is the maintainer tool for
  refreshing those baselines.

## Mitosis (3.1.0) - Serialization, Agent Skills & Flutter Audit

> **Package-set and adoption-artifact update — family published
> 2026-11-22.** This entry records the additions since `3.0.0`: two new
> Flutter-family packages, their companion source package, the live
> adoption artifacts, the `cell_flutter` `1.1.0` line, and the Dart-layer
> releases below. Per the
> policy recorded in the `3.0.0` entry, the umbrella version moves with
> the package set and the umbrella-level docs — these are additive
> changes, so the umbrella bump is **MINOR (3.0.0 → 3.1.0)**, applied
> now that the umbrella itself is published.

- **`cell` `2.1.0`** (published 2026-11-22) — Pulse Serialization &
  Reconstruction: the user-facing wire codec (`Pulse.toJson` /
  `Pulse.fromJson`, `encodePulse` / `decodePulse`, strict and lenient
  modes, override sentinels, typed errors), the official package skill
  `skills/cell-core/`, and the `asyncMap` benchmark regression budgets.
- **`cell_flow` `1.2.0`** (published 2026-11-22) — the official package
  skill `skills/cell-flow-operators/` and the generated API-chooser
  matrix shipping inside the skill; no operator API changes.
- **`cell_tissue` `1.2.0`** (published 2026-11-22) — Serialization &
  Reconstruction: the two-mode tissue codec (`encodeTissue` /
  `decodeTissue`, per-shape `fromJson` factories, `toJson` extensions,
  seven override sentinels, resolver contracts, lenient mode), the
  `Container.finalValue` bug fix, and the official package skill
  `skills/cell-tissue-collections/`.
- **Dependency floors**: `cell: ^2.1.0`, `cell_flow: ^1.2.0`,
  `cell_tissue: ^1.2.0` — the umbrella re-exports all three layers, so
  the new pulse/tissue serialization APIs are available through
  `package:mitosis/mitosis.dart`. Consumers install each layer's agent
  skill with `dart run skills@ get <package>`.

- **`cell_flutter_audit` `0.1.0`** — the audit trail UI for the
  `ApplyReceipt` ledger: `AuditTrailView` (receipt timeline with
  rejection cards and collapsible payloads), `AuditTrailController`
  (filter / search / sort / pagination), `AuditEntryTile`,
  `AuditTrailTheme`, `AuditEntry` / `RejectionEvent`, and
  `AuditTrailExporter` (JSON/CSV, file export in `io.dart`). **On
  pub.dev since 2026-11-22.**
- **`cell_flutter_devtools` `0.1.0`** — the Flutter DevTools extension
  provider: `registerCellDevTools` (assert-guarded, tree-shaken from
  release builds) exposes `ext.cell.getLedger`, and the pre-compiled
  extension web app (timeline, filter bar, summary panel, 500ms live
  polling) ships in `extension/devtools/build/`. Its companion source
  package **`cell_flutter_devtools_extension`** (`publish_to: none`)
  carries the UI and the cross-package wire-contract test. **On pub.dev
  since 2026-11-22.**
- **`cell_flutter` `1.1.0`** (published 2026-11-22) — the
  `devtools.dart` entry
  point (DevTools registry and overlay leave the app barrel in 2.0), the
  barrel-doc rewrite from the two code reviews, and the behavior fixes
  (`CellListView.keyed` value refresh, `CellErrorBoundary` dispose,
  `CellInspectorOverlay` fallback, form/restoration docs).
- **Adoption artifacts** — the live
  [Audit Trail demo](https://simon-m-lee.github.io/cell/audit-trail/)
  (`demo/audit_trail`, deployed by `.github/workflows/audit_demo_deploy.yml`),
  the combined Riverpod/BLoC
  [migration guide](packages/cell_flutter/guide/Migrating-From-Riverpod-BLoC.md)
  with three runnable reference apps
  (`packages/cell_flutter/example/migration/`), and the six-package
  [fair comparison page](packages/cell_flutter/doc/comparison.md)
  (Cell vs Riverpod, BLoC, Provider, GetX, Signals, with a decision
  tree).
- **Verification-standard tooling** — the new packages each carry
  `tool/generate_test_verification.py` → `TEST_VERIFICATION.md`
  (audit 42 green, devtools 7 green, extension UI 12 green), a named
  `<package>_example.dart` entry in `example/`, and a `doc/` index (plus
  generated `doc/api/` for the publishable pair).
- **Mitose pipeline** — unchanged; the `mitosis` and Mitose-pipeline
  version lines remain independent (see `3.0.0`).

## Mitosis (3.0.0) - Causal Replay & Flutter Bindings

> **Versioning decoupling + package-set update.** This entry records the
> package additions since `2.2.1`, reverses the version-coupling policy
> introduced in `2.2.0`, and bumps the umbrella to **`3.0.0` (MAJOR)** —
> see the justification below.


- **Why this is a MAJOR release (2.2.1 → 3.0.0).** The umbrella's own
  source is unchanged; the major bump follows SemVer **through the
  dependency surface**. `mitosis` re-exports `package:cell/cell.dart`, so
  every breaking change in `cell` `2.0.0` is a breaking change for
  `mitosis` consumers who use the re-exported symbols:
  `Cell.asyncMap`, `Cell.fromFuture`, `Cell.fromStream`,
  `Cell.debounce`, and `Cell.throttle` now require an `EffectJournal`,
  and code that compiled against `mitosis` `2.2.1` (which resolved
  `cell` `1.1.x`) no longer compiles. A dependency-floor change that
  exposes breaking changes through the package's own public surface is a
  MAJOR bump, even when the umbrella package itself carries no code
  changes. This bump is driven by the package set, **not** by the Mitose
  pipeline — the two version lines remain independent.
- **Umbrella version no longer tracks the Mitose pipeline.** The `mitosis`
  package version and the Mitose pipeline version
  ([`guide/mitose/HowTo-Mitose.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md))
  are now **independent SemVer lines**. Underlying packages are added to,
  removed from, or changed in the umbrella from time to time for reasons
  unrelated to the pipeline (for example, the Flutter family below), and
  pipeline bumps must not force an umbrella bump — or vice versa. The
  umbrella version changes when the umbrella's own contents change:
  packages added or removed, re-export changes, or umbrella-level docs.
  (This supersedes the policy recorded in the `2.2.0` entry below.)
- **`cell` `2.0.0` — Causal Replay.** The core package now ships the
  Causal Replay module: `EffectJournal` recording/replay semantics,
  canonical JSON codecs and SHA-256 fingerprints, identity and purity
  classification, a hash-chained `Ledger` with tamper detection, a
  deterministic `ReplayEngine` (incl. what-if forks and fork
  verification), governance replay (`VersionRegistry`,
  `ContextTranslator`), and the `cell-replay` CLI (`verify`, `diff`,
  `fork`, `visualise`, `inspect`). Breaking change: the async operators
  (`Cell.asyncMap`, `Cell.fromFuture`, `Cell.fromStream`,
  `Cell.debounce`, `Cell.throttle`) now require an `EffectJournal` — and
  because the umbrella re-exports these, this breaking change is what
  makes the umbrella release a MAJOR bump (see above).
  Full details in
  [`packages/cell/CHANGELOG.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell/CHANGELOG.md).
- **Flutter bindings family added** — four new packages, all first
  publishes:
  - [`cell_flutter`](https://pub.dev/packages/cell_flutter) `1.0.0` —
    Flutter widget bindings (`CellBuilder`, `CellSelector`,
    `CellValueBuilder`, `CellListener`, `CellErrorBoundary`), an optional
    `flutter_hooks` layer, and a test surface
    (`package:cell_flutter/testing.dart`).
  - [`cell_flutter_persistence`](https://pub.dev/packages/cell_flutter_persistence)
    `0.1.0` — durable state adapters (`CellPersistenceAdapter`,
    SharedPreferences and in-memory adapters, `PersistedCell`).
  - [`cell_flutter_router`](https://pub.dev/packages/cell_flutter_router)
    `0.1.0` — `go_router` bridge (`CellRouterState`,
    `CellRouterStateMirror`, `CellRouterScope`, `useCellRouter`).
  - [`cell_flutter_lints`](https://pub.dev/packages/cell_flutter_lints)
    `0.1.0` — custom lint rules for the `cell_flutter` anti-patterns.
  - The `packages/mitose_flutter/` package (Flutter Mitose-pipeline
    tooling) is **repository-private** — kept out of version control,
    not on GitHub or pub.dev.
- **Workspace members**: `cell_mind` (cognitive policy) remains
  repository-private work in progress — kept out of version control, not on GitHub or pub.dev; `cell_organ`
  stays workspace-private (`publish_to: none`). Neither is part of the
  published umbrella set.
- **Umbrella dependencies**: `cell: ^2.0.0` (was `^1.1.0`);
  `cell_flow: ^1.1.0` and `cell_tissue: ^1.1.0` (both were `^1.0.0`) so the published graph resolves against the re-released siblings.
- **README**: package inventory now covers the three pillars, the
  Flutter family, and the workspace members; the versioning section
  states the decoupled version policy.
- **Package releases**: ships with `cell` `2.0.0`, `cell_flow` `1.1.0`,
  `cell_tissue` `1.1.0`, `cell_flutter` `1.0.0`,
  `cell_flutter_persistence` `0.1.0`, `cell_flutter_router` `0.1.0`,
  and `cell_flutter_lints` `0.1.0`.

## Mitosis (2.2.1) - Patch Release

- **Package archive hygiene**: the published umbrella archive no longer includes the repository-private `research/` notes directory — `/research/**` is now excluded via `.pubignore`. No public API, dependency, or documentation changes relative to `2.2.0`.
- **Package releases**: ships with `cell` `1.1.0`, `cell_flow` `1.0.0`, and `cell_tissue` `1.0.0` (all stable).

## Mitosis (2.2.0) - Stable Release

- **Umbrella version now tracks the Mitose pipeline**: the umbrella package version matches the Mitose pipeline version — `mitosis` `2.2.0` corresponds to [`guide/mitose/HowTo-Mitose.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md) v2.2. Future MAJOR/MINOR pipeline bumps carry the umbrella version with them.
- **AI-facing API discovery across all three packages** (normative spec: [`packages/cell/CONTRIBUTING-AI-DOC.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell/CONTRIBUTING-AI-DOC.md)): every top public symbol in `cell`, `cell_flow`, and `cell_tissue` now carries a machine-readable `### AI Agent Guide` block in its dartdoc — layer assertion, when to use / when NOT to use (via `{@macro}` anti-pattern templates in each package's `lib/doc/ai_anti_patterns.dart`), a `Live signature:` version pin, sibling disambiguation (`Do NOT confuse with`), a `Guide:` pointer, cross-layer guidance, stability, self-verification steps, and a minimal compilable example. Known operator issues (`Distinct` custom-comparator O(n²), `ExhaustMapLatest` busy-flag race) are stated explicitly in `When NOT to use`.
- **Mitose HowTo guides** ([`guide/mitose/HowTo-Mitose-Cell.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Cell.md), [`guide/mitose/HowTo-Mitose-Flow.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Flow.md), [`guide/mitose/HowTo-Mitose-Tissue.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Tissue.md)): each file now opens with a **Verified against (version pin)** block (`cell 1.1.0`, `cell_flow 1.0.0`, `cell_tissue 1.0.0`) and carries stable `<a id="…">` anchors on every section referenced by the dartdoc `Guide:` pointers, so citations resolve to exact sections on GitHub.
- **Verification infrastructure per package**: `tool/ai_preflight.dart` makes "resolve live signatures" a one-line check — doc-comment pins and HowTo pins vs resolved versions, exits non-zero on drift, and prints a paste-ready Demo provenance block; `tool/generate_ai_examples.dart` + `test/ai_guide_examples_test.dart` compile (`dart analyze`) and execute every doc-comment example in CI; `test/seam_test.dart` ports the Mitose grep seam rules into each package's own suite; `tool/generate_api_chooser.dart` + `test/api_chooser_up_to_date_test.dart` keep the generated `lib/doc/api_chooser.dart` decision matrix drift-free.
- **AI starter surface**: each package README now opens with Install and import → "AI agents start here" → a six-row "If you have a BRD sentence that says…" elevator matrix before the existing content; the three library doc comments carry layer-contract public-surface top tables; curated `example/` files carry fixed AI-facing headers (`What it demonstrates` / `Which BRD sentence picks it`).
- **Feedback loop** ([`guide/LEDGER-AI-Generator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/LEDGER-AI-Generator.md) §7.1): every Failed ledger row must cite the failing operator's `When NOT to use` line ("Did you try this?"), and uncovered gaps are appended to each package's `tool/ai_failure_log.jsonl` via `tool/ai_failure_log.dart` for quarterly review.
- **Guide validation updated for pipeline v2.2**: `tool/check_mitose_guides.dart` no longer requires the removed master generator; it now verifies end-of-file markers on every guide, that the six generators named directly by `HowTo-Mitose.md` exist, that each carries a versioned `*End of <name> vM.m.*` footer, and that Rules 24–26 are present. The umbrella README's guide-script table and repository layout were updated to match.
- **Package releases**: ships with `cell` `1.1.0`, `cell_flow` `1.0.0`, and `cell_tissue` `1.0.0` (all stable).

## Mitosis (1.0.0-rc.14) - Release Candidate

- **Master generator extended with consolidated Mitose rules** ([`guide/Document_AI_MasterGenerator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/Document_AI_MasterGenerator.md)): the master script now carries the rules that previously lived only in the pipeline guide — the **density rule** for WalkThroughs (Rule 25: the fullest, densest form, even in autonomous mode; a summary or condensed table that omits a named ingress or latch transition is invalid), the **small-instructions-and-chain rule** for Demos (Rule 26: one job per instruction, joined with `+`; a single instruction that performs every check is invalid), and consolidated practice rules covering structure (one ingress per BRD feed, deferred feeds in §5.1, a Tissue book per data requirement), `txApply` commits (participants, staged applies, no early returns), failure scenarios and evidence (whole-commit undo, partial-failure compensation, executed-run-only §5.12 rows), findings and parameters, guards, UTF-8 encoding, receives-and-state, and observe-and-test requirements.
- **WalkThrough generator** ([`guide/WalkThrough-AI-Generator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/WalkThrough-AI-Generator.md)): added a **Receives and state rules** section — a guard that decides on a value receives it at construction, an instruction that decides on chain state receives the accumulated guard result, shared instructions declare whether they are stateless, and a guard that reads a book states the missing-value case.
- **Generator hygiene and versioning**: end-of-file markers moved to the true end of `Document_AI_MasterGenerator.md` and `WalkThrough-AI-Generator.md`; the master generator is now v1.1, the WalkThrough generator v1.1, and all other generators carry explicit v1.0 footers (matching the new generator manifest in the master). The master also gains a **precedence rule** (on conflict the individual generator wins) and a **generator manifest** with version pinning; desk-specific wording in the practice rules and `HowTo-Mitose.md` Rule 26 was generalized so the rules apply to any BRD's own shapes.
- **Guide validation script**: new [`tool/check_mitose_guides.dart`](https://github.com/simon-m-lee/cell/blob/master/tool/check_mitose_guides.dart) verifies end-of-file markers, generator version footers against the manifest, referenced guide files, and the presence of Rules 25–26 before a release.

## Mitosis (1.0.0-rc.13) - Release Candidate

- **Docs sync**: The umbrella README and changelog now reflect the video-free `cell` `1.0.0-rc.9` release, and the umbrella's `cell` dependency is aligned to `^1.0.0-rc.9`.
- **Package releases**: Ships with `cell` `1.0.0-rc.9`, `cell_flow` `1.0.0-rc.9`, and `cell_tissue` `1.0.0-rc.9`.

## Mitosis (1.0.0-rc.12) - Release Candidate

- **New worked Mitose sample** — [`example/cafe-coffee-*`](https://github.com/simon-m-lee/cell/tree/master/example): a complete cafe-coffee pipeline run with its BRD, WalkThrough, Demo, `<stem>-test.dart`, ARCHITECTURE, FEATURES, LEDGER, and COMPREHENSION documents, following the full Mitose 2.0 path.
- **Release tooling** — [`tool/release-publish.sh`](https://github.com/simon-m-lee/cell/blob/master/tool/release-publish.sh) now accepts member packages as positional arguments (`tool/release-publish.sh packages/cell_flow packages/cell_tissue`) so a partially completed release can be resumed; the umbrella is always published last.
- **Docs** — aligned the CHANGELOG heading convention across the umbrella and member packages, and regenerated the `doc/api` API reference for `mitosis`, `cell`, `cell_flow`, and `cell_tissue` after fresh `dart doc` runs on each package.
- **Package releases**: ships with `cell` `1.0.0-rc.8` (regenerated API docs), `cell_flow` `1.0.0-rc.9` (dependency alignment, regenerated API docs), and `cell_tissue` `1.0.0-rc.9` (new HowTo-Tissue guides, nucleus KDoc overhaul, regenerated API docs).

## Mitosis (1.0.0-rc.11) - Release Candidate

- **Mitose pipeline upgraded with an autonomous mode** ([`guide/mitose/HowTo-Mitose.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md) §15): the pipeline now has two run modes — the interactive step-by-step mode with one human decision at each gate, and the opt-in autonomous mode in which the user says “Mitose autonomous” once after a filled BRD exists and the agent runs the rest of the pipeline to the end without interruption or further input.
  - Every later gate becomes a recorded automatic decision. Open questions, thresholds, and rule precedence are decided by the agent and tagged `[AI DECIDED — autonomous]`; residual acceptance is recorded as a delegation, never as the user’s own approval.
  - The comprehension check is skipped. The agent ensures a Dart runtime, adds `package:cell`, `package:cell_flow`, and `package:cell_tissue`, implements the WalkThrough in full, and writes and tests a Demo that covers every testable BRD requirement ID before producing the remaining documents.
  - Guardrails: autonomy starts only after the BRD exists, never applies to change mode, never overwrites an existing file, never marks a row Verified without an executed run, and stops and reports instead of asking when a required script or HowTo cannot be read. The final report lists every autonomous decision.
- **Document master generator** ([`guide/Document_AI_MasterGenerator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/Document_AI_MasterGenerator.md)): every Mitose document-generation step now starts at a single master entry point. The agent consults it first, follows its document→generator map to the correct individual generator, and records in the run log that the master script was consulted. This applies in both step-by-step and autonomous mode — a document produced without going through the master script is invalid.
- **README** documents both run modes, the “Mitose autonomous” trigger, and the master-generator rule.
- **Package releases**: ships with `cell` `1.0.0-rc.7` (txApply compensation, public lock access, dual-audience guides), `cell_flow` `1.0.0-rc.8` (AI command instructions relocated to `cell_tissue`), and `cell_tissue` `1.0.0-rc.8` (`TissueMap` upsert, AI command instructions, `Cell.transaction` support).

## Mitosis (1.0.0-rc.10) - Release Candidate

- **Precision Software Engineering** — the coined term for the Mitose pipeline’s contract: a stated design requirement is carried into running behavior, recorded, explicit, bounded, checkable, traceable, and verifiable. Six components, no seventh. Documented in the README.
  - Residual ledger (`LEDGER-AI-Generator.md`) written from `<stem>-test.dart` `BRD` group `LEDGER` lines. Verified requires executed evidence; reading code is not Verified.
  - Comprehension checks and decision log (`COMPREHENSION-AI-Generator.md`) with gates C1–C3. Skipping is allowed and recorded.
  - Change mode (`CHANGE-AI-Generator.md`) for requirement, upgrade, drift, or defect changes. Writes immutable `<stem>-CHANGE-<nnn>.md`.
  - `<stem>-test.dart` is always written with the Demo. Groups align to public APIs and documented contracts. Fail-closed groups (`constraint`, `provenance`, `boundary`) fail the suite without moving a BRD row.
  - Output names drop the `(Cell)` suffix. Executable remains the Cell variant (`Cell` + `Flow` + `Tissue`).
  - Semantic versioning (`MAJOR.MINOR.PATCH`) on every generated file. Name plate carries `Version` and `Supersedes`. Later steps resolve only the latest version.
  - After Demo Assessment, the agent offers three choices for recommendations: as a Change (CHANGE path + version bump), in place (no version bump, no CHANGE file), or skip.
  - Blocked-row mitigation plan in the ledger (sequenced steps, evidence that moves the row, owner).
  - `Cell.txApply` on Tissue is the only atomic commit. `Cell.transaction` is deferred.
  - Length caps removed from generators. Documents open with a short summary when useful.
- **Layer HowTos** updated for the 2.0 seam (instruction decides, chain assembles, observer glues) and for `Cell.txApply` on Tissue.
- **Sample BRDs** remain in `example/BRD/`; worked pipeline samples (pantry-bridge, saltline-scramble, tide-warden) demonstrate the full 2.0 path including ledger and comprehension.
- **Package releases**: ships with `cell` `1.0.0-rc.6`, `cell_flow` `1.0.0-rc.7`, `cell_tissue` `1.0.0-rc.7`.

## Mitosis (1.0.0-rc.9) - Release Candidate

- **New Mitose pipeline in [`guide/`](https://github.com/simon-m-lee/cell/tree/master/guide)** — an AI-executable orchestration script set that turns a business requirement into a Cell + Flow + Tissue solution and its project documents:
  - [`HowTo-Mitose.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md) — the orchestration script: BRD gate → WalkThrough → Demo → WalkThrough assessment → ARCHITECTURE/FEATURES, with one human decision at each gate.
  - [`HowTo-Mitose-Cell.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Cell.md), [`HowTo-Mitose-Flow.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Flow.md), and [`HowTo-Mitose-Tissue.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Tissue.md) — layer placement guides for the Cell, Flow, and Tissue layers.
  - [`BRD-AI-Interview.md`](https://github.com/simon-m-lee/cell/blob/master/guide/BRD-AI-Interview.md) and [`Business_Requirements_Document.md`](https://github.com/simon-m-lee/cell/blob/master/guide/Business_Requirements_Document.md) — guided interview script and offline template for the required BRD.
  - [`WalkThrough-AI-Generator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/WalkThrough-AI-Generator.md), [`ARCHITECTURE-AI-Generator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/ARCHITECTURE-AI-Generator.md), and [`FEATURES-AI-Generator.md`](https://github.com/simon-m-lee/cell/blob/master/guide/FEATURES-AI-Generator.md) — document generators for the WalkThrough, ARCHITECTURE, and FEATURES documents.
- **New BRD samples** in [`example/BRD/`](https://github.com/simon-m-lee/cell/tree/master/example/BRD) — ready-made BRDs across industries (airport baggage handling, assembly-line downtime, freight rail intermodal, hospital ED capacity/flow) for learning the BRD format or running the Mitose pipeline right away — plus `*-BRD.md` companions for the existing `(Cell)` demos.
- **Packaging**: the new `guide/` directory is tracked in the repository and remains excluded from the published pub.dev archive via `.pubignore`.
- **README & onboarding**: documented the Mitose pipeline (with a copy-paste starter prompt) and the new `guide/` and BRD sample layout, and added [`AGENTS.md`](https://github.com/simon-m-lee/cell/blob/master/AGENTS.md) so agentic tools auto-discover the Mitose trigger.
- **Package releases**: this umbrella release ships together with `cell` `1.0.0-rc.6` (widened `Pulse.type`), `cell_flow` `1.0.0-rc.7` (Mitose pipeline docs), and `cell_tissue` `1.0.0-rc.7` (unified `TissueEvent` classification).

## Mitosis (1.0.0-rc.8) - Release Candidate

- **Removed the internal `/guide/` directory** from the repository and the published package. The guides are internal and are no longer tracked in the repo or shipped in the pub.dev archive.

## Mitosis (1.0.0-rc.7) - Release Candidate

- **Fixed dartdoc generation** for pub.dev scoring: the `Walkthroughs` category now references `DEMO_GUIDE-Mitosis.md` with the correct filename case, so `dart doc` succeeds on case-sensitive filesystems.
- **Removed** `example/grid-demand-response(Cell)-Day1.md`.
- **Docs**: regenerated the API docs and synced guides.

## Mitosis (1.0.0-rc.6) - Release Candidate

- **New `(Cell)` demo set** in [`example/`](<https://github.com/simon-m-lee/cell/tree/master/example>) — the instruction-side counterparts of the `cell_tissue` demos:
  - [`grid-demand-response(Cell)-Demo.dart`](<https://github.com/simon-m-lee/cell/blob/master/example/grid-demand-response(Cell)-Demo.dart>) with `GridDecisionInstruction extends FlowInstructionBase`, composed with a stock `MapValue` into a `FlowInstructionChain` and materialised with `toHandle`.
  - [`ride-hail-dispatch(Cell)-Demo.dart`](<https://github.com/simon-m-lee/cell/blob/master/example/ride-hail-dispatch(Cell)-Demo.dart>) with `MatchDecisionInstruction` following the same `AsyncMap`-style template.
  - Each set ships its companion `*-WalkThrough.md`, `*-ARCHITECTURE.md`, and `*-FEATURES.md`.
- **Updated** [`card-auth-pipeline(Cell)-ARCHITECTURE.md`](<https://github.com/simon-m-lee/cell/blob/master/example/card-auth-pipeline(Cell)-ARCHITECTURE.md>) with the dedicated "How the FlowInstructionChain is made" section.
- **New guides:**
  - [`DEMO_GUIDE-Mitosis.md`](<https://github.com/simon-m-lee/cell/blob/master/DEMO_GUIDE-Mitosis.md>) — the Mitosis demo guide (Cell/Flow decision-side learning path) with GitHub cross-references.
- **Docs**: Added umbrella `example/` layout and new guides to the root README.

## Mitosis (1.0.0-rc.5) - Release Candidate

- **Umbrella package**: Published the `mitosis` umbrella package, re-exporting the three public layers — `cell` (core), `cell_flow` (orchestration), and `cell_tissue` (application).
- **Dependencies**: Pinned the umbrella to `cell`, `cell_flow`, and `cell_tissue` `1.0.0-rc.5`.
- **License**: Republished with the canonical MIT and Apache-2.0 license texts.

## 1.0.0

- **Cell Framework Ecosystem Expansion**: Added `cell` and `cell_flow` projects under the `packages/` directory.
- **Release of `cell`**: The core `cell` package is now officially released as the foundation layer of the Cell Framework, featuring the Mitosis production-ready reactive fabric.
- **Introduction of `cell_flow`**: Initial version of `cell_flow` added to the ecosystem.
