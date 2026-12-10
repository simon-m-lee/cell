# Mitosis (Cell Framework): Multi-Model End-Game Prediction Synthesis

## Round 5 — The Mitosis 3.4.0 Milestone

| Field | Detail |
|---|---|
| **Subject** | https://github.com/simon-m-lee/cell |
| **Author of the framework** | Lee Man Hoi Simon (`opencell.dev`) |
| **Milestone reviewed** | Umbrella **`mitosis` 3.4.0** (published ≈1 Dec 2026), the "cell_flutter 2.0 family" release; `cell` **3.1.x**, `cell_flow` **1.3.1**, `cell_tissue` **3.0.1**; network boundary **`cell_skin` 1.1.2**; durable-state family **`cell_memory`** (with Firestore, SQLite, file backends and `cell_tissue_memory`); Flutter family at **`cell_flutter` 2.0.0** plus router, persistence, lints, audit, DevTools, compat and migration packages |
| **Basis of this synthesis** | Seven of the nine model assessments in the current round were supplied for review: **Claude, DeepSeek, Dola, Gemini, GLM, Grok, Kimi**. The two remaining assessments were not included in the batch; this document is limited to the seven reviewed, and all figures and attributions below refer to them. |
| **Document type** | Synthesis of the round; not a new forecast in its own right |
| **Date** | 2 December 2026 |

---

## 1. Executive Summary

Across seven independent assessments, the Round 5 verdict on Mitosis is unusually convergent in substance and unusually divergent in tone.

**The convergence:** all seven agree that the 3.4.0 milestone closed the remaining architectural gaps in the framework's stated vision. The causal runtime now has a wire (`cell_skin`), a durable store (`cell_memory`), a stable Flutter layer with migration tooling (`cell_flutter` 2.0), and observability surfaces (audit UI, DevTools). No model identifies a major layer still missing from the application stack. All seven also agree that **external adoption evidence is absent or indistinguishable from noise** — roughly 1.3k monthly downloads on the core packages, 274 on `cell_flutter`, zero on `cell_skin`, zero stars, zero to one likes, one contributor. And all seven agree that the decisive test for the framework has shifted from engineering to distribution: whether a second human, or a third-party system, ever uses it.

**The divergence:** how to read the absence of demand. Dola treats the milestone as confirmation of a category-of-one "provable software" platform and assigns it 50% probability of becoming the standard for forensic software. Claude, reading the same evidence, concludes that "the forecast barely moves, and that is the finding," and keeps breadth-driven stall as the largest single outcome at 34%. Kimi, weighing the author's newly shipped adoption playbook, raises the AI-native delivery / agent-governance scenario to 60%. GLM reframes the question entirely: the architecture has moved Mitosis into positions where it can be *adopted without being decided upon* — as an MCP endpoint, or as the state layer beneath an A2UI surface — and the meters this series has been reading may be watching the wrong door.

**The synthesized reading:** the round establishes, with more confidence than any prior round, that **the architecture is complete enough to sell and the evidence that anyone will buy is still absent**. The binding constraint is no longer what the framework can do; it is whether the two new outward-facing doors — the MCP-native `cell_skin` membrane and the unpublished `cell_flutter_a2ui` bridge — are walked through by someone other than their author.

---

## 2. The Milestone at a Glance

The 3.4.0 milestone is best understood as four MINOR umbrella releases in thirteen days, each closing a distinct layer:

| Date (≈) | Release | Substance |
|---|---|---|
| 22 Nov | `mitosis` 3.1.0 | Pulse and Tissue serialization (`encodePulse`/`decodePulse`, `encodeTissue`/`decodeTissue`); official Agent Skills installable via `dart run skills@ get <package>`; `cell_flutter_audit` and `cell_flutter_devtools` first published; live audit-trail web demo |
| 30 Nov | `mitosis` 3.2.0 | `cell` 3.0.0 breaking change: sealed `PulseObservation` hierarchy (`progress`/`complete`/`error`) replaces legacy per-pulse callbacks; `cell_tissue` 3.0.0 mirrors |
| 30 Nov | `mitosis` 3.3.0 | `cell_skin` joins pub.dev: frozen `Pulse<WireMessage>` wire vocabulary, four-cell membrane (ingress → router → target → egress), exposure whitelist, cursors and idempotency stores, REST/SSE adapter, MCP adapter seam |
| 1 Dec | `mitosis` 3.4.0 | `cell_flutter` 2.0.0 (form federation, diffed lists, unified async error propagation, expanded test harness); ecosystem at 1.0.0 (router, persistence); migration pair (`cell_flutter_compat`, `cell_flutter_migration` codemods); durable-state family admitted (`cell_memory`, `cell_memory_firebase`, `cell_memory_sqlite`, `cell_tissue_memory`) |

