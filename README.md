# Mitosis

> **The Cell Framework.** One reactive graph. Layered state, orchestration, application, network boundary, and durable state. Zero broken causal chains.

[![License](https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-blue.svg)](https://github.com/simon-m-lee/cell/blob/master/LICENSE)
[![Dart SDK](https://img.shields.io/badge/dart-%3E%3D3.5.0%20%3C4.0.0-blue.svg)](https://dart.dev)
[![Status](https://img.shields.io/badge/status-3.2.0--stable-green.svg)](#-project-status--cadence)
[![Melos](https://img.shields.io/badge/maintained%20with-melos-f700ff.svg)](https://github.com/invertase/melos)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](#-contributing)

**Mitosis** is a reactive application framework for Dart that treats state, events, and their **causal history** as one coherent, observable graph. It is an umbrella monorepo built from three core layers — **cell** (state and events), **cell_flow** (orchestration), and **cell_tissue** (application collections) — plus a **network boundary** (`cell_skin`), **durable state** (`cell_memory`), and a Flutter binding family. The packages scale from a single reactive value to a fully governed application without dropping the audit trail.

Mitosis is designed for systems where *why something happened* matters as much as *what happened*: financial and transaction-heavy software, security-sensitive services, audit-bound enterprise applications, real-time coordination, and increasingly, autonomous and multi-agent systems.

> **The Mitose pipeline.** The [`guide/mitose/`](guide/mitose/HowTo-Mitose.md) directory ships an AI-executable orchestration script that practices **Precision Software Engineering**: a stated design requirement is carried into running behavior, recorded, explicit, bounded, checkable, traceable, and verifiable. It runs **step-by-step** with one human decision at each gate, or in **autonomous mode** ("Mitose autonomous") where the user opts in once after the BRD exists and the agent runs the rest of the pipeline unattended with every decision tagged and reported. See [Precision Software Engineering](#-precision-software-engineering) and [The Mitose Pipeline](#-the-mitose-pipeline).

---

## Table of Contents

- [About the name](#-about-the-name)
- [The three core layers](#-the-three-core-layers)
- [Network boundary and durable state](#-network-boundary-and-durable-state)
- [Flutter bindings](#-flutter-bindings)
- [Precision Software Engineering](#-precision-software-engineering)
- [AI-assisted coding](#-how-mitose-differs-from-other-ai-assisted-coding)
- [The Mitose Pipeline](#-the-mitose-pipeline)
- [Repository Layout](#-repository-layout)
- [Architecture](#-architecture)
- [Design Principles](#-design-principles)
- [Quick Start](#-quick-start)
- [Development Commands](#-development-commands)
- [Documentation Map](#-documentation-map)
- [Project Status & Cadence](#-project-status--cadence)
- [Vision & Roadmap](#-vision--roadmap)
- [Honest Caveats](#-honest-caveats)
- [Contributing](#-contributing)
- [License](#-license)
- [Authors](#-authors)
- [Links](#-links)

---

## 📛 About the name

The project was previously known as the **Cell Framework**. The umbrella is named **Mitosis**; the API keeps its original, fixed type vocabulary (`Cell`, `Pulse`, `Receptor`, `Nucleus`, `Synapses`, `Deputy`, `Tissue`, `Skin`). Those are proper names in the API — each has a precise mechanical definition in its package — and the documentation on this page describes what every layer does in plain terms:

- every change is a **Pulse** — an immutable message that carries the value, its provenance, and its context;
- every propagation **preserves the causal chain** — you can always ask *who*, *why*, *under which authority*, and *what happened downstream*;
- every package built on the core — Flow, Tissue, Skin, Memory, and beyond — **inherits the same validation, governance, and traceability** rather than re-inventing it.

The rename from the Cell Framework reflects the move from "a reactive state library" to a broader ambition: a **causally intelligible runtime** for composing complex reactive systems.

---

## 🧱 The three core layers

Mitosis is organized into three layers. Each layer is a separate package with a single, well-scoped responsibility — and each depends on the layer below it.

| Layer | Package | Version | Responsibility |
|---|---|---|---|
| **Core** | [**cell**](https://github.com/simon-m-lee/cell/tree/master/packages/cell) | `3.1.0` | Reactive primitives (`Cell`, `Pulse`, `Receptor`, `Nucleus`, `Synapses`), validation gates (`TestCell`), authority context (`Context`), deputies, transactions, the causal integrity engine, **Causal Replay** (effect journals, hash-chained ledgers, replay engine, what-if forks, governance replay, `cell-replay` CLI), **Pulse serialization** (`encodePulse` / `decodePulse`, strict & lenient modes), and the **unified async error pulses** (`fromFuture` / `fromStream` / `asyncMap` failures emit `type: 'error'`). |
| **Orchestration** | [**cell_flow**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flow) | `1.3.1` | 100+ Rx-shaped operators (`map`, `filter`, `debounce`, `throttle`, `switchMap`, `mergeMap`, `zip`, `retry`, `bufferCount`, …) as `FlowInstruction`s compiled into the *same* Cell graph — no translation layer; ships an official **Agent Skill** (`skills/cell-flow-operators/`). |
| **Application** | [**cell_tissue**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_tissue) | `3.0.1` | Governed reactive collections (`TissueList`, `TissueSet`, `TissueMap`, `TissueQueue`, `TissueValue`) with validation, read-only views, deputies, capacity/backpressure, async mutations, and **Tissue serialization** (`encodeTissue` / `decodeTissue`, per-shape `fromJson` factories). |

**Key point:** the graph, locking, validation, and provenance live in **cell**. Flow only decides *which* events leave and *when*. Tissue decides *where they are recorded and under which invariants*. The layers compose without duplicating governance.

**Transactions are foundation, not add-on.** `Cell.transaction` (buffered multi-cell atomic commits) and `Cell.txApply` (staged commands with Saga compensation and rollback) ship in the core `cell` package. Flow pipelines and Tissue collections inherit them because they run on the same graph — a feature set most reactive frameworks do not offer.

---

## 🌐 Network boundary and durable state

Two further packages are part of the Mitosis framework:

| Package | Version | Responsibility |
|---|---|---|
| [**cell_skin**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_skin) | `1.1.2` | The **network boundary** between a Cell graph and remote consumers. The wire protocol is a `Pulse<WireMessage>` stream; the boundary itself is four Cells composed from framework primitives (ingress → router → target → egress/outbound). Ships a binding table (`(cellId, functionName)` → live Dart closure), exposure control, cursor and idempotency semantics, receipt-preserving routing, `RestAdapter` (REST + SSE) and `McpAdapter` (MCP tools), ledger/egress streams, and the cell-shaped client surface (`SkinClient`, `RemoteClient`, plus the `ManifestCell` / `LedgerCell` / `EgressCell` compositions). |
| [**cell_memory**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_memory) | `1.0.1` | **Durable state** for the Cell graph. `MemoryCell` is a `Cell` that keeps the latest accepted value under a stable id and writes it through to a `MemoryStore` backend (in-memory or file, with compare-and-swap revisions, generation guards, immediate/debounced/explicit write-through, and replay without write-back). Pure Dart and web-safe core; the `dart:io` file store lives in a separate `cell_memory_io.dart` library. |
| [**cell_memory_firebase**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_memory_firebase) | `1.0.0` | Firestore-backed `MemoryStore`: the same `MemoryCell` runtime with the envelope and revisions persisted to Cloud Firestore. |
| [**cell_memory_sqlite**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_memory_sqlite) | `0.1.0` | SQLite-backed `MemoryStore` for Flutter apps, with cross-process compare-and-swap and native TTL via `sqflite`. |
| [**cell_tissue_memory**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_tissue_memory) | `0.1.0` | **Durable Tissue persistence**: `MemoryTissue` links a governed collection (`TissueList`, `TissueSet`, `TissueQueue`) or scalar (`TissueValue`, `TissueMap`) to a `MemoryStore` with entity-aware hydration and optimistic concurrency. |

Together with the core layers they cover the full application shape: state and events (`cell`), orchestration (`cell_flow`), collections (`cell_tissue`), durable tissue snapshots (`cell_tissue_memory`), the wire (`cell_skin`), and restart-safe values (`cell_memory` with in-memory, file, Firestore, and SQLite stores).

Companion packages in the workspace: `cell_memory_live_demo` is a repository-private Flutter demo (Kiosk Twins) that exercises cell, cell_flow, cell_tissue, cell_skin, and cell_memory together.

---

## 📱 Flutter bindings

The umbrella ships Flutter packages alongside the framework layers:

| Package | Version | Role |
|---|---|---|
| [**cell_flutter**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter) | `2.0.0` | Flutter widget bindings (`CellBuilder`, `CellSelector`, `CellValueBuilder`, `CellAsyncBuilder`, `CellListener`, error boundary, `CellListView`, `CellFormController`, the `CellAnimatedBuilder` / `CellStreamBuilder` adapters, the hooks layer, and a full test surface in `package:cell_flutter/testing.dart`). 2.0 adds the unified async error propagation and the stabilized hooks layer. |
| [**cell_flutter_persistence**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_persistence) | `1.0.0` | Durable state for `cell_flutter`: `CellPersistenceAdapter`, SharedPreferences/in-memory adapters, `PersistedCell` (encryption adapter path documented). |
| [**cell_flutter_router**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_router) | `1.0.0` | `go_router` bridge: route state as a reactive cell (`CellRouterState`, `CellRouterStateMirror`, `CellRouterScope`, `useCellRouter`). |
| [**cell_flutter_audit**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_audit) | `0.1.4` | Audit trail UI for the `ApplyReceipt` ledger: `AuditTrailView`, `AuditTrailController`, `AuditTrailExporter`, `AuditEntryTile`. |
| [**cell_flutter_devtools**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_devtools) | `0.2.0` | DevTools extension: the live `ApplyReceipt` ledger as a filterable timeline inside Flutter DevTools (`registerCellDevTools`). |
| [**cell_flutter_lints**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_lints) | `1.2.0` | Custom lint rules guarding the `cell_flutter` anti-patterns — eight rules including the 2.0-pattern guards (`cell_prefer_form_controller`, `cell_prefer_pump_cell_async`, `cell_keyed_diffing_list`, `cell_compat_dual_import`). |
| [**cell_flutter_compat**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_compat) | `2.0.0` | Temporary bridge restoring the 1.x import shape (main barrel + DevTools symbols) for the 1.2.0 → 2.0.0 migration window. |
| [**cell_flutter_migration**](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_migration) | `1.0.0` | Migration codemods for 1.2.0 → 2.0.0 (devtools import split, `recordErrorPulses`) with a review-first diff CLI and fixture suite. |

---

## 🎯 Precision Software Engineering

**Precision Software Engineering** is to software what precision engineering is to a manufactured part. A stated design requirement is carried into running behavior. Every step is recorded, explicit, bounded, checkable, traceable, and verifiable. A later change, expansion, or update follows the same path, so the cycle is predictable.

**Precision is not perfection.** The word is borrowed from machining, where precision does not mean flawless; it means a tolerance is specified and then measured against. Mitosis does not promise bug-free software. No framework can, because defects also come from wrong requirements, ambiguous wording, and the environment. The aim is that defects are harder to introduce, easier to find, and never anonymous: when something goes wrong, you can say what was asked, where it was placed, under whose authority it changed, and what evidence says it works.

The Mitose pipeline is the working expression of that idea. It has six components and no seventh; three properties follow from them:

| Quality | What makes it true here |
|---|---|
| **Recorded** | The BRD, the WalkThrough, the Demo header, and the ledger are the record. A chat is not. |
| **Explicit** | Permanent identifiers, a parameter register, a seam sentence, a layer map. |
| **Bounded** | Placement rules, Real-desk deferrals, one stem per desk. Invented fields are marked. |
| **Checkable** | The constraint, provenance, and boundary groups fail the suite. A stated rule is not enough. |
| **Traceable** | Impact, coverage, and evidence are traced by permanent identifier. Unknown is treated as affected. |
| **Verifiable** | One ledger line per identifier, from an executed test. Reading the code is not Verified. |
| **Changeable** | A numbered change file. The requirements difference is confirmed first. An old acceptance does not survive. |
| **Expandable and updatable** | A new requirement is a new identifier. An amended one keeps its identifier. The same gates run again. |
| **Predictable** | The same path, the same gates, and the same fail-closed groups on every build and every later change. |

---

## How Mitose differs from other AI-assisted coding

Most AI-assisted coding, including vibe coding, treats a prompt as sufficient intent and a plausible run as sufficient acceptance. That loop is fast, and it is a reasonable way to explore a sketch. It is not a procedure for a requirement that must later be audited, changed, or shown to match what was asked. Mitose 2 uses the same kind of model. It does not use it the same way.

| Aspect | Typical AI-assisted coding, including vibe coding | Mitose 2 |
|---|---|---|
| Source of intent | A chat prompt, revised until the output looks right | A Business Requirements Document. A prompt is not the artifact |
| When code is written | As soon as the prompt can generate | Only after the WalkThrough is accepted |
| Placement | Chosen by the model, or by taste in the prompt | Chosen by the Cell, Flow, Tissue, Skin, and Memory guides |
| Constraints | Stated in the prompt, if at all | Grepped and executed. A broken rule fails the suite |
| Validation | Added if a failure is noticed | Sits at the boundary, or is explicitly deferred |
| What counts as done | The program appears to do the thing | One ledger line per requirement, from an executed test |
| Change | A further prompt, which may rewrite the requirement | A numbered change file. An old acceptance does not survive |
| Invented facts | Thresholds and rules appear in the code and are then treated as given | Invented fields are marked. A missing parameter stays Blocked |
| Suitable for | A sketch, a spike, a first look at an idea | A requirement that must be traced, changed under control, and shown to match what was asked |

Vibe coding optimises for a fast first running version. Mitose 2 optimises for a small, measurable, attributable gap. A team may use the first to find the requirement, and the second once the requirement is worth keeping.

---

## 🧪 The Mitose Pipeline

**From a business requirement to a Mitosis solution, with an AI prompt agent as the operator.**

The umbrella repository ships the **Mitose pipeline 2.2** in [`guide/mitose/`](guide/mitose/HowTo-Mitose.md): a set of AI-executable scripts with two run modes — the interactive **step-by-step** mode, and the opt-in **autonomous** mode in which the agent runs the pipeline to the end without interruption. A user provides a business requirement, and an AI prompt agent follows [`guide/mitose/HowTo-Mitose.md`](guide/mitose/HowTo-Mitose.md) to build a solution on the framework packages — **cell** (state and events), **flow** (orchestration), **tissue** (collections), plus **skin** (network boundary) and **memory** (durable state) where the requirement calls for them — and to write the project documents that go with it, including a residual ledger of executed evidence.

> ⚠️ **Honest scope.** The AI-executable scripts in [`guide/mitose/`](guide/mitose/HowTo-Mitose.md) are **agentic tooling, not a validated code-generation service**. Output quality depends on the model (best to select a model which is built for agentic coding), the uploaded guide files, and the quality of the BRD. Treat every generated BRD, WalkThrough, Demo, ARCHITECTURE, and FEATURES as a first draft, and review it against the layer HowTos and live pub.dev APIs before relying on it.

### Designed for AI coding agents

The framework itself is designed to be operated by an AI coding agent, and the
**AI-facing API discovery** surface is built in throughout `cell`, `cell_flow`,
`cell_tissue`, `cell_skin`, and `cell_memory`. Every top public symbol carries a
machine-readable `### AI Agent Guide` block — layer, when to use / when NOT to
use, a pinned `Live signature:`, sibling disambiguation, a guide pointer, and a
minimal compilable example — and each package ships a verification surface
around those blocks:

| Surface | What it gives the agent |
|---|---|
| `lib/doc/api_chooser.dart` | A generated, pub.dev-rendered "BRD sentence → factory / operator / book" decision matrix. |
| `tool/ai_preflight.dart` | A one-line check that every `Live signature:` pin matches the resolved package version. |
| `tool/generate_ai_examples.dart` + `test/ai_guide_examples_test.dart` | Every doc-comment example is compiled (`dart analyze`) and executed in CI. |
| `test/seam_test.dart` | The Mitose seam rules (`TestCell` vs `TestTissue`; no Tissue writes inside instructions) fail the package's own suite. |
| `tool/ai_failure_log.dart` + `tool/ai_failure_log.jsonl` | Structured AI failure records feeding the LEDGER "Did you try this?" feedback loop. |

The point: an agent can reliably **architect** — pick the right layer,
factory, operator, and seam — and **generate code** that compiles against the
live API instead of guessing from memory. The normative spec is
[`packages/cell/CONTRIBUTING-AI-DOC.md`](packages/cell/CONTRIBUTING-AI-DOC.md);
each package README opens with its own "AI agents start here" section.

### How it runs (step-by-step)

The agent follows the pipeline in order, with one human decision at each gate:

1. **BRD gate (B1)** — a Business Requirements Document must exist before anything else. The user can upload a filled `<stem>-BRD.md`, fill the offline template, take the guided interview, or paste a short requirement for the agent to draft.
2. **WalkThrough** — the agent follows `WalkThrough-AI-Generator.md`, consulting the layer HowTos, and writes `<stem>-WalkThrough.md`. A short comprehension check (C1) is offered before acceptance. Skipping is allowed.
3. **Demo** — only after acceptance, the agent generates `<stem>-Demo.dart` and `<stem>-test.dart` together. Decision logic stays importable. `Cell.txApply` on Tissue is the atomic commit; `Cell.transaction` is not used.
4. **Assessment** — the agent revisits the WalkThrough against the Dart file and fills Demo Assessment (§5.12) and Recommendations. It then offers three choices for any recommendation: as a Change (CHANGE path), in place, or skip.
5. **Residual ledger** — on request, the agent writes `<stem>-LEDGER.md` from the `LEDGER` lines printed by the test file's BRD group. Verified requires an executed run. Blocked rows carry a mitigation plan.
6. **ARCHITECTURE & FEATURES** — offered last and generated only on request, from the running Demo and the filled WalkThrough. They must not treat a Blocked or Unverified row as handled.

### Autonomous mode

After a filled BRD exists, the user can opt in **once** at gate A1 — say **"Mitose autonomous"** — and the agent runs the rest of the pipeline to the end without interruption or further input:

- Every later gate becomes a **recorded automatic decision**. Open questions, thresholds, and rule precedence are decided by the agent and tagged `[AI DECIDED — autonomous]`; residual acceptance is recorded as a delegation, never as the user's own approval.
- The comprehension check is **skipped**. The agent ensures a Dart runtime, adds the framework packages it needs, implements the WalkThrough in full, and writes and tests a Demo that covers every testable BRD requirement ID.
- Guardrails stay in force: autonomy starts **only after the BRD exists**, never applies to change mode, never overwrites an existing file, never marks a row Verified without an executed run, and stops and reports instead of asking when a required script or HowTo cannot be read. The final report lists every autonomous decision.

### What the pipeline produces

```text
<stem>-BRD.md
<stem>-WalkThrough.md
<stem>-Demo.dart
<stem>-test.dart
<stem>-LEDGER.md
<stem>-COMPREHENSION.md
<stem>-ARCHITECTURE.md
<stem>-FEATURES.md
<stem>-CHANGE-<nnn>.md   (change mode only)
```

Every generated file carries `Version: MAJOR.MINOR.PATCH` and `Supersedes:` in its name plate. Later steps resolve only the latest version.

### The guide scripts

| Script | Role |
|---|---|
| [`HowTo-Mitose.md`](guide/mitose/HowTo-Mitose.md) | Orchestration 2.2 — runs the whole pipeline, step-by-step or autonomous (§15). |
| [`HowTo-Mitose-Cell.md`](guide/mitose/HowTo-Mitose-Cell.md) | Where a requirement lands in the **Cell** layer. |
| [`HowTo-Mitose-Flow.md`](guide/mitose/HowTo-Mitose-Flow.md) | Where a requirement lands in the **Flow** layer. |
| [`HowTo-Mitose-Tissue.md`](guide/mitose/HowTo-Mitose-Tissue.md) | Where a requirement lands in the **Tissue** layer. |
| [`BRD-AI-Interview.md`](guide/BRD-AI-Interview.md) | Guided interview that writes `<stem>-BRD.md`. |
| [`Business_Requirements_Document.md`](guide/Business_Requirements_Document.md) | Offline BRD template 2.0. |
| [`WalkThrough-AI-Generator.md`](guide/WalkThrough-AI-Generator.md) | Generates `<stem>-WalkThrough.md`. |
| [`LEDGER-AI-Generator.md`](guide/LEDGER-AI-Generator.md) | Generates `<stem>-LEDGER.md` from the test report. |
| [`COMPREHENSION-AI-Generator.md`](guide/COMPREHENSION-AI-Generator.md) | Comprehension checks and decision log. |
| [`CHANGE-AI-Generator.md`](guide/CHANGE-AI-Generator.md) | Change mode; writes `<stem>-CHANGE-<nnn>.md`. |
| [`ARCHITECTURE-AI-Generator.md`](guide/ARCHITECTURE-AI-Generator.md) | Generates `<stem>-ARCHITECTURE.md`. |
| [`FEATURES-AI-Generator.md`](guide/FEATURES-AI-Generator.md) | Generates `<stem>-FEATURES.md`. |

Every document-generation step follows the individual generator named directly by [`HowTo-Mitose.md`](guide/mitose/HowTo-Mitose.md) (pipeline v2.2 removed the separate master generator). This applies in both step-by-step and autonomous mode — a document produced without following its named generator is invalid (Rule 25).

Start the pipeline by opening [`guide/mitose/HowTo-Mitose.md`](guide/mitose/HowTo-Mitose.md) with an AI prompt agent, or by saying "Mitose" / "run Mitose" in chat. For an existing solution say "Mitose change". Once a filled `<stem>-BRD.md` exists, say **"Mitose autonomous"** to opt in once and run the rest of the pipeline unattended.

### Start in one paste

If your AI chat tool does not auto-load the repository, paste this and replace the last line:

```text
Read guide/mitose/HowTo-Mitose.md and run the Mitose pipeline.
The repository is the cell workspace.
My business requirement is: <paste your requirement here>
```

In an agentic IDE (Copilot, Codex, Cursor, …), just open the repository and say "Mitose" — [`AGENTS.md`](AGENTS.md) tells the agent what to do.

### Try a sample BRD

[`example/BRD/`](example/BRD) ships ready-made BRDs from different industries. Read them to get familiar with the BRD format, or hand one to the agent to run the whole pipeline right away. Add "Mitose autonomous" to run the rest unattended once the sample BRD is in place.

```text
Read guide/mitose/HowTo-Mitose.md and run the Mitose pipeline.
Use example/BRD/airport_baggage_handling-BRD.md as the BRD.
```

---

## 📦 Repository Layout

```text
cell/                          # Umbrella monorepo: "Mitosis"
├── guide/                     # AI-facing documentation and the Mitose pipeline
│   ├── mitose/                # Mitose pipeline — AI-executable orchestration scripts
│   │   ├── HowTo-Mitose.md        #   Pipeline orchestration: BRD → WalkThrough → Demo → ARCHITECTURE/FEATURES
│   │   ├── HowTo-Mitose-Cell.md   #   Cell layer placement rules
│   │   ├── HowTo-Mitose-Flow.md   #   Flow layer placement rules
│   │   ├── HowTo-Mitose-Tissue.md #   Tissue layer placement rules
│   │   ├── BRD-AI-Interview.md    #   Guided BRD interview
│   │   ├── Business_Requirements_Document.md
│   │   ├── WalkThrough-AI-Generator.md
│   │   ├── LEDGER-AI-Generator.md
│   │   ├── COMPREHENSION-AI-Generator.md
│   │   ├── CHANGE-AI-Generator.md
│   │   ├── ARCHITECTURE-AI-Generator.md
│   │   └── FEATURES-AI-Generator.md
│   └── WhatIS-*.md            #   AI-facing documentation concepts
├── packages/
│   ├── cell/                  # Core layer — reactive primitives, causal integrity & Causal Replay
│   │   ├── lib/               #   cell.dart, pulse, receptor, nucleus, synapses, replay/…
│   │   ├── example/           #   Runnable demos (state, asyncMap, transaction, replay forensics…)
│   │   ├── guide/             #   HowTo-*.md learning path (incl. HowTo-Causal-Replay.md)
│   │   ├── benchmark/         #   Micro/macro/memory suite, baseline.json, 15% regression gate
│   │   └── test/
│   ├── cell_flow/             # Orchestration layer — 100+ Flow operators
│   │   ├── lib/               #   flow.dart, flow_core, fluent_operator, instruction/
│   │   ├── example/           #   Search, checkout, ICU alarm, batching demos…
│   │   ├── guide/
│   │   ├── benchmark/         #   Per-operator cost pins, baseline.json, 15% regression gate
│   │   └── test/
│   ├── cell_tissue/           # Application layer — reactive collections
│   │   ├── lib/               #   tissue_list, tissue_map, tissue_queue, …
│   │   ├── example/           #   Flow + Tissue seam demos (payments, dispatch, grid)
│   │   ├── guide/
│   │   ├── benchmark/         #   Per-shape mutation/propagation suite, baseline.json, 15% regression gate
│   │   └── test/
│   ├── cell_skin/             # Network boundary — wire protocol, routing, MCP + REST adapters
│   │   ├── lib/               #   cell_skin.dart, binding, router, idempotency, adapters, client
│   │   ├── example/           #   Echo Home demo (scripted agent over a real membrane)
│   │   ├── guide/             #   HowTo-Auth, HowTo-Cursors, HowTo-Egress, HowTo-Start, …
│   │   ├── skills/cell-skin/  #   Agent Skill with the generated decision matrix
│   │   └── test/
│   ├── cell_memory/           # Durable state — MemoryCell + MemoryStore backends
│   │   ├── lib/               #   cell_memory.dart (pure Dart), cell_memory_io.dart (file store)
│   │   ├── guide/
│   │   └── test/
│   ├── cell_memory_firebase/  # Firestore-backed MemoryStore
│   ├── cell_memory_sqlite/    # SQLite-backed MemoryStore (Flutter)
│   ├── cell_tissue_memory/    # Durable Tissue persistence — MemoryTissue over MemoryStore
│   ├── cell_memory_live_demo/ # Repository-private Flutter demo (Kiosk Twins) — publish_to: none
│   ├── cell_flutter/          # Flutter bindings — widgets, hooks, testing surface
│   │   ├── lib/               #   cell_flutter.dart, hooks.dart, testing.dart
│   │   ├── example/           #   Async search + production_app dogfooding app
│   │   │   │                   #   + migration/ (Riverpod / BLoC / Cell reference apps)
│   │   ├── guide/             #   Widget/hooks/migration guides
│   │   ├── benchmark/         #   ValueListenableBuilder / Riverpod / Bloc comparisons
│   ├── cell_flutter_persistence/  # Durable state adapters for cell_flutter
│   ├── cell_flutter_router/       # go_router bridge for cell_flutter
│   ├── cell_flutter_audit/        # Audit trail widgets over ApplyReceipts
│   ├── cell_flutter_devtools/     # DevTools extension (ledger timeline)
│   ├── cell_flutter_devtools_extension/  # Extension web app source (publish_to: none)
│   └── cell_flutter_lints/        # custom_lint rules for cell_flutter anti-patterns
├── demo/                      # Standalone Flutter web demos
│   └── audit_trail/          #   Live "Audit Trail" demo — apply receipts, TestCell gate, txApply undo
├── example/                   # Umbrella demos — (Cell) instruction-side editions
│   ├── card-auth-pipeline(Cell)-*   #   stock-operator FlowInstructionChain
│   ├── grid-demand-response(Cell)-* #   custom GridDecisionInstruction
│   ├── ride-hail-dispatch(Cell)-*   #   custom MatchDecisionInstruction
│   ├── *-BRD.md               #   BRD companions for the (Cell) demos
│   └── BRD/                   #   Sample BRDs by industry — learn the format, or run Mitose right away
├── DEMO_GUIDE-Mitosis.md      # Mitosis demo guide (decision-side learning path)
├── melos.yaml                 # Monorepo scripts (analyze, test, format, build)
├── pubspec.yaml               # Dart workspace definition (pub workspaces)
├── CHANGELOG.md
├── AGENTS.md                  # AI-agent instructions — the "Mitose" trigger
├── AUTHORS
└── LICENSE
```

The repository is managed with **[Melos](https://melos.invertase.dev/)** on top of Dart's native **pub workspaces**.

---

## 🏗️ Architecture

Three layers own the graph; two side packages own the boundary and the disk.

```text
┌──────────────────────────────────────────────────────────────────────┐
│  APPLICATION LAYER  (cell_tissue)                                    │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐                  │
│  │ TissueList   │ │ TissueSet    │ │ TissueMap    │                  │
│  │ (ordered)    │ │ (unique)     │ │ (key-value)  │                  │
│  └──────────────┘ └──────────────┘ └──────────────┘                  │
│  ┌──────────────┐ ┌──────────────┐                                   │
│  │ TissueQueue  │ │ TissueValue  │   Governed collections:           │
│  │ (FIFO/bound) │ │ (scalar)     │   observable · validated ·        │
│  └──────────────┘ └──────────────┘   deputy-able · thread-safe       │
├──────────────────────────────────────────────────────────────────────┤
│  ORCHESTRATION LAYER  (cell_flow)                                    │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  100+ operators: map, filter, debounce, throttle, asyncMap,    │  │
│  │  switchMap, mergeMap, concatMap, exhaustMap, zip,              │  │
│  │  combineLatestWith, groupBy, bufferCount, retry, sample, scan, │  │
│  └────────────────────────────────────────────────────────────────┘  │
│  Decides WHICH events leave and WHEN — nothing more.                 │
├──────────────────────────────────────────────────────────────────────┤
│  CORE LAYER  (cell)                                                  │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Cell, Pulse, Receptor, Nucleus, Synapses, TestCell, Context,  │  │
│  │  Deputy, transactions, causal integrity engine                 │  │
│  └────────────────────────────────────────────────────────────────┘  │
│  Owns the graph, the locks, the validation, and the provenance.      │
└──────────────────────────────────────────────────────────────────────┘
        ▲                                                              ▲
        └────────────  one graph · one causal trail · one rule set  ──┘

  cell_skin   — network boundary: wire protocol, routing, MCP/REST adapters,
                idempotency, cursor semantics, and the cell-shaped client.
  cell_memory — durable state: MemoryCell + stores (in-memory, file,
                Firestore, SQLite), revisions, replay without write-back.
```

**One rule set across every package.** The same graph, locks, validation, and provenance are shared by cell, cell_flow, and cell_tissue — and are used, not duplicated, by cell_skin and cell_memory.

---

## 🧭 Design Principles

These are the non-negotiables that shape every package in the monorepo:

1. **Progressive disclosure.** A counter app needs only `Cell.state`. You should not have to learn `Nucleus`, `TestCell`, or `Synapses` until you need them. Defaults are pass-through and allow-all.
2. **Causal integrity.** Every state transition travels as an immutable `Pulse` that carries what changed, what caused it, and the context/authority under which it occurred. The trail is a property of the graph, not a logging afterthought.
3. **Governance as a gate, not a callback.** Validation (`TestCell`, `TestTissue`) is enforced by the graph before a mutation commits — it cannot be forgotten.
4. **Deputies narrow authority.** Share restricted, read-only, or ephemeral views of the same data (`deputy`, `unmodifiable`) without copying it. A deputy can only *narrow* what the principal allows — never widen it.
5. **Forensic traceability.** Pulses, provenance, and context make systems auditable and reconstructable — a chain of computation you can inspect, not just a final value.
6. **Layered scaling.** Each package is a *scale of composition*, not a feature silo. Higher layers inherit the guarantees of lower layers instead of replacing them — and the boundary and persistence packages ride the same graph.

---

## 🚀 Quick Start

### Prerequisites

- **Dart SDK**: `>=3.5.0 <4.0.0`.
- **Melos**: install globally to manage the monorepo:

```bash
dart pub global activate melos
```

### Using from pub.dev

The umbrella package re-exports the three core layers in one import:

```yaml
dependencies:
  mitosis: ^3.4.0
```

```dart
import 'package:mitosis/mitosis.dart';
```

Prefer the individual packages when you want fine-grained dependencies:

```yaml
dependencies:
  cell: ^3.1.1
  cell_flow: ^1.3.1
  cell_tissue: ^3.0.1
  cell_skin: ^1.1.2          # network boundary: REST + MCP over the graph
  cell_memory: ^1.0.2        # durable values across restarts
  cell_flutter: ^2.0.0       # Flutter apps
```

> ℹ️ These are the stable versions on pub.dev — `mitosis` `3.4.0` together with `cell` `3.1.0`, `cell_flow` `1.3.1`, `cell_tissue` `3.0.1`, `cell_skin` `1.1.2` (the network boundary), the durable-state family (`cell_memory` `1.0.1`; `cell_memory_firebase` `1.0.0`, `cell_memory_sqlite` `0.1.0`, `cell_tissue_memory` `0.1.0`), and the `cell_flutter` family (`cell_flutter` `2.0.0`; `cell_flutter_persistence` `1.0.0`, `cell_flutter_router` `1.0.0`, `cell_flutter_lints` `1.2.0`, `cell_flutter_audit` `0.1.4`, `cell_flutter_devtools` `0.2.0`, plus the `cell_flutter_compat` `2.0.0` shim and `cell_flutter_migration` `1.0.0` codemods).

Each framework package ships an official **Agent Skill** for AI coding
agents — install them with `dart run skills@ get cell`,
`dart run skills@ get cell_flow`, `dart run skills@ get cell_tissue`,
`dart run skills@ get cell_skin`, `dart run skills@ get cell_memory`,
`dart run skills@ get cell_memory_firebase`,
`dart run skills@ get cell_memory_sqlite`, or
`dart run skills@ get cell_tissue_memory`.
The skill carries the factory/operator/book-picking rules and the
generated API-chooser matrix, versioned with the package.

The workspace setup below is only needed for contributors working on the framework itself.

### Workspace Setup

```bash
# 1. Clone the repository
git clone https://github.com/simon-m-lee/cell.git
cd cell

# 2. Bootstrap the workspace (install dependencies + cross-link local packages)
melos bootstrap

# 3. Verify everything is healthy
melos analyze
melos test
```

### Hello Mitosis — the core layers in one flow

The canonical pattern: **Flow decides. Tissue records. The observer is the only glue.**

```dart
import 'package:cell_flow/cell_flow.dart';     // Cell + Flow operators
import 'package:cell_tissue/cell_tissue.dart'; // Tissue collections

Future<void> main() async {
  // 1. CELL — events enter the graph through an ingress
  final commands = Cell.ingress<String>();

  // 2. FLOW — orchestration: normalize, gate, deduplicate, debounce
  final accepted = commands.cell
      .map<String, String>(project: (c) => c.trim())
      .filter<String>(test: (c) => c.isNotEmpty)
      .distinct<String>()
      .debounce<String>(duration: const Duration(milliseconds: 150));

  // 3. TISSUE — application state: a governed, observable collection
  final ledger = TissueList.of(<String>[]);

  Cell.observe(
    source: accepted.cell,
    effect: (Pulse pulse) => ledger.add('ACCEPTED: ${pulse.payload}'),
  );

  await commands.emitAsync('  deploy mitosis  ');
  await commands.emitAsync('  deploy mitosis  '); // distinct + debounce

  await Future<void>.delayed(const Duration(milliseconds: 200));
  print(ledger); // [ACCEPTED: deploy mitosis]
}
```

Each package's README has deeper walkthroughs:

- [`packages/cell/guide/HowTo-Start.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Start.md) — core concepts
- [`packages/cell_flow/guide/HowTo-Start.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell_flow/guide/HowTo-Start.md) — 15-minute pipeline tutorial
- [`packages/cell_tissue/README.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell_tissue/README.md) — collections, deputies, and the Flow + Tissue seam
- [`packages/cell_skin/guide/HowTo-Start.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell_skin/guide/HowTo-Start.md) — expose a graph over REST/MCP
- [`packages/cell_memory/README.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell_memory/README.md) — durable values and stores

---

## 🛠️ Development Commands

Melos scripts run across every package in the workspace:

| Task | Command | Description |
|---|---|---|
| **Analyze** | `melos analyze` | Static analysis on all packages |
| **Test** | `melos test` | Run all package test suites |
| **Format** | `melos format` | Format the entire codebase |
| **Build** | `melos build` | Regenerate generated code (build_runner) |
| **Release check** | `python tool/check_release_versions.py` | Cross-check every package version against every document; `--fix` repairs structured pins; see `guide/HowTo-Release.md` |

Single-package workflows are also supported, e.g.:

```bash
cd packages/cell_flow
dart test
dart run example/stability_search_demo.dart
```

---

## 📚 Documentation Map

| Document | What it is |
|---|---|
| [packages/cell/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/README.md) | Core layer: primitives, governance, deputies, transactions, Causal Replay |
| [packages/cell_flow/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell_flow/README.md) | Orchestration layer: full operator catalog, patterns, testing |
| [packages/cell_tissue/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell_tissue/README.md) | Application layer: collections, validation, Flow + Tissue seam |
| [packages/cell_skin/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell_skin/README.md) | Network boundary: wire protocol, routing, REST/MCP adapters, idempotency, the cell-shaped client |
| [packages/cell_memory/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell_memory/README.md) | Durable state: `MemoryCell`, stores, revisions, replay without write-back |
| [DEMO_GUIDE-Mitosis.md](https://github.com/simon-m-lee/cell/blob/master/DEMO_GUIDE-Mitosis.md) | Mitosis demo guide — the `(Cell)` instruction-side learning path |
| [guide/HowTo-Release.md](https://github.com/simon-m-lee/cell/blob/master/guide/HowTo-Release.md) | Official release-preparation sweep: package policy, the four-artifact set, version cross-check, gates, commit and publish |
| [guide/mitose/HowTo-Mitose.md](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md) | Mitose pipeline orchestration — AI-executable script: BRD → WalkThrough → Demo → ARCHITECTURE/FEATURES |
| [guide/mitose/HowTo-Mitose-Cell.md](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Cell.md) · [Flow](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Flow.md) · [Tissue](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Tissue.md) | Layer placement guides the Mitose pipeline consults |
| [guide/BRD-AI-Interview.md](https://github.com/simon-m-lee/cell/blob/master/guide/BRD-AI-Interview.md) · [BRD template](https://github.com/simon-m-lee/cell/blob/master/guide/Business_Requirements_Document.md) | BRD interview script and offline template |
| [guide/WalkThrough-AI-Generator.md](https://github.com/simon-m-lee/cell/blob/master/guide/WalkThrough-AI-Generator.md) · [LEDGER](https://github.com/simon-m-lee/cell/blob/master/guide/LEDGER-AI-Generator.md) · [COMPREHENSION](https://github.com/simon-m-lee/cell/blob/master/guide/COMPREHENSION-AI-Generator.md) · [CHANGE](https://github.com/simon-m-lee/cell/blob/master/guide/CHANGE-AI-Generator.md) · [ARCHITECTURE](https://github.com/simon-m-lee/cell/blob/master/guide/ARCHITECTURE-AI-Generator.md) · [FEATURES](https://github.com/simon-m-lee/cell/blob/master/guide/FEATURES-AI-Generator.md) | Document generators: WalkThrough, ledger, comprehension, change, ARCHITECTURE, FEATURES |
| [example/BRD/](https://github.com/simon-m-lee/cell/tree/master/example/BRD) | Sample BRDs by industry — learn the BRD format, or run the Mitose pipeline right away |
| [CHANGELOG.md](https://github.com/simon-m-lee/cell/blob/master/CHANGELOG.md) | Umbrella release history |

> If a guide and the source disagree, **the source is current**.

---

## 📌 Project Status & Cadence

| Package | Version | Status |
|---|---|---|
| `mitosis` | `3.4.0` | Stable — on pub.dev |
| `cell` | `3.1.1` | Stable — on pub.dev (Causal Replay + Pulse serialization + unified async error pulses) |
| `cell_flow` | `1.3.1` | Stable — on pub.dev |
| `cell_tissue` | `3.0.1` | Stable — on pub.dev (Tissue serialization) |
| `cell_skin` | `1.1.2` | Stable — network boundary (REST + MCP adapters, cell-shaped client) |
| `cell_memory` | `1.0.2` | Stable — durable state (`MemoryCell`, in-memory and file stores) |
| `cell_memory_firebase` | `1.0.1` | Firestore-backed `MemoryStore` |
| `cell_memory_sqlite` | `0.1.1` | New — SQLite-backed `MemoryStore` (Flutter) |
| `cell_tissue_memory` | `0.1.1` | New — durable Tissue persistence (`MemoryTissue` over `MemoryStore`) |
| `cell_flutter` | `2.0.0` | Stable — on pub.dev |
| `cell_flutter_persistence` | `1.0.0` | Stable — on pub.dev |
| `cell_flutter_router` | `1.0.0` | Stable — on pub.dev |
| `cell_flutter_lints` | `1.2.0` | Stable — on pub.dev |
| `cell_flutter_audit` | `0.1.4` | New — on pub.dev |
| `cell_flutter_devtools` | `0.2.0` | New — on pub.dev |
| `cell_memory_live_demo` | `0.1.1` | Repository-private Flutter demo (publish_to: none) |

**Mitosis** is the umbrella codename for the release line. It is *not* part of any package's SemVer string. The **stable release line on pub.dev** is `mitosis` `3.4.0`, `cell` `3.1.0`, `cell_flow` `1.3.1`, `cell_tissue` `3.0.1`, `cell_skin` `1.1.2`, the durable-state family (`cell_memory` `1.0.1`; `cell_memory_firebase` `1.0.0`, `cell_memory_sqlite` `0.1.0`, `cell_tissue_memory` `0.1.0`), and the `cell_flutter` family (`cell_flutter` `2.0.0`; `cell_flutter_persistence` `1.0.0`, `cell_flutter_router` `1.0.0`, `cell_flutter_lints` `1.2.0`, `cell_flutter_audit` `0.1.4`, `cell_flutter_devtools` `0.2.0`), plus the migration pair (`cell_flutter_compat` `2.0.0`, `cell_flutter_migration` `1.0.0`). Check the package pages for the current published versions.

**The umbrella version is independent of the Mitose pipeline version.** The Mitose pipeline ([`guide/mitose/HowTo-Mitose.md`](guide/mitose/HowTo-Mitose.md), currently v2.2) and the `mitosis` package each carry their own SemVer. The umbrella version changes when the umbrella's own contents change — packages added to or removed from the set, re-export changes, or umbrella-level documentation — and the pipeline version changes when the pipeline changes. The two do not track each other: pipeline releases can happen without an umbrella release, and umbrella releases can carry package additions (such as the `cell_flutter` family, `cell_skin`, or `cell_memory`) that are unrelated to the pipeline.

**Umbrella `3.0.0` (MAJOR).** This release bumps the umbrella's dependency floor to `cell` `2.0.0`. The umbrella's own source is unchanged, but the bump is MAJOR because `mitosis` re-exports `package:cell/cell.dart`: the breaking change in `cell` `2.0.0` — `Cell.asyncMap`, `Cell.fromFuture`, `Cell.fromStream`, `Cell.debounce`, and `Cell.throttle` now require an `EffectJournal` — is therefore a breaking change for `mitosis` consumers who use those re-exported symbols. Code that compiled against `mitosis` `2.2.1` (which resolved `cell` `1.1.x`) will not compile against `3.0.0`. A dependency-floor change that exposes breaking changes through the package's own public surface is a MAJOR bump even when the package itself carries no code changes. This bump is driven by the package set, **not** by the Mitose pipeline.

**Umbrella `3.1.0` (MINOR).** This release bumps the dependency floors to `cell` `2.1.0`, `cell_flow` `1.2.0`, and `cell_tissue` `1.2.0`, and publishes the umbrella against the new package set (including the `cell_flutter` `1.1.0` line and the new audit/devtools companions). The bump is MINOR because everything added since `3.0.0` — pulse serialization, tissue serialization, and the layer packages' Agent Skills — is additive through the umbrella's re-exported surface; no symbol that worked under `3.0.0` changes meaning or disappears. This bump is driven by the package set, **not** by the Mitose pipeline.

**Umbrella `3.2.0` (MINOR).** This release adds `cell_skin` `1.1.0` (the network boundary) and `cell_memory` `1.1.0` (durable state) to the framework package set, documents them across the umbrella README, and ships the release cross-check tooling (`tool/check_release_versions.py`) with the official sweep procedure (`guide/HowTo-Release.md`). The `mitosis` re-exported surface is unchanged, so the bump is MINOR — driven by the package set, **not** by the Mitose pipeline.

**Umbrella `3.4.0` (MINOR).** This release raises the dependency floor to `cell` `3.1.0` (unified async error pulses) and documents the `cell_flutter` `2.0.0` family release: the stable widget layer, the 1.0 ecosystem packages (`cell_flutter_router`, `cell_flutter_persistence`), `cell_flutter_lints` `1.2.0`, `cell_flutter_devtools` `0.2.0`, and the migration pair (`cell_flutter_compat` `2.0.0`, `cell_flutter_migration` `1.0.0`). The `mitosis` re-exported surface is unchanged, so the bump is MINOR — driven by the package set, **not** by the Mitose pipeline.

---

## 🔭 Vision & Roadmap

Mitosis is not aiming to be "another state-management library". The ambition is a **layered platform for causally intelligible reactive systems** — where application behavior is composable, traceable, governable, and explainable from the same graph.

The **Mitose pipeline** in [`guide/mitose/`](guide/mitose/HowTo-Mitose.md) is the first agentic workflow shipped with the project — an AI prompt agent turns a business requirement into a Mitosis solution (Cell + Flow + Tissue, with Skin and Memory where the requirement needs them) and its full document set. It is how this umbrella repository is meant to be operated day to day.

### Target domains

Mitosis pays for itself first in systems where the causal trail is a requirement, not a nicety:

- 💳 **Payments & fintech** — holds, captures, invariants (`available + held + captured == constant`)
- 🏥 **Safety-critical telemetry** — alarm pipelines, sensor fusion, escalation logic
- ⚡ **Energy & real-time grids** — demand response, shed/restore decisions, audit logs
- 🚗 **Mobility & dispatch** — matching, surge control, trip logs
- 🔐 **Security-sensitive services** — authority tiers, redaction, restricted deputies
- 🤖 **Agents & automation** — tool-call graphs with traceable intent and effect

---

## 🧾 Honest Caveats

The stable release line on pub.dev is `mitosis` `3.4.0` with `cell` `3.1.0`, `cell_flow` `1.3.1`, and `cell_tissue` `3.0.1`, plus `cell_skin` `1.1.2` and the Flutter family (`cell_flutter` `2.0.0`; `cell_flutter_persistence` `1.0.0`, `cell_flutter_router` `1.0.0`, `cell_flutter_lints` `1.2.0`, `cell_flutter_audit` `0.1.4`, `cell_flutter_devtools` `0.2.0`, plus the `cell_flutter_compat` `2.0.0` shim and `cell_flutter_migration` `1.0.0` codemods); `cell_memory` is repository-private for now. Some things to know before you bet production on it:

- **The Mitose pipeline is agentic tooling, not a validated code-generation service** — see [The Mitose Pipeline](#-the-mitose-pipeline). Output quality depends on the model (best to select a model which is built for agentic coding), the uploaded guide files, and the quality of the BRD. Treat every generated BRD, WalkThrough, Demo, ARCHITECTURE, and FEATURES as a first draft, and review it against the layer HowTos and live pub.dev APIs before relying on it.
- **New packages may still appear.** The umbrella keeps growing: the `cell_flutter` family shipped in the `2.0.0` line, `cell_skin` and `cell_memory` join the framework package set, and repository-private members carry their own pre-release or unpublished status. The umbrella version moves with the package set, not with the Mitose pipeline.
- **The boundary is not the authority.** `cell_skin` transports and enforces exposure; authentication, authorization policy, and the domain gates stay where they belong — your application and the framework's own validation. `cell_skin`'s `Context` metadata is not a compliance certification: `Context.describe(...)` stores classification, actor, and purpose text; it does not implement or certify GDPR, HIPAA, PCI-DSS, or any other regulation.
- **The framework is deliberately layered.** For a couple of flags or a single form, plain Dart or a lightweight notifier may be the better tool. Mitosis earns its complexity at scale.

---

## 🤝 Contributing

Contributions are welcome across all layers:

1. Fork the repository and create a topic branch.
2. Run `melos analyze` and `melos test` locally.
3. Add tests for new behavior.
4. Submit a pull request with a clear description.

See the individual package READMEs for package-specific conventions.

---

## 📄 License

Dual-licensed under either of:

- **MIT License**
- **Apache License, Version 2.0**

See the [LICENSE](https://github.com/simon-m-lee/cell/blob/master/LICENSE) file for full text. Operator *names* follow ReactiveX vocabulary; implementations are original.

---

## 👤 Authors

Lee Man Hoi Simon — see [AUTHORS](https://github.com/simon-m-lee/cell/blob/master/AUTHORS) for copyright holders.

---

## 🔗 Links

- 🏠 **Repository:** [github.com/simon-m-lee/cell](https://github.com/simon-m-lee/cell)
- 🐛 **Issues:** [github.com/simon-m-lee/cell/issues](https://github.com/simon-m-lee/cell/issues)
- 📦 **pub.dev:** [cell](https://pub.dev/packages/cell) · [cell_flow](https://pub.dev/packages/cell_flow) · [cell_tissue](https://pub.dev/packages/cell_tissue) · [cell_skin](https://pub.dev/packages/cell_skin) · [cell_memory](https://pub.dev/packages/cell_memory) · [cell_flutter](https://pub.dev/packages/cell_flutter) · [cell_flutter_persistence](https://pub.dev/packages/cell_flutter_persistence) · [cell_flutter_router](https://pub.dev/packages/cell_flutter_router) · [cell_flutter_audit](https://pub.dev/packages/cell_flutter_audit) · [cell_flutter_devtools](https://pub.dev/packages/cell_flutter_devtools) · [cell_flutter_lints](https://pub.dev/packages/cell_flutter_lints)
- 📖 **Core layer:** [packages/cell](https://github.com/simon-m-lee/cell/tree/master/packages/cell)
- 🔀 **Orchestration layer:** [packages/cell_flow](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flow)
- 🧩 **Application layer:** [packages/cell_tissue](https://github.com/simon-m-lee/cell/tree/master/packages/cell_tissue)
- 🌐 **Network boundary:** [packages/cell_skin](https://github.com/simon-m-lee/cell/tree/master/packages/cell_skin)
- 💾 **Durable state:** [packages/cell_memory](https://github.com/simon-m-lee/cell/tree/master/packages/cell_memory)
- 📱 **Flutter bindings:** [packages/cell_flutter](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter)
- 🛠 **DevTools extension source:** [packages/cell_flutter_devtools_extension](https://github.com/simon-m-lee/cell/tree/master/packages/cell_flutter_devtools_extension)
- 🎬 **Live audit demo:** [demo/audit_trail](https://github.com/simon-m-lee/cell/tree/master/demo/audit_trail) · deployed at [simon-m-lee.github.io/cell/audit-trail](https://simon-m-lee.github.io/cell/audit-trail/)

---

*Mitosis — reactive state that remembers how it got there.*
