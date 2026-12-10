# Mitosis (Cell Framework): End-Game Prediction — Durable State & Network Boundary

**Subject:** `https://github.com/simon-m-lee/cell`  
**Author of the framework:** Lee Man Hoi Simon  
**Prior forecasts:** *End-Game Prediction* (against `1.0.0-rc.5`); *Follow-Up End-Game Prediction* (against umbrella `1.0.0-rc.9` / Mitose introduction); *End-Game Prediction — Stable Line* (against `mitosis` `2.2.1` / `cell` `1.1.0`); *End-Game Prediction — Causal Replay & Flutter Bindings* (against `mitosis` `3.0.0` / `cell` `2.0.0`)  
**Status of the codebase reviewed:** umbrella monorepo “Mitosis” at stable `mitosis` `3.4.0`; published layers `cell` `3.1.1` (Causal Replay + Pulse serialization + unified async error pulses), `cell_flow` `1.3.1`, `cell_tissue` `3.0.1` (Tissue serialization); network boundary `cell_skin` `1.1.2`; durable-state family `cell_memory` `1.0.3` + `cell_memory_firebase` `1.0.2` + `cell_memory_sqlite` `0.1.1` + `cell_tissue_memory` `0.1.2`; Flutter surface `cell_flutter` `2.0.0` plus expanded companions (`cell_flutter_persistence` `1.0.0`, `cell_flutter_router` `1.0.0`, `cell_flutter_lints` `1.2.0`, `cell_flutter_audit` `0.1.4`, `cell_flutter_devtools` `0.2.0`, migration shims)  
**Trigger for this note:** the first stable public delivery of the durable-state family and the continued maturation of the network boundary, serialization, and Flutter 2.0 ecosystem after Causal Replay  
**Document type:** architectural forecast, not a product endorsement  
**Date:** 2 December 2026

---

## 1. What actually shipped after the Causal Replay note

The prior note identified Causal Replay (the durable, hash-chained pulse trail inside `cell` 2.0.0) and the first-party Flutter bindings as the decisive unpaid items that converted the forensic thesis from live-graph claim to recoverable artefact. Both had landed. What has arrived since is the next layer of that thesis: persistence that can survive process death, and a network membrane that can carry the same pulses across process and machine boundaries.

Between `mitosis` `3.0.0` / `cell` `2.0.0` and `mitosis` `3.4.0` / `cell` `3.1.1` the repository still did not invent a fourth core scale of the organism. It operationalized durability and distribution as packages that ride the existing graph.

- **Durable-state family.** `cell_memory` `1.0.3` introduces `MemoryCell`: a cell that keeps the latest accepted value under a stable identity and writes through to a `MemoryStore` backend. Backends include pure in-memory, file (`cell_memory_io`), Firestore (`cell_memory_firebase` `1.0.2`), and SQLite (`cell_memory_sqlite` `0.1.1`, Flutter-oriented with cross-process CAS and native TTL). The contract supports compare-and-swap revisions, generation guards, immediate / debounced / explicit write-through, and replay without write-back. `cell_tissue_memory` `0.1.2` extends the same store to governed collections (`TissueList`, `TissueSet`, `TissueMap`, `TissueQueue`, `TissueValue`) with entity-aware hydration and optimistic concurrency. This is the persistence the earlier notes called `cell_memory` or equivalent. It is not a generic snapshot store; it is a governed write-through that preserves identity and can be replayed.

- **Network boundary.** `cell_skin` `1.1.2` (first public at 1.1.0 under mitosis 3.3.0) is the membrane. The wire protocol is a `Pulse<WireMessage>` stream. The boundary itself is four cells (ingress → router → target → egress/outbound) composed from framework primitives. It ships a binding table with exposure whitelist, strict cursor and idempotency semantics, receipt-preserving routing, `RestAdapter` (REST + SSE), `McpAdapter` (MCP tools), ledger/egress streams, and a cell-shaped client surface (`SkinClient`, `RemoteClient`, `ManifestCell`, `LedgerCell`, `EgressCell`). The skin does not invent a second protocol; it carries pulses. Authentication, authorization, and compliance remain outside the package—explicitly noted as application responsibilities.