The through-line, as Grok and DeepSeek both phrase it, is that the causal trail now extends **beyond the process boundary** — across the network via `cell_skin` and across restart via `cell_memory` — with `CellGraphSnapshot` making graph identity portable enough to reconstruct without the recording runtime. Gemini describes this as the anatomy of the organism becoming structurally complete; Kimi describes it as the full application shape being published; GLM observes that the monorepo now divides cleanly as Skin, Memory, and a presentation binding.

---

## 3. Where All Seven Models Agree

**3.1 The architecture is substantially complete.** No model identifies a missing layer in the core vision. State, orchestration, collections, wire, persistence, UI, observability, and migration all ship, and every layer inherits the same pulse vocabulary, governance gates, and hash-chained ledger. Kimi's table — state (`cell`), orchestration (`cell_flow`), collections (`cell_tissue`), network (`cell_skin`), durability (`cell_memory`), UI (`cell_flutter` 2.0), audit and DevTools — is representative of the round's consensus.

**3.2 The binding constraint has shifted from engineering to distribution.** This is the round's clearest shared finding. Claude states it as "this milestone adds surface area and release discipline but no new evidence on the variable that decides the outcome, which is outside use." Kimi states it as "the binding constraint has shifted decisively from engineering to distribution." Grok states it as "the binding constraint is still external use." GLM states it as the demand side being "bit-identical to 18 November" while "the most sophisticated empty room in Dart has since acquired a roof, a garden, and a gate onto the street."

**3.3 External adoption evidence remains negligible.** The numbers reported across the round are consistent: `mitosis` ≈1,324 downloads per 30 days, `cell` ≈1,410, `cell_tissue` ≈1,238, `cell_flow` ≈1,295, `cell_flutter` 274, `cell_skin` 0; zero stars, one fork, one watcher, one contributor, zero to one likes; two closed unmerged pull requests; `ai_failure_log.jsonl` still contains only its bootstrap line. Kimi correctly notes that downloads are counted per resolution, not per human, and the likeliest composition of the traffic is automated tooling and the author's own pipeline. Claude notes the growth rate itself has slowed. GLM notes the numbers are "bit-identical to 18 November."

**3.4 Single-maintainer capacity is the structural risk of the round.** The project now carries at least seventeen published packages and nineteen in the tree, sustained by one person through four umbrella releases in thirteen days and back-to-back core majors (`cell` 1.1.0 → 2.0.0 → 2.1.0 → 3.0.0 → 3.1.1 in roughly three weeks). Claude calls this "breadth against one maintainer and one verifier" and raises it as a risk specific to the milestone. DeepSeek calls the package fragmentation a risk to the *composition's* causal integrity, since the contract is only as strong as the weakest link. GLM notes that the release process now requires a version-sweep tool and a runbook precisely because manual coherence no longer scales.

**3.5 The next decisive test is a stranger's run, end to end.** Every model in the round converges on a version of the same test: an outsider — or a third-party system — produces a Mitose-generated application whose ledger closes, is replayable, is written through a memory store, survives restart, and optionally crosses the `cell_skin` membrane, without the author in the loop. Grok's phrasing is the most compact: "a stranger's BRD becomes a compiling Demo whose residual ledger closes, without the author editing the WalkThrough in private." Claude's is the most procedural: "a first independent user of any package, an outside review of the ledger and engine, and a core that holds still long enough for someone to depend on it."

---

## 4. Where the Models Diverge

### 4.1 Scenario probabilities

The models that assign percentages do so on different taxonomies, and the spread is itself a finding. The table below preserves each model's own categories rather than forcing them into a common frame.

