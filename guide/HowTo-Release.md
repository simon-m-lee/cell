# HowTo-Release

**The official procedure for a large release-preparation sweep across the
Mitosis monorepo.** Follow this document whenever a package (or several
packages) needs to be prepared for a pub.dev release, and whenever the
package set or a version changes. Every step is checkable, and the first
step of every sweep is running the umbrella version checker.

---

## 1. Release policy — who is in the sweep

| Set | Packages | Treatment |
|---|---|---|
| **The package set** | `cell`, `cell_flow`, `cell_tissue`, `cell_tissue_memory`, `cell_skin`, `cell_memory`, `cell_memory_firebase`, `cell_memory_sqlite`, `cell_flutter`, `cell_flutter_persistence`, `cell_flutter_router`, `cell_flutter_devtools`, `cell_flutter_lints` | Full release preparation: the four-artifact set below, a finalized CHANGELOG, and pub.dev readiness. |
| **Umbrella** | root `mitosis` package | Version cross-checks and its own CHANGELOG/README; no per-package test-verification generator, skill, or benchmark (the root `tool/` and `guide/` are the umbrella's tooling). |
| **Live demos** | `cell_flutter_audit`, `cell_memory_live_demo` | Exempt from the four-artifact set (they demonstrate, they do not ship tooling); still checked by the version cross-check. |
| **Skipped** | `cell_mind`, `cell_ontogeny`, `cell_organ`, `mitose_flutter` | Never part of the sweep. Their directories are not modified, not checked, and not committed by release work. |
| **Companions not published** | `cell_flutter_devtools_extension` (`publish_to: none`) | Version cross-checks only; no pub.dev release. |

The skipped set is the default of the version checker (`DEFAULT_SKIP`). If
the policy changes, change the list in **both** this document and
`tool/check_release_versions.py`, in the same commit.

## 2. The four-artifact set

Every package in the package set carries four release artifacts. When a
new package is added to the set, these four are part of its admission;
when an existing package changes, they must be regenerated or extended.

### 2.1 `tool/generate_test_verification.py` + `TEST_VERIFICATION.md`

- The generator is a **package-local** Python script. The reference
  implementation is `packages/cell_skin/tool/generate_test_verification.py`;
  copy and adapt its header (package name, inventory notes).
- It must discover every `*_test.dart` under `test/`, list file sizes,
  `test(` / `group(` counts, and test names, and write
  `TEST_VERIFICATION.md` at the package root.
- `--run-tests` executes `dart test` and records pass/fail;
  `--coverage` attaches the lcov table when present.
- The generated document starts with
  `**Package:** <name> (v<version>)` — this line is cross-checked by the
  umbrella version checker, so regenerate it after every version bump:
  `python tool/generate_test_verification.py --run-tests`.

### 2.2 `skills/` — the official package skill

- One directory per package, e.g. `skills/cell-core/`, containing
  `SKILL.md` and `references/api_chooser.md` (the generated decision
  matrix). The reference layout is `packages/cell_skin/skills/cell-skin/`.
- The skill carries the install line (`dart run skills@ get <name>`), the
  workflow rules, the BRD elevator matrix, and a pointer to the
  references file. It is versioned with the package.

### 2.3 `benchmark/` — the package's benchmark suite

- Minimum shape (reference: `packages/cell_skin/benchmark/`):
  - `run.dart` — a standalone runner using **only the public API**,
    executed with `dart run benchmark/run.dart` (never `dart test`);
  - `regression-budgets.json` — one budget per measured key with
    `ceilingMicros` and `allowance`. A `null` ceiling means "measure and
    record"; a number means "fail when the median exceeds
    ceiling × allowance". The allowance policy is **2.5 for
    sub-millisecond keys** (scheduler noise dominates micro-op medians)
    and **1.15 (the 15% regression gate) above** — per-key, so one noisy
    shape cannot mask another.
  - Methodology: warmups, then the median of 9 samples per key, with
    per-key budgets so one noisy shape cannot mask another.
- **Flutter-importing packages** (`cell_flutter_persistence`,
  `cell_flutter_router`, `cell_memory_firebase`) cannot compile their
  barrel under the standalone Dart VM. They keep the same `run.dart`
  runner and add a three-line `benchmark/run_test.dart` entry that runs
  it under the Flutter test harness:
  `flutter test benchmark/run_test.dart`.
- **CLI-shaped packages** may budget a real workflow instead of a
  micro-op: `cell_flutter_lints` budgets one `dart run custom_lint` pass
  over its `example/` fixture corpus (1 warmup, median of 3 — CLI
  startup dominates, so fewer samples). When the fixture needs a
  local-path override that pub.dev cannot satisfy, resolve it in the
  example's pubspec, not inside the timed sample.
- The benchmark must measure the package's headline operations
  (round-trips, rejections, batch work, the lint pass), not micro-noise.

### 2.4 `CHANGELOG.md` — finalized for release

- The **first heading with a version must carry the package's current
  pubspec version** — the umbrella checker enforces this and deliberately
  does not auto-fix CHANGELOGs.
- The current entry records what this version adds, changes, fixes, and
  honestly documents known gaps. History below the top heading is never
  rewritten.

## 3. Version cross-check — the first step of every sweep

```bash
# from the repository root
python tool/check_release_versions.py            # report
python tool/check_release_versions.py --fix      # fix structured pins
python tool/check_release_versions.py --report-stray
```

`tool/check_release_versions.py` reads every pubspec (root umbrella plus
`packages/*`) and checks every structured version reference against the
current versions:

| Check | What it verifies |
|---|---|
| pubspec dependency floors | `cell: ^2.1.0` / exact `cell: 2.1.0` on a workspace package must match its current version; ranges must admit it |
| `**Version pin:**` / "The pin is" lines | README and guide pins |
| `Verified against (version pin)` blocks | the Mitose guides and package guides |
| `pinned at `<name>: <version>`` | doc-comment pins in `lib/` and the generated decision matrices |
| `TEST_VERIFICATION.md` headers | `**Package:** <name> (v<version>)` |
| CHANGELOG top heading | must carry the pubspec version (report-only) |
| version badges | `badge/<name>-<version>-` and `badge/Version-<version>` shields |
| package table rows | `| `cell` | `2.2.0` | ... |` in READMEs |

**The rules of the checker:**

1. **Version pins point at the latest version** — a pin naming an old
   version is an error, everywhere, in every document.
2. `--fix` rewrites only structured pins and dependency floors, one line
   at a time. It never touches CHANGELOG history, generated API docs,
   skipped packages, historical release notes, or the root `test/`
   fixture tree.
3. Historical notes ("Umbrella 3.1.0 (MINOR) bumps …", CHANGELOG history)
   are records of what happened and are not changed. If a sweep must
   refer to them, it refers — it does not rewrite.
4. Generated artifacts are regenerated, never hand-edited:
   `lib/doc/api_chooser.dart` and the skill matrix via
   `dart run tool/generate_api_chooser.dart`; API docs via `dart doc .`;
   `TEST_VERIFICATION.md` via its generator.
5. `--report-stray` lists loose old-looking version strings (example
   data, dependency-provenance tables, historical prose) for a human
   pass. A stray is not an error until a human decides it is a pin.

Exit code 0 means every structured reference is current. A sweep may not
proceed past this gate with a failing checker.

## 4. The sweep, step by step

Run every step from the repository root. Each step ends with a gate that
must pass before the next step starts.

### Step 0 — Inventory

- Read the policy table in §1 against the actual `packages/` directory.
- Record the current version of every package:
  `python tool/check_release_versions.py` prints them.
- Decide the new versions. Version rules: MAJOR for breaking changes,
  MINOR for additive changes, PATCH for fixes; the umbrella's own version
  moves when the package set or umbrella-level docs change.

### Step 1 — Bump versions

- Change `version:` in each package's pubspec.
- Immediately update the package's own pin surfaces (README pin line,
  badges) — or let `--fix` do the mechanical part.

