# Follow-Up Prediction: The Mitosis Framework after the cell_flutter 2.0 Family Release

How the 3.4 package set changes the trajectory forecast for github.com/simon-m-lee/cell.

| | |
| --- | --- |
| **Subject** | Mitosis: `mitosis` 3.4.0, `cell` 3.1.1, `cell_flow` 1.3.1, `cell_tissue` 3.0.1, `cell_flutter` 2.0.0, plus the further packages named in the 3.4.0 changelog (github.com/simon-m-lee/cell) |
| **Prepared** | 2 December 2026 |
| **Trigger** | `mitosis` 3.4.0, "cell_flutter 2.0 family release", published on or about 1 December 2026 (pub.dev showed "published 7 hours ago") |
| **Updates** | The original *End-Game Prediction* (September 2026); *Follow-Up Prediction: The Mitosis Framework after the Mitose Pipeline* (30 September); *Follow-Up Prediction: The Mitosis Framework at First Stable Release* (11 November); *Follow-Up Prediction: The Mitosis Framework after Causal Replay and Flutter Bindings* (18 November) |
| **Basis** | pub.dev changelogs, version histories and README pages for `mitosis`, `cell`, `cell_flow`, `cell_tissue` and `cell_flutter`; repository pages as far as they could be retrieved (see Basis and limitations) |

## Key findings

- **A package-set milestone, not a core one.** `mitosis` 3.4.0 changes no umbrella source. It admits the `cell_flutter` 2.0 family, the unified async error-pulse core (`cell` 3.1.0) and a durable-state family built around `cell_memory`, two days after `cell_skin` (a network boundary) joined. The umbrella changelog now names at least 17 packages, against eight when I last wrote on 18 November.
- **Some gaps I flagged on 18 November closed; the load-bearing ones did not.** Closed: error pulses for `fromStream` and `asyncMap` (live emission only), the hooks cell-swap caveats, and the `cell_flutter` publisher label. Still open: the failed multi-builder benchmark gate, an outside usability run, replay of failures, anchoring of the ledger head, replay beyond the core graph, and distributed cells.
- **Churn at the "stable" boundary continued.** `cell` moved from 1.1.0 to 2.0.0 to 3.0.0 in about three weeks, `cell_tissue` reached 3.0.0, and `cell_flutter` went from 1.2.0 to 2.0.0 in under two days. This time the breaks ship with a compatibility shim and codemods.
- **Adoption evidence is still thin.** The four original packages show about 1.2k to 1.4k downloads each, `cell_flutter` shows 274 after two weeks, and likes total one. Weekly growth slowed. I could not check reverse dependencies or GitHub issues.
- **The forecast barely moves, and that is the finding.** This milestone adds surface area and release discipline but no new evidence on the variable that decides the outcome, which is outside use. 12-month horizon: agent-first niche about 26%, Flutter-led niche about 19%, breadth-driven stall about 34%, production graduation about 15%, methodology spin-out about 6%. These are the author of this assessment's own estimates and are not stated anywhere in the repository.

## 1. What changed since the last assessment

### 1.1 Timeline

Dates are approximate, derived from the relative ages shown on pub.dev and from dates quoted in changelogs.

| Date | Event |
| --- | --- |
| ≈10 Nov | Stable line: `mitosis` 2.2.x, `cell` 1.1.0 (earlier reports) |
| ≈17 to 18 Nov | `mitosis` 3.0.0, `cell` 2.0.0, first publishes of the Flutter family (18 November report) |
| 22 Nov (dated in the changelog) | `mitosis` 3.1.0: `cell` 2.1.0 (pulse serialization, package skill), `cell_flow` 1.2.0 and `cell_tissue` 1.2.0 (skills, tissue serialization), `cell_flutter` 1.1.0, `cell_flutter_audit` 0.1.0, `cell_flutter_devtools` 0.1.0 |
| ≈30 Nov | `mitosis` 3.2.0 and 3.3.0: `cell` 3.0.0 (PulseObservation, breaking), `cell_flow` 1.3.0, `cell_tissue` 3.0.0 (breaking), `cell_skin` 1.1.0 first public release. `cell_flutter` 1.2.0 about 43 hours before the snapshot |
| ≈1 Dec | `mitosis` 3.4.0 with `cell` 3.1.0 and 3.1.1, `cell_flutter` 2.0.0, `cell_flow` 1.3.1, `cell_tissue` 3.0.1 |

Seven stable umbrella versions appeared in about 21 days (2.2.0 to 3.4.0).