- **Serialization and observation hardening.** Pulse serialization (`encodePulse` / `decodePulse`, strict and lenient modes) and Tissue serialization (`encodeTissue` / `decodeTissue` with per-shape factories) landed earlier in the 2.1 / 1.2 line and are now stable. `cell` 3.0.0 introduced the sealed `PulseObservation` hierarchy (`PulseProgress | PulseComplete | PulseError`) on a canonical `onObservation` channel, with breaking removal of the older per-pulse callbacks. `cell` 3.1.x completed the unified async error taxonomy: `fromFuture`, `fromStream`, and `asyncMap` emit `'error'` type pulses retained for late subscribers.

- **Flutter 2.0 family.** `cell_flutter` `2.0.0` stabilizes the hooks layer, unifies async error propagation, adds form federation (`CellFormController`), animated and stream adapters, and expanded test helpers. Companions mature: persistence and router reach 1.0.0, lints 1.2.0, audit-trail UI and DevTools extension continue, and migration shims (`cell_flutter_compat`, `cell_flutter_migration`) appear. A live kiosk-twins demo exercises the full stack (Cell + Flow + Tissue + Skin + Memory / Firebase) with restart-and-restore behaviour.

- **Process surface continuous.** Mitose pipeline remains at 2.2 (step-by-step and autonomous modes, residual ledgers, AI Agent Guide blocks, seam tests). `cell_organ` has not returned as a public package. Popularity remains negligible (zero likes, low download counts on pub.dev). The umbrella version now tracks the package set rather than the Mitose pipeline version.

The cathedral now has a recoverable memory that can leave the process, a membrane that can carry pulses outward, serialization that can move the graph, and a Flutter door that can observe the result. Whether any of it is walked through by strangers remains the open question.

---

## 2. Why durable state and the network boundary are the features that matter

The earlier notes treated the forensic thesis as live-graph, then as in-process recoverable trail. Causal Replay made a recorded trail verifiable and forkable inside one process. The memory family makes that trail (or at least its committed values and Tissue collections) able to survive restart and to be restored under the same identity and concurrency rules. A generated Demo’s ledger can now, in principle, be more than paper or an in-memory journal: the books can be written through, the process can die, and the next process can hydrate under optimistic concurrency. That is the difference between an illustration of a ledger and a ledger that can actually run.

The network boundary matters for a different reason. It is the first public package that treats the graph as something that can be exposed rather than only composed locally. Because the wire is still pulses, and because the boundary is itself cells, provenance, receipts, and the causal chain are not stripped at the edge. MCP and REST/SSE adapters give the same surface two practical faces: agent tool-calling and conventional HTTP. The skin is not yet a full mesh across isolates and networks with automatic lineage migration, but it is the membrane the earlier notes predicted would eventually appear. It is selective, not automatic—exactly the discipline the monorepo has shown with aborted packages.

Together they change the empirical tests again:

1. A stranger’s BRD can still become a compiling Demo via Mitose.
2. A generated ledger can now be snapshotted, written through a `MemoryStore`, and restored (or replayed) inside the same causal model—and the trail can, in principle, be exposed over Skin.
3. Additional packages have shipped and stayed: `cell_flutter` (already noted), `cell_skin`, and the memory family. (`cell_organ` remains absent.)

Serialization is the quiet enabler: without `encodePulse` / `decodePulse` and the Tissue codec, neither the wire nor the durable store could carry the graph without inventing a second representation. The AI-facing instrumentation of Mitose remains in place; the new packages give the artefacts that protocol produces places to persist and to travel.

---

## 3. What the prior forecasts got right, and where they drifted

**Right: the product is not Riverpod.** The Flutter 2.0 bindings, audit UI, and DevTools extension still bind to the graph rather than replace it. Honest caveats remain: `Context` is still text, not a compliance program; the skin does not enforce authentication or regulatory regimes; simple flags still do not need a genome.

**Right: the monorepo will keep dividing under discipline.** `cell_organ` stayed unpublished. The new public packages are a membrane and a persistence substrate, not a fourth scale that reinvents the graph. Daughter packages continue to be required to inherit the parent DNA (validation, locks, provenance, pulses).

**Right: cognitive load at the root will not go down.** The root now carries Mitose 2.2, AI Agent Guide infrastructure, Causal Replay guides and CLI, the Flutter family, Skin HowTos, Memory HowTos, serialization documentation, and the accumulating prediction cabinet. The repository remains a writing and verification system that compiles Dart and Flutter.

**Drift corrected: durable state arrived.** The prior notes correctly identified its absence as the barrier between illustrations and ledgers that can survive contact with the real world. It has arrived, with the expected constraints (stable identity, CAS revisions, replay without write-back, Tissue-aware hydration). Whether it is used outside the author’s own demos and the kiosk-twins example is still unproven.