### Step 2 — Cross-check versions

```bash
python tool/check_release_versions.py
python tool/check_release_versions.py --fix
python tool/check_release_versions.py          # must exit 0
python tool/check_release_versions.py --report-stray
```

- Fix every ERROR. CHANGELOG-top errors are manual.
- Review the stray list; promote a stray to a pin only when it is one.
- `dart pub get` at the root (and in every package whose floors changed).

### Step 3 — Artifact audit

Walk the package set with the §2 checklist. For each missing artifact,
create it from the reference implementation; for each existing one, make
sure it reflects the new version and the current API. Skipped packages
are not opened. Live demos and the umbrella skip the artifact audit.

### Step 4 — Regenerate everything generated

```bash
dart run tool/generate_api_chooser.dart   # per package that has one
python tool/generate_test_verification.py --run-tests   # per package
dart doc .                               # per package with committed API docs
```

- Regenerate `lib/doc/api_chooser.dart` and the skill matrix **after any
  doc-comment edit** — the chooser test fails on drift, and a stale
  matrix is a stale pin.
- `dart doc .` regenerates `doc/api/` for every release package (the
  package set plus `cell_flutter_audit`; skipped packages and
  `publish_to: none` companions are excluded). The generated HTML is
  committed, never hand-edited.

### Step 5 — Gates