### 1.2 The 3.4 package set

| Package | Version | Documented content |
| --- | --- | --- |
| `mitosis` | 3.4.0 | Umbrella. MINOR bump driven by the package set; the re-exported surface is unchanged |
| `cell` | 3.1.1 | 3.1.0: `Cell.fromStream` and `Cell.asyncMap` now emit `type: 'error'` pulses on failure, retained for late subscribers (behavior change, no new API). 3.1.1: docs-only, README presents `cell_memory` and `cell_skin` as first-class. Earlier in this window: 3.0.0 replaced the pulse callbacks `onComplete` / `onError` / `onProgress` with a sealed `PulseObservation` channel (breaking); 2.1.0 added pulse serialization and a package skill |
| `cell_flow` | 1.3.1 | Dependency floor only. The operator surface is unchanged in every release since 1.0.0 |
| `cell_tissue` | 3.0.1 | Dependency floor only. 3.0.0 removed the legacy callbacks; 2.0.0 made `TissueResolver` a class |
| `cell_flutter` | 2.0.0 | DevTools symbols moved out of the main barrel; unified async error propagation into `CellAsyncBuilder` and `useCellAsync`; hooks cell-swap caveats closed; `CellListView.diffed`; `CellFormController`; `CellAnimatedBuilder` and `CellStreamBuilder`; new test helpers; 423 tests, at least 95% line coverage; API surface snapshot with a freeze check |
| `cell_flutter_router`, `cell_flutter_persistence` | 1.0.0 | First stable releases, tested against 2.0.0 |
| `cell_flutter_lints` | 1.2.0 | Four new rules for 2.0 patterns (eight in total, per the ecosystem table) |
| `cell_flutter_devtools`, `cell_flutter_audit` | 0.2.0, 0.1.4 | Ledger inspection in DevTools; audit-trail widgets over `ApplyReceipt` records |
| `cell_flutter_compat`, `cell_flutter_migration` | 2.0.0, 1.0.0 | A shim restoring the 1.x import shape for a migration window; codemods for the mechanical changes |
| `cell_skin` | 1.1.2 | Network boundary: a frozen wire vocabulary, a four-cell membrane, a binding table with an exposure whitelist, strict cursors and idempotency stores, REST plus SSE, an MCP seam, cell-shaped clients |
| `cell_memory`, `cell_memory_firebase`, `cell_memory_sqlite`, `cell_tissue_memory` | 1.0.1, 1.0.0, 0.1.0, 0.1.0 | Durable state: `MemoryCell` over in-memory and file stores, a Firestore store, a SQLite store for Flutter, and durable persistence for the Tissue collections |

`cell_mind` and `cell_organ` remain unpublished as far as the entries I could read show.

## 2. What the evidence shows

**1. Breadth doubled in two weeks, and throughput rose rather than fell.**
*Documented:* eight packages on 18 November; at least seventeen named in the 3.4.0 changelog. Each new package is described as carrying a four-artifact release set (test verification, an Agent Skill, a regression benchmark, a changelog), and a repository-wide version sweep is reported green. Three of the newest patch releases (`cell` 3.1.1, `cell_flow` 1.3.1, `cell_tissue` 3.0.1) contain no code change; they are documentation or dependency-floor updates.
*Reading:* my 18 November report treated breadth against one maintainer as the main risk and expected effort to thin. In the short run the opposite happened, so capacity is not the binding constraint yet. The constraint moves to what each release promises and who checks it. One person appears to author the code, guides, tests, benchmarks, skills and release gates. The changelog does not say how the packages are produced, so I draw no conclusion about tooling.

**2. The Flutter binding is now at 2.0 stable, with its unmet gates still listed.**
*Documented:* the README states that the 2.0 line does not claim production readiness for the paths the failed 1.0.0 gates covered: benchmarks, CI-only fuzz and external usability. The benchmark gate now runs per-scenario budgets (15% plus 300 µs) against a baseline. The package page now shows the verified publisher `opencell.dev`, where my 18 November report noted an "unverified uploader". A live Audit Trail demo (record, reject through a `TestCell` gate, undo through a compensation inside a `Cell.txApply` transaction) and a two-kiosk Kiosk Twins example show the stack end to end.
*Reading:* a regression gate stops the multi-builder ratio (2.31 times and 2.93 times the `ValueListenableBuilder` baseline on 13 November) from getting worse; it does not show it improved. I found no updated ratio. The Status section remains the right guide to maturity, not the version number. The publisher label is resolved for this package; I did not re-check the others.