| Model | Scenario probabilities as stated |
|---|---|
| **Dola** | Forensic Software Platform **50%**; AI-Augmented Enterprise Platform **24%**; Agent Governance Substrate **16%**; Niche High-Integrity Toolkit **8%**; Concept Donor **2%**; Stall/Abandonment **<1%** |
| **Claude** | Agent-first niche toolkit **26%**; Flutter-led niche **19%**; Breadth-driven stall **34%**; Production graduation **15%**; Methodology spin-out **6%** (12-month horizon) |
| **GLM** | Ledger Platform with niche adoption **30%**; Agent Pivot proper **18%**; A2UI interception **9%**; Flutter crossover **5%**; Concept Donor **20%**; Personal Platform / furnished empty room **15%**; Abandonment **3%** |
| **Kimi** | Stable reference architecture / professional showcase **20%**; Genuine AI-native delivery or agent-governance repositioning **60%**; Niche regulated-industry or Flutter adoption **15%**; Abandonment after stabilization **5%** |
| **DeepSeek** | No numeric scenarios; argues the bet is now "lifecycle-wide" and falsifiable at the network and restart boundaries |
| **Gemini** | No numeric scenarios; three horizons: distributed twin synchronization, turnkey MCP-native applications, and `cell_organ` / `cell_mind` composition |
| **Grok** | No numeric scenarios; predicted steady state (will not displace Riverpod/Bloc on typical screens; most interesting where an organization needs an auditable runtime and an agent-operable extension) and predicted failure mode (private cathedral with liturgy) |

The variance is large enough that a synthesized central estimate is more honest than an average. Reading across the seven:

- **Niche governed / forensic / audit-first platform:** the most frequently named outcome, with central weight in the **25–30%** range. Dola's 50% is the high outlier; Claude's implicit reading is lower; GLM's 30% is the most explicitly calibrated.
- **AI-native delivery / agent-governance substrate:** central weight in the **25–30%** range, driven by Kimi's 60% and Dola's combined 40% for its agent scenarios, discounted by Claude's 26% and GLM's 18+9%.
- **Flutter state-management crossover:** central weight around **10%** (Claude 19%, Kimi 15%, GLM 5%, Dola does not separate it).
- **Production graduation / broad platform:** central weight around **10–15%** (Claude 15%, Dola's enterprise platform 24%, Kimi's 60% is a blend).
- **Stall / empty room / slow fade:** central weight around **15–20%**, with Claude's 34% the high outlier and Dola's <1% the low.
- **Concept donor / methodology spin-out:** central weight around **5–10%** (Claude 6%, GLM 20%, Dola 2%).

These are a synthesis, not a consensus, and the round's own documents would disagree with any single normalization. What matters for a reader is the ordering: **the governed-platform and agent-governance scenarios together account for the majority of probability mass across the round, but the stall scenario remains the single largest outcome in the most empirically grounded of the seven assessments** (Claude). The distribution is bimodal between "niche but real" and "not adopted," with little mass in "broad adoption."

### 4.2 Evidentiary grounding

The models differ as much in method as in conclusion. Claude is the most explicitly empirical: it lists which gates remain open (the multi-builder benchmark ratio, the outside usability run, failure replay, `asyncMap` attribution, head anchoring, Flow/Tissue replay), which closed (error pulses for `fromStream` and `asyncMap`, hooks caveats, publisher verification), and what it could not retrieve (reverse dependencies, GitHub issues, commit history). GLM is the most analytically incisive about the *loop* between naming and shipping — rounds 1–4 named what was missing, and the author shipped it within days — and about the inversion of that loop: the demand side has now been a controlled experiment for two clean months while the supply side accelerated. Kimi is the most explicit that the author executed the adoption playbook from the previous round — migration guides, comparison page, live demo, codemods, MCP adapter — and that executing distribution did not produce distribution. Grok is the most architecturally precise on the memory and skin contracts, and the most direct in naming the failure mode. DeepSeek is the most detailed on the new architectural surface and the risks specific to it (network journal completeness, write-ahead window, snapshot trust). Gemini is the most optimistic about the three horizons the new layers enable. Dola is the most optimistic overall and the least anchored to the evidence the other six cite — it describes the December milestone as confirming "replay optimization," "Flutter integration maturity," and "Pipeline 2.3 refinements" that the other assessments do not corroborate, and it references a "Genkit Dart integration" that no other model mentions. That divergence is worth recording: Dola's 50% for the forensic-platform scenario should be read against the fact that its evidentiary base appears thinner than Claude's or GLM's.

### 4.3 The A2UI bridge

Only GLM reports `cell_flutter_a2ui` — an unpublished package, built in one day, binding a `CellRegistry` to the A2UI agent-to-UI protocol, and shipping an upstream hook paragraph for the A2UI maintainers. GLM treats this as the most strategic move of the round: the first dependency of the project on an external ecosystem it does not control, and the first outbound contribution offer in the repository's history. If the other assessments are correct that the meters have been watching the wrong door, GLM has identified the door. If the package is not as far along as GLM reports, or if the A2UI ecosystem stalls at 0.x, the reading does not hold. This is a claim to verify in the next round.

### 4.4 What the new layers mean strategically