Per changed package, in this order:

1. `dart analyze .` — no issues.
2. `dart test` — all pass (the generator's `--run-tests` counts too).
3. `dart run tool/ai_preflight.dart` — exit 0 (pins resolve).
4. Pin tests (`public_api_test`, `api_chooser_up_to_date_test`) where the
   package has them.
5. `dart doc .` — **`Found 0 warnings and 0 errors`** for every release
   package; see §5.1 for the triage when it is not.
6. `dart run benchmark/run.dart` — budgets recorded or within allowance.
7. Umbrella: `python tool/check_release_versions.py` — exit 0 again.

#### 5.1 Dartdoc warnings — triage and fix patterns

A `dart doc` warning is a release blocker. The warning line alone is not
enough; re-run `dart doc . 2>&1 | grep -A1 warning` to get the
`from <element>: (file:///...:line:col)` locations, then fix by class:

| Warning shape | Fix |
|---|---|
| `unresolved doc reference [OldName]` where the symbol was **renamed** | Point the reference at the real current symbol (`[encodeTissue]` → `[encodeTissueNucleus]`, `[TissueNucleus.none]` → `[TissueNucleus.empty]`, sentinel names → their current names). |
| `unresolved doc reference [Some Prose]` / `[file.dart]` / `[section title]` | These are prose, file, or section names, not symbols — use code font: `` `Command Journey` ``, `` `wire_message.dart` ``. |
| `unresolved doc reference [paramName]` on a parameter or record field | Parameter references do not resolve outside the parameter's own doc — use code font `` `cellId` ``. |
| `unresolved doc reference [Type]` from a file that does not import the type | Either import the type's library or use code font; prefer code font when the import would exist only for a doc reference. |
| `unresolved doc reference [Type` with a **truncated name** | A bracket reference is split across lines (`[MemoryEvent\n.loaded]`). Join it onto one line: `[MemoryEvent.loaded]`. |
| A generated matrix (`api_chooser.dart`) warning | Fix the **source** `### AI Agent Guide` block, then regenerate the matrix — never edit the generated file. |

After the fixes: regenerate the choosers, re-run `dart doc .` for the
changed packages, and re-run the pin tests that read the doc blocks.
This sweep's example: `cell_tissue` (renamed codec symbols),
`cell_skin` (prose/parameter refs), and `cell_memory` (split bracket
refs) all reached `Found 0 warnings and 0 errors`.

### Step 6 — Finalize CHANGELOGs

- One current entry per changed package, headed by its exact version.
- State what the version adds, changes, fixes — and the honest caveats.
- Do not rewrite older entries.

### Step 7 — Commit and publish

1. One commit per package:
   `feat(<name>): <version> — <one-line summary>` (or `docs`/`fix`).
2. One umbrella commit for root-level tooling, guides, and the README.
3. Push to GitHub: `git push origin master`.
4. Tag each released package: `git tag <name>-v<version>` and push tags.
5. Publish each package from its directory with
   `dart pub publish --dry-run` first, then the real publish.

## 5. Pre-release checklist (copy into the release commit)

```text
- [ ] Policy table in HowTo-Release.md matches packages/
- [ ] pubspec versions bumped (packages + umbrella as applicable)
- [ ] python tool/check_release_versions.py exits 0
- [ ] --report-stray reviewed, nothing promoted to a pin by accident
- [ ] dart pub get clean at the root and in changed packages
- [ ] Artifact audit: generator+TEST_VERIFICATION, skills/, benchmark/, CHANGELOG
- [ ] Generated artifacts regenerated (api_chooser, skills matrix, TEST_VERIFICATION, doc/api)
- [ ] dart doc . exits with `Found 0 warnings and 0 errors` per release package
- [ ] dart analyze . / dart test / ai_preflight / pin tests / benchmarks green
- [ ] CHANGELOG top heading == pubspec version per released package
- [ ] Commits: one per package, one umbrella; pushed
- [ ] Tags: <name>-v<version> per released package; pushed
```

If a step cannot be completed, stop and record why in the umbrella
CHANGELOG instead of proceeding silently.