**3. The unified error-pulse contract closes the visible gap and leaves the audit gap.**
*Documented:* `cell` 3.1.0 makes `fromStream` and `asyncMap` failures emit error pulses (with the same supersession rules as value pulses), so `CellAsyncBuilder` and `useCellAsync` report `hasError` for all three async sources. The changelog states that error pulses are still not journaled as effect records and that replay reconstruction of failures is deferred. The `cell_flutter` README still lists concurrent `asyncMap` effect attribution as unclaimed.
*Reading:* the user-visible inconsistency I listed is fixed. For the target domains, failures are the events an audit cares most about, and today a failure can be seen live but not reconstructed by replay. It is also a behavior change shipped in a minor release, which the changelog flags honestly.

**4. Churn at the "stable" boundary continued, and now travels with migration tooling.**
*Documented:* `cell` stable releases ran 1.1.0 (≈10 Nov), 2.0.0 (≈17 Nov), 2.1.0 (≈22 Nov), 3.0.0 (≈30 Nov), 3.1.0 and 3.1.1 (≈1 Dec). Breaking changes: `journal:` required on five async operators (2.0.0); removal of the pulse callbacks (3.0.0, mirrored in `cell_tissue` 3.0.0); DevTools removal and the error-pulse change in `cell_flutter` 2.0.0. `cell_flutter` 1.2.0 described the 1.0.x API freeze as untouched, and 2.0.0 followed within about 35 hours, although the DevTools removal had been announced in 1.1.0. The `cell` changelog contains a 2.2.0 entry that does not appear in the published version list.
*Reading:* the 18 November watch-signal ("a second breaking major within about 90 days raises stall") fired within 13 days. The mitigation is real: a compatibility shim, codemods, a migration document and a SemVer argument written into the changelog. A consumer should still budget for majors until the core settles. The missing 2.2.0 is most likely folded into 3.0.0, but that is my inference.

**5. Durable state and a network boundary are now published, and neither has an outside user.**
*Documented:* the durable-state family covers file, Firestore and SQLite stores and the Tissue collections; `cell_skin` covers the wire, routing and exposure rules for REST, SSE and an MCP seam. Both are presented as first-class members of the core ecosystem in the 3.1.1 README, and the Kiosk Twins example binds a UI to the whole stack.
*Reading:* the roadmap's storage and persistence item arrives in a broader form than my 18 November table credited, and the network boundary is an area the original roadmap did not name. Both are what a deployed system needs. I did not open these packages, so I cannot say whether the stores preserve the causal record (receipts and ledger) or only current state; the umbrella changelog does not say. The exposure whitelist, strict cursors and idempotency stores are security-relevant and deserve independent review before the project makes claims in audited domains. The MCP seam may be a first step toward the agent target domain; that link is my reading only.

**6. The AI-facing channel widened, but the pipeline has been quiet.**
*Documented:* package skills in the Agent Skills format for `cell`, `cell_flow` and `cell_tissue` (installed with `dart run skills@ get <package>`) arrived on 22 November, and the new durable-state packages are described as shipping one each. The 3.1.0 entry states the Mitose pipeline is unchanged, and the 3.2.0 to 3.4.0 entries say the umbrella bumps are driven by the package set, not by the pipeline.
*Reading:* the AI-first strategy now reaches agents through their own tooling channel as well as through repository guides, which partly answers my earlier distribution-channel concern. The pipeline, the headline of 30 September, has no documented change since 2.2 (≈10 Nov). Agent-first is no longer the only identity; it competes with the Flutter route and the stack-building thread.

**7. Verification evidence keeps growing, and it is all self-reported.**
*Documented:* `cell` reports 1,612 passing tests (1,371 on 18 November), `cell_flow` 1,092, `cell_tissue` 809 and `cell_flutter` 423 (364 before). The `cell_tissue` 1.1.0 changelog cited 362 tests; the 3.0.0 entry says nested suites are now discovered and counted. Benchmark compare gates flagged keys that the author attributes to Windows timer granularity in the 3.0.0 and 3.2.0 runs, and says so openly. All five packages I opened score 160 of 160 pub points.
*Reading:* test counts are not comparable across versions where the counting method changed, and none were reproduced here. The candor about gate outcomes remains a credibility point. None of it substitutes for an outside run.

**8. Adoption indicators moved a little, and more slowly than a week earlier.**
*Documented:*

| Package | 11 Nov | 18 Nov | 2 Dec |
| --- | --- | --- | --- |
| `mitosis` | ≈1.06k | ≈1.21k | ≈1.32k |
| `cell` | ≈1.03k | ≈1.17k | ≈1.41k |
| `cell_flow` | ≈1.02k | ≈1.15k | ≈1.29k |
| `cell_tissue` | ≈0.97k | not checked | ≈1.24k |
| `cell_flutter` | not published | new | 274 |

`cell` has 1 like; the other packages I opened have 0. The last GitHub view I could retrieve showed 0 stars, 0 forks and 1 watcher, and it was a stale copy.
*Reading:* growth of 9% to 21% over two weeks is below the 13% to 14% seen in the single week before, which fits release-day installs. `cell` leads, which is consistent with more of the author's own packages now depending on it. Near-identical counts across dependent packages still point to installs pulled through the dependency chain, CI and mirrors. The 274 downloads for `cell_flutter` are the first read on the Flutter route: about a fifth of `cell`'s total after two weeks, with no likes. Reverse-dependency pages were not retrievable.

## 3. Track record and scorecards

### 3.1 Earlier calls

| Earlier call | Outcome |
| --- | --- |
| 18 Nov: breadth raises maintenance load without raising adoption | So far: breadth doubled, adoption flat. The maintenance cost has not shown up yet |
| 18 Nov: "stable" means weekly breaking majors until the core settles | Held: `cell` 3.0.0 about 13 days after 2.0.0, plus `cell_tissue` 3.0.0 and `cell_flutter` 2.0.0 |
| 18 Nov: error-pulse coverage for `fromStream` and `asyncMap` is a documented gap | Closed for live pulses; replay journaling still deferred |
| 18 Nov: publisher verification should be uniform across the family | Resolved for `cell_flutter`; others not re-checked |
| 18 Nov: a hash chain alone is not tamper-proof; head anchoring is an open question | Not addressed in this milestone |
| 18 Nov: recording overhead is unquantified | No figure found |
| 18 Nov: publishing `cell_mind` or `cell_organ` before outside users would signal scope outrunning adoption | Not those two, but `cell_skin` and the memory family were published before any visible outside user |
| 11 Nov: roadmap commitments were deferred or dropped | Already shown wrong on 18 November; replay, Flutter and persistence have all shipped |

### 3.2 Scorecard against the 18 November signals

| Signal to watch | Status on 2 December |
| --- | --- |
| First non-author issue, pull request, discussion or public dependent on any package | No evidence; reverse dependencies and GitHub issues could not be checked |
| Outsider completes the Flutter migration usability test, or the multi-builder ratio falls | No evidence of either |
| Third-party `LedgerStore` passing the conformance suite, or independent review of the ledger | No evidence |
| No further breaking major in `cell` for about 90 days | Failed within 13 days (`cell` 3.0.0); the clock restarts from about 30 November |
| Replay extended to Flow and Tissue; `asyncMap` attribution and error journaling closed | Error pulses added live; journaling, attribution and Flow/Tissue replay not shown |
| `cell_mind` or `cell_organ` published before outside users | Not published; other new layers were |
| Download growth that persists between release days | Growth continued but slowed |
| A stated position on multi-isolate and distributed cells | None found |

### 3.3 The original roadmap, as of 2 December

| Item | Status |
| --- | --- |
| Flutter adapters and recipes | Delivered; now 2.0 stable with router, persistence, lints, DevTools and audit packages |
| Causal replay and what-if branches | Delivered at graph level in `cell` 2.0.0; no Tissue-level replay found |
| Storage and persistence adapters | Broader: Flutter value persistence plus the `cell_memory` family. Whether they keep the causal record is not shown |
| Developer tooling | Partly: `cell-replay` CLI, DevTools extension, in-app inspector, lint rules. No IDE plugin or live graph debugger found |
| Multi-isolate and distributed cells | Not delivered; `cell_skin` is a network boundary, not cell distribution |
| Multi-agent orchestration, digital twins, edge deployment | Not delivered; the MCP seam in `cell_skin` is the nearest neighbour |
| API freeze | Not clean (section 2, item 4) |

## 4. Updated end-game forecast (12-month horizon)

| Scenario | 30 Sep | 11 Nov | 18 Nov | Now |
| --- | --- | --- | --- | --- |
| Agent-first niche toolkit | 45% (single niche) | 40% | 28% | 26% |
| Flutter-led niche | not separate | not separate | 17% | 19% |
| Breadth-driven stall | 30% | 35% | 33% | 34% |
| Production graduation | 25% | 15% | 15% | 15% |
| Methodology spin-out | inside the niche | 10% | 7% | 6% |