**Drift corrected: a network boundary arrived.** The medium- and long-term language of mesh across isolates and networks is no longer purely aspirational. Skin is public, carries pulses, and offers both REST and MCP faces. It is not yet a transparent multi-isolate or multi-runtime fabric; it is a deliberate membrane.

**Still open:** evidence that a stranger can run Mitose to a closing residual ledger without the author in the loop; evidence that external Demos exercise Causal Replay, Memory write-through, or Skin exposure; any published cost model; and the continued absence of a relations layer (`cell_organ`) or a true mesh that migrates lineage automatically. Popularity remains the binding constraint.

---

## 4. Revised end-game prediction

The end game is no longer only a layered platform with a durable in-process trail and a widget surface. After the memory family and the network boundary it is that platform **with a trail that can leave the process, a membrane that can carry pulses to remote consumers and agents, and serialization that makes both possible without a second representation**.

### Near term (through continued 3.x stability)

The decisive proof is no longer “does the durable pulse exist?” or “does a Flutter binding exist?” It is **whether an external operator’s Mitose-generated Demo produces a ledger that can be verified, written through a MemoryStore, restored after restart, and (optionally) exposed over Skin—by someone who did not write the Demo**.

If an outside operator can run Mitose on a stranger’s BRD, obtain a compiling Demo whose residual ledger closes, snapshot or write-through the pulse trail / Tissue collections, restart and hydrate, and (if the requirement needs it) bind a Skin client, all without the author editing the WalkThrough, Mitosis has both a distribution channel and an operational forensic substrate that can survive process and network boundaries. That closes the Tuesday/Thursday test more tightly than before.

If the memory surface and Skin are used only in the author’s own verification suite and the kiosk-twins demo, then the new features remain private cathedral equipment. The root README will read like a platform with causal replay, durable state, a network boundary, and Flutter bindings. The working set will remain a solo maintainer and a set of illustrations that now have better paper, a widget door, a restart path, and a wire.

Secondary near-term work: keep the Memory and Skin contracts tight enough that agents and humans do not treat them as generic snapshot or RPC layers; decide whether `cell_organ` ever becomes public; and either grow the Flutter companions or keep them thin.

### Medium term

Two paths remain visible. The arrival of durable state and the network boundary shifts their relative likelihood only modestly; the binding constraint is still external use.

**Path A — method and substrate become product.** Mitose artefacts continue as the onboarding surface. Causal Replay and Memory are used to snapshot, restore, and survive restart on generated ledgers. Skin is used where the requirement needs a remote or agent-facing surface. New organs ship only when a HowTo-Mitose-* file and an AI Agent Guide can place them without inventing APIs. The Flutter bindings become the default way teams that already need the graph also need widgets. The framework is used as a coordination layer for Dart services (and now Flutter clients) that already needed transactions, deputies, an audit trail that can be restored, a way to expose that trail, and a way for agents to extend the trail without laundering requirements.

**Path B — features outrun use.** Guides, AI Agent Guide blocks, replay documentation, Memory HowTos, Skin HowTos, and Flutter examples keep accumulating. Replay, Memory, and Skin are exercised mainly by the author’s tests and demos. Organ remains private. Adoption stays flat. The project becomes the most carefully annotated, machine-readable, replayable, persistable, and network-exposable unused graph in Dart.

Path A no longer requires the durable pulse or the membrane as prerequisites; it requires that both be used by someone other than their author.

### Long term

The strategic bet is now more fully cashed in source, still uncashed in adoption.

Then: *if software systems — especially agentic ones — are going to be asked why they acted, the expensive architecture is “the signal is the audit record.”*

Now: *the signal can be the audit record, the record can be verified and replayed, the committed state can survive restart under the same identity, the record can be serialized and carried across a membrane to remote consumers or MCP tools, and the same record can be observed from a Flutter widget.* A requirement that never became a BRD still cannot be traced. A WalkThrough that was never assessed against an executed Demo and a residual ledger is still a pulse that never existed. Mitose remains the attempt to make the development graph as causally closed as the runtime graph. Causal Replay, Memory, serialization, and Skin make the runtime graph’s closure recoverable, durable, and exposable.