The models agree on what shipped; they disagree on what it is *for*. DeepSeek reads `cell_skin` and `cell_memory` as making the causal trail **lifecycle-wide** — a portable, end-to-end record spanning network and restart — and frames the next milestone's task as making that record *resilient* without making it dishonest. Gemini reads the same layers as enabling **distributed twin synchronization** and **turnkey MCP-native applications**, where "every app is an AI tool server." GLM reads them as **anonymous adoption channels** — positions from which Mitosis can be used without being chosen. Grok reads them as the copied chromosome finally able to survive outside the original cell, and the membrane finally able to keep daughter graphs in causal contact. Kimi reads them as completing the **application shape** that a serious evaluator can now try end to end. These are compatible readings at the level of architecture and incompatible at the level of strategy: DeepSeek's next test is operational resilience, Gemini's is ecosystem propagation, GLM's is invisible adoption, Kimi's is a first external evaluator.

---

## 5. Consolidated Risk Register

The round names more risks than any prior round, and most are specific to the new layers rather than to the framework's core.

| # | Risk | Raised by | Substance |
|---|---|---|---|
| 1 | **Demand-side vacuum** | All seven | No external user, dependent, issue, or review; downloads indistinguishable from automation |
| 2 | **Single-maintainer capacity** | Claude, DeepSeek, GLM, Grok | At least 17 published packages sustained by one author; composition integrity depends on the weakest link |
| 3 | **Stable-label churn** | Claude, GLM | `cell` moved 1.1.0 → 3.1.1 in ~3 weeks; mitigated by compat shim and codemods, but the label precedes the break |
| 4 | **Replay scope overestimation** | Claude, DeepSeek, Grok | Failure/error journaling deferred; `asyncMap` attribution unclaimed; Flow and Tissue replay not confirmed; a passing `verify` is not a completeness proof |
| 5 | **Registry and snapshot trust** | DeepSeek, Grok, Claude | `CellGraphSnapshot` is a copy, not a proof; no signed snapshot; ledger head anchoring absent; registry is a coordination point without a governance model |
| 6 | **Network journal completeness** | DeepSeek | Dropped packet or failed adapter leaves a gap that replay cannot detect; a completeness audit is not specified |
| 7 | **Write-ahead window in durable state** | DeepSeek | Crash between graph mutation and store write may leave persisted state causally behind the ledger |
| 8 | **No independent review** | Claude, GLM, Grok | Ledger, replay engine, serialization, and the `cell_skin` exposure whitelist are unaudited; the integrity layer now carries more weight than at any prior round |
| 9 | **`cell_skin` untested externally** | Kimi | The strategically most important new surface has zero external resolutions |
| 10 | **Documentation drift** | Claude, GLM | README status badge, "repository-private" caveat for a published package, and lint-rule counts are stale; version sweeps catch pins, not prose |
| 11 | **Positioning split** | Claude | pub.dev topics still say `state-management` while the umbrella says it is not a state-management library |
| 12 | **Missing biological layers** | GLM, Grok, Gemini | `cell_mind` remains private; `cell_organ` unpublished; the agent runtime and relations layer are still absent from the public set |
| 13 | **External-spec dependency** | GLM | The A2UI bridge imports a 0.x ecosystem's breaking-change cadence into a project whose own cadence is already fast |
| 14 | **Benchmark gate still open** | Claude | The multi-builder ratio has a ratchet but no updated figure; recording overhead for replay is unquantified |

---

## 6. Consolidated Signal Watchlist

The round's signals are more specific than in prior rounds because the new layers create new observables.

1. **The first non-author artifact anywhere** — an issue, a pull request, a Stack Overflow question, a like count above one. Any single one falsifies the empty-room floor more decisively than another thousand indexing downloads.
2. **`cell_skin`'s first external resolution or use** — the network boundary is the round's most strategic surface and has zero downloads.
3. **`cell_flutter_a2ui` publishing** — GLM's four recorded gates (repository URL resolution, sibling floors, toolchain lift, pana 160) closing, and a response from the A2UI maintainers to the upstream hook.
4. **`cell_mind` going public** — the declared next act, still private at API freeze.
5. **A stranger's end-to-end run** — BRD → Demo → residual ledger → replay → memory write-through → restart → optional Skin exposure, by someone who did not write the Demo.
6. **An independent review of the ledger and engine**, or a third-party `LedgerStore` passing a published conformance suite.
7. **Replay extended to failures, Flow and Tissue**, with `asyncMap` attribution closed.
8. **A signed or ledger-anchored snapshot**, and a stated registry governance model.
9. **A 90-day window without a breaking major in `cell`**, measured from ≈30 November.
10. **The first multi-week quiet gap in the commit log** — GLM's sustaining-load signal, which supersedes the older "stalled RC churn" test.
11. **Download growth that persists between release days** — the first evidence of real use rather than release-day installs.
12. **Whether `cell_memory` stores preserve receipts and ledger entries, or only current state** — if only current state, the forensic claim stops at the persistence boundary.