Treat each figure as plus or minus ten points, and treat a one- or two-point move as noise. A sole-maintainer project with about a thousand downloads and no visible outside users usually does not reach broad adoption; I have not quantified that base rate, and it is why the stall scenario stays the largest.

### 26%: agent-first niche toolkit (from 28%)

A small group uses the Mitose pipeline and the AI-facing API surface, now reachable through package skills, to generate governed prototypes and services, with replay as an audit feature. It slips two points because the pipeline itself has been quiet since 2.2 and the project's attention has visibly spread to the Flutter route and the stack layers.

### 19%: Flutter-led niche (from 17%)

A handful of Flutter developers adopt `cell_flutter` for its testing surface, restoration, forms and replay, migrating from Provider or Riverpod through the guides and codemods. It gains two points for the 2.0 stable release, the verified publisher, the closed error-pulse gap and the live demos. The ceiling stays low: the segment is crowded, the project's own comparison page records five rows where Cell loses, the multi-builder benchmark gate remains open, and no outsider has run the migration test. The compatibility shim and codemods presuppose existing 1.x users, and none are visible. Either there are users I cannot see, or the discipline is being applied ahead of need.

### 34%: breadth-driven stall (from 33%)

The project now carries at least seventeen packages, each with a compatibility promise, and one maintainer. Releases thin out, the open items stay open (failure replay, `asyncMap` attribution, Tissue replay, distribution), and no outside user appears. The one-point rise reflects release churn that burdens any would-be adopter more than it burdens the author. It is not higher because the author's pace, so far, shows no sign of slowing.

### 15%: production graduation (unchanged)

An independent team uses the ledger, replay, durable stores and network boundary in an audited domain, the engine receives outside review, and contributors appear. The ceiling rose with the durable-state family and `cell_skin`, which are the integration pieces a deployment needs. The floor did not move: no independent review, no outside user, and the newest layers are days old.

### 6%: methodology spin-out (from 7%)

The pipeline's method (requirements gate, executed-evidence ledger, numbered change files) is adopted or imitated beyond Dart. The pipeline is unchanged since 2.2, I found no external reference to it, and the umbrella no longer tracks its version.

## 5. Risks specific to this milestone

- **Breadth against one maintainer and one verifier.** At least seventeen packages, each with floors and promises, and several patch releases that exist only to move a floor or fix a README. A pub.dev version list that is mostly floor moves is noise for a consumer deciding what to pin.
- **Stable-boundary churn.** `cell` has had three major numbers in about three weeks. The migration tooling helps, but a "stable" label that precedes a breaking major by days weakens the label.
- **A young, unaudited integrity layer under more weight.** In three weeks the project added a sealed observation channel with a terminal latch, pulse and tissue serialization with lenient modes, a hash-chained replay ledger and a network boundary with an exposure whitelist. I found no independent review of any of them, and earlier notes said transaction and compensation internals had not been reviewed end to end.
- **The performance gate is a ratchet, not a pass.** The multi-builder overhead recorded on 13 November has no updated figure, and recording overhead for replay is still unquantified. For real-time domains in the target list, this is the number that matters.
- **Replay has edges.** Failures are not journaled, concurrent `asyncMap` attribution is unclaimed, and Flow and Tissue coverage is not stated. The audit pitch should be read with those limits.
- **Unverified causal fidelity in the new stores.** If a durable store keeps only current state, the project's central claim (the forensic trail survives) stops at the persistence boundary. The changelog does not say which it is.
- **Documentation drift in the front-line README.** On the 2.0.0 page the version badge still reads 1.2.0, the "Lint rules" paragraph says four rules while the ecosystem table says eight, and one Status line still says `CellFormController` "lands in beta.2". These are small, but they sit on the page a Flutter evaluator reads first, for a project whose pitch is traceability.
- **Positioning split.** pub.dev topics for `cell_flutter`, `cell` and `mitosis` still include `state-management`, while the umbrella states the project is not "another state-management library".

## 6. Intention of the author

The earlier readings were a long-horizon runtime for systems where causality and auditability are non-negotiable (September), an agent-first onboarding path (30 September and 11 November), and a roadmap executed in order with its gaps and failed gates published (18 November). This milestone shows a fourth behavior: the author is assembling a whole application stack around the core (widgets, durable state, a network boundary, audit and DevTools views) and standardizing how each package is released, with a fixed four-artifact release set and a repository-wide version sweep. Breaking changes are accepted when they come with a shim, codemods and a migration note. The likeliest strategy is to demonstrate an end-to-end governed application (the Audit Trail and Kiosk Twins demos) and let a first user find whichever door fits. That is an inference; the repository does not say it. It maximizes the number of ways to land a first user, and it spreads one maintainer's verification effort across all of them.

## 7. Signals to watch

| Signal | Effect on the forecast |
| --- | --- |
| First issue, pull request, discussion or public dependent from anyone other than the author on any of the packages (check reverse dependencies on pub.dev, especially for `cell_flutter`, and GitHub issues) | Moves roughly 5 to 10 points from stall to the niche scenarios |
| An outsider completes the Flutter migration usability test, or the multi-builder benchmark ratio is republished near the single-builder figure | Raises the Flutter-led niche |
| An independent review of the ledger and engine, signing or anchoring of the ledger head, or a third-party store passing the published conformance suite | Raises graduation |
| A statement of whether the `cell_memory` stores keep receipts and ledger entries, and an independent look at `cell_skin`'s exposure whitelist and idempotency handling | Raises graduation if favourable; lowers it if not |
| No breaking major in `cell` for about 90 days from 30 November (to late February 2027); a further major in that window | Lowers stall risk; a further major raises it |
| A written support policy across the 17 or more packages (which are supported, at what level, with what deprecation window) | Lowers stall risk |
| Replay extended to Flow and Tissue, error pulses journaled, concurrent `asyncMap` attribution closed | Raises graduation and the agent-first niche |
| A new Mitose pipeline version, use on a third-party BRD, or a published evaluation of the pipeline across models | Raises the agent-first niche and spin-out |
| The first quarterly review of `ai_failure_log.jsonl` (due about early 2027) and whether entries exist | Tests whether the feedback loop is a practice or a promise |
| Download growth that persists between release days | The first evidence of real use |
| A stated position on multi-isolate and distributed cells, and whether `cell_mind` or `cell_organ` are published | Restores or retires the last undelivered roadmap items; early publication would signal scope outrunning adoption |

## 8. Conclusion

The 3.4.0 milestone turns the Flutter binding into a stable release, closes the visible error-pulse inconsistency, and adds the durable-state and network-boundary layers that a deployed system would need. As a package set the project is now the widest and most completely documented it has been, and the author's pace has not slowed. It has also kept the pattern the earlier reports identified: engineering evidence grows quickly and is self-reported, the core changes major version within days, and adoption evidence stays at roughly a thousand downloads with no visible outside user. The forecast therefore stays where it was, with stall the largest outcome and the niche scenarios close behind. The decisive tests over the next six months are unchanged in kind: a first independent user of any package, an outside review of the ledger and engine, and a core that holds still long enough for someone to depend on it.

## Basis and limitations

- **Primary sources:** pub.dev changelogs, version lists and package pages for `mitosis` 3.4.0, `cell` 3.1.1, `cell_flow` 1.3.1, `cell_tissue` 3.0.1 and `cell_flutter` 2.0.0 (README, changelog, versions). Statements about `cell_skin`, the `cell_memory` family, `cell_flutter_router`, `cell_flutter_persistence`, `cell_flutter_lints`, `cell_flutter_devtools`, `cell_flutter_audit`, `cell_flutter_compat` and `cell_flutter_migration` come from the umbrella changelog and the `cell_flutter` README; I did not open those packages' own pages.
- **Stale or unavailable views:** the GitHub repository page retrieved for this assessment showed the rc.5 README and a short commit history, so it is a cached copy and I cannot say what visitors see today. Stars, forks and watchers are last-observed values. pub.dev reverse-dependency pages were blocked to automated retrieval and the GitHub issues page was rate-limited, so I could not check for outside dependents, issues or pull requests. Commit history and tags were not retrievable.
- **Not reviewed:** source code, the replay and serialization implementations, the new stores and network boundary, the guides and skills, the live demos, the Mitose pipeline files, and benchmark runs. Test counts, benchmark ratios and gate results are quoted from changelogs as reported and were not reproduced.
- **Approximations:** dates derive from relative ages on pub.dev ("published 7 hours ago") and from dates quoted in changelogs, and may be off by a day. The snapshot appears to have been taken on or about 1 to 2 December. Download counts include CI, mirrors and the author's own installs, and the counting window is not stated. Package counts are taken from the 3.4.0 changelog's wording; I verified only the five pub.dev pages listed above.
- **Estimates:** every probability in this document is my own judgment and should be updated as the signals above resolve.