If the loop closes externally, Mitosis becomes a substrate for governed multi-agent construction and operation that can also be rendered, replayed, persisted, and reached over the network: tool use, compensation, restricted views, collection invariants, residual evidence from the BRD, and a durable trail that can be restored and displayed. That is the shape the earlier notes already saw, now with the missing operational pieces present in source.

If it does not close, the failure mode is sharper still. Isolation levels and `Context` still look like a compliance program and still are not one. Mitose still looks like an AI software factory and still is not one. Causal Replay, Memory, and Skin will look like a forensic and distribution product and still will not be used as one. The lexicon will have grown a German verb, AI Agent Guide blocks, a replay library, Flutter widgets, a skin, and a memory family. The proofs will not have.

Predicted steady state, revised:

- It will still not displace Riverpod or Bloc on typical Flutter screens. The bindings make that non-goal explicit rather than accidental.
- It is more reachable than at the 3.0 line as a specialized backend and coordination layer, *if* Mitose can be run by someone other than Simon and the replay / memory / skin surfaces are exercised on external ledgers.
- It is now most interesting where an organization already needs both an auditable runtime *and* an auditable, agent-operable, replayable, persistable, and optionally remote way to extend that runtime—and, optionally, to observe it from Flutter. That remains a smaller market than “state management.” It is a more coherent one.
- Additional packages will still arrive under the mitosis metaphor. The continued privacy of `cell_organ` and the public status of Skin and Memory show that arrival is selective. Cognitive load will continue to live at the repository root.
- The metaphor continues to do its work. Memory is the part that tries to make the copied chromosome survive outside the original cell; Skin is the part that tries to let daughter graphs remain in causal contact. Elegance is still not evidence.

Predicted failure mode, revised: the pipeline, the AI-facing instrumentation, the replay library, the Flutter bindings, the memory family, and the network boundary become the product, and the product remains unrunnable or unused by strangers. A framework that requires an AI agent, a BRD template, three layer HowTos, residual ledgers, a replay journal, a MemoryStore, a Skin binding table, and a human (or delegated) gate to produce a counter that can also be displayed in Flutter, restarted, and optionally reached over MCP has not reduced complexity. It has relocated it into process, verification, persistence configuration, and membrane setup. Process without a second maintainer, a second successful external Demo that exercises replay and memory, or a durable trail that is actually restored by someone else is still a private cathedral—only now with a liturgy, machine-readable rubrics, a replay engine, a front door, a restart path, and a wire.

---

## 5. Closing judgment

At rc.5, Simon was building an organism. At rc.9, he was writing the instructions for how that organism is allowed to divide. At the stable 2.2 line, he instrumented those instructions for agents. At `mitosis` 3.0.0, he gave the organism a recoverable memory and a way to be seen from Flutter. At `mitosis` 3.4.0, he gave that memory the ability to leave the process and gave the organism a membrane that can carry its pulses to remote consumers and agents.

Cell, Flow, and Tissue are still the first three tissues. Mitose is still the mitotic spindle. Causal Replay is the mechanism that tries to make the copied chromosome recoverable. Memory is the mechanism that tries to make it durable across restarts. Skin is the mechanism that tries to let it remain in causal contact across a network boundary. `cell_flutter` remains a binding, not a fourth tissue. `cell_organ` remains an aborted or deferred division.

The framework still feels over-engineered for typical use, and it is still over-engineered for typical use *by design*. That judgment does not change. What changes is that the empirical tests the earlier notes set can now be run more completely in source:

1. A stranger’s BRD becomes a compiling Demo whose residual ledger closes, without the author editing the WalkThrough in private.
2. A generated ledger can be snapshotted, written through a MemoryStore, restored after restart, and replayed inside the same causal model—and can, in principle, be exposed over Skin.
3. Additional packages ship once, carry the appropriate surface (AI Agent Guide and/or HowTo placement), and are not immediately removed. (`cell_flutter`, `cell_skin`, and the memory family have done so; `cell_organ` has not.)

Until the first of those is demonstrated by someone other than the author, and until the second is exercised on a ledger the author did not generate, Mitosis remains what the earlier notes said it was: a causally ambitious runtime whose genome is complete enough to copy, whose mitotic spindle has been instrumented for agents, whose trail can now be recovered, persisted, serialized, and exposed, and which is not yet proven to copy faithfully outside the cell that wrote it.

---

*Document prepared as an architectural forecast. All observations are derived from the public repository state as of the stable `mitosis` 3.4.0 / `cell` 3.1.1 line (durable-state family, network boundary, Flutter 2.0, and serialization).*