---

## 7. The Strategic Reframe of This Round

Each round has had a thesis. Round 1 (rc.5) was that the over-engineering was the minimum viable architecture for causal integrity. Round 2 (rc.9) was that AI-generated solutions could make the ontology unnecessary. Round 3 (stable) was that AI could be trusted to operate the engineering discipline. Round 4 (3.0.0) was that Causal Replay turns governance from a promise into a verifiable property. Round 5's thesis is harder to state and more interesting: **the framework has stopped asking to be chosen and started building doors into places where people already are.**

Three of the seven assessments name this in different terms. GLM calls it building "doors into rooms where people already are" — MCP for agents operating applications, A2UI for agents generating interfaces over governed state — and argues that for the first time Mitosis can be adopted *invisibly*, as one endpoint among many or as the state layer beneath a third-party surface, without anyone deciding to trust the framework. Gemini calls it "every app is an AI tool server": because every domain action is already bound in the exposure whitelist and protected by `TestCell` invariants and `Deputy` authorities, developers do not need separate backend endpoints or safety wrappers for agents. Grok calls it the membrane that lets the copied chromosome remain in causal contact across a boundary. Kimi's version is procedural rather than architectural: the author executed the entire adoption playbook in fourteen days and the playbook did not produce adoption, which means the playbook was necessary and not sufficient.

The synthesis across these readings is that **the framework's strategic position has improved even as its adoption evidence has not**. The MCP-native membrane is a genuine distribution channel that does not require a prospective user to browse a GitHub page. The durable-state family is what a deployed system needs. The migration tooling signals that the author is treating `cell_flutter` as a long-term production framework even before there are production users. The live demos — Echo Home, Kiosk Twins, Audit Trail — show the whole stack running. None of this has been walked through by anyone outside the project. All of it is now walk-through-able.

The round's sharpest formulation of the open question belongs to GLM: "The build side of the loop is exhausted — not because the author stopped shipping, but because he has now shipped even the things that were supposed to be the world's job: the stranger's on-ramp, the anonymous door, the upstream handshake." The next round's task is to determine whether the doors are used.

---

## 8. Conclusion

Round 5's seven assessments agree on more than any prior round. The architecture is complete enough to sell; the milestone closed the last structural gaps in the framework's own vision; the new layers make the causal record portable across the network and across restart; and the demand-side evidence has not moved in two months of the fastest shipping tempo in the project's history.

The models disagree about what to do with that agreement. Dola reads it as confirmation and raises the forensic-platform scenario to 50%. Claude reads it as a null result and keeps breadth-driven stall as the largest single outcome at 34%. Kimi reads it as the binding constraint having decisively shifted and raises the AI-native delivery scenario to 60%. GLM reads it as a change in the *kind* of adoption that is now possible and assigns 15% to the furnished-empty-room scenario, up from 14%. DeepSeek, Gemini and Grok decline to assign numbers but converge on the same next test in different vocabularies: resilience without dishonesty, propagation through ecosystems, and a membrane that someone else connects to.

The synthesized reading is that the round establishes the framework's **engineering case is closed and its adoption case is open**. The two doors that the 3.4.0 milestone opened — the MCP-native `cell_skin` membrane and the A2UI bridge, if it publishes — are the first channels through which Mitosis can be used without being chosen. Whether they are walked through is now the whole of the prediction. Every other variable that one author can move unilaterally has been moved, several times, within days of being named. The remaining variable is a second human, or a third-party system, on the other side of a door.

The next round should be read less as an architectural assessment and more as a demand-side one. The meters that have measured this project for five rounds — stars, forks, pull requests, pub.dev search — have correctly reported nothing. The architecture has since moved into channels those meters do not see. That is the finding worth carrying forward, and it is the only one on which all seven assessments, in their different ways, agree.

---

*Synthesis prepared from the seven Round 5 assessments supplied for review (Claude, DeepSeek, Dola, Gemini, GLM, Grok, Kimi). Figures, gate statuses, and quoted characterizations are attributed to their source assessments; the central-estimate ranges in §4.1 and the consolidated reading in §7 are the synthesis's own, and should be revisited against the signals in §6. The two assessments not included in the batch are outside the scope of this document.*