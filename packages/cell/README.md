# cell

## Install and import

```bash
dart pub add cell cell_flow cell_tissue cell_memory cell_skin
# Flutter apps: flutter pub add cell_flutter
```

```dart
import 'package:cell/cell.dart';                 // core — state, events, governance
import 'package:cell/replay.dart';               // causal replay
import 'package:cell_flow/cell_flow.dart';       // orchestration — re-exports package:cell
import 'package:cell_tissue/cell_tissue.dart';   // application collections
import 'package:cell_memory/cell_memory.dart';   // durable state — MemoryCell + MemoryStore
import 'package:cell_skin/cell_skin.dart';       // network boundary — REST/MCP surface
import 'package:cell_flutter/cell_flutter.dart'; // Flutter widgets, hooks, testing
```

## AI agents start here

Read this before opening any other page.

Install the official package skill and the agent gets the workflow rules,
the BRD elevator matrix, and the generated API matrix automatically:

```bash
dart run skills@ get cell
```

`cell` is designed with AI coding agents in mind. Every top public symbol
carries a machine-readable `### AI Agent Guide` block, and the surfaces below
let an agent reliably pick the right factory and generate code that compiles
against the live API.

1. **Version pin:** `cell 3.1.0`, `cell_flow 1.3.1`, `cell_tissue 3.0.1`,
   `cell_memory 1.0.2`, `cell_skin 1.1.2`.
2. **Preflight:** `dart run tool/ai_preflight.dart` — prints the resolved versions and any stale pins.
3. **API chooser:** `lib/doc/api_chooser.dart` (generated from the `### AI Agent Guide` doc blocks; the same matrix ships inside the package skill at `skills/cell-core/references/api_chooser.md`).
4. **Layer guides:**
    - `guide/mitose/HowTo-Mitose-Cell.md` — Cell factory choices
    - `guide/mitose/HowTo-Mitose-Flow.md` — Flow operator choices
    - `guide/mitose/HowTo-Mitose-Tissue.md` — Tissue collection choices
5. **The seam sentence:** *The instruction decides, the chain assembles, the observer glues.*

## If you have a BRD sentence that says…

| BRD sentence | First factory | Do NOT |
|---|---|---|
| "capture X" / "record X entering" | `Cell.ingress` | create a custom Cell |
| "record every Y" (history) | `Cell.observe` + `TissueList` | put in instruction |
| "reserve N units" | `TissueValue` + invariant | use `Cell.state<int>` |
| "flag when Y happens" | `FlowInstructionBase` subclass in Flow | put in `Cell.observe` |
| "two facts move together" | `Cell.txApply` on Tissue | `Cell.transaction` |
| "wait for silence" | `Debounce` in `cell_flow` | roll your own `Timer` |

(The full matrix lives in `lib/doc/api_chooser.dart`; this is the 6-row elevator version.)

---

> **Reactive State for Dart** — transaction-ready, observable, validated,
> synchronized, auditable, and zero-copy deputy-able cells, pulses, and
> operators. Plain Dart state, plus a governance contract.

[![Dart](https://img.shields.io/badge/Dart-3.5%2B-blue.svg)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT%20%2F%20Apache--2.0-blue.svg)](https://github.com/simon-m-lee/cell/blob/master/packages/cell/LICENSE)
[![Version](https://img.shields.io/badge/cell-3.1.0-blue.svg)](#status)
[![Status](https://img.shields.io/badge/Status-Stable-green.svg)](#status)

`cell` is the **core foundation package** of the Cell Framework (Mitosis).
Around it sits a small ecosystem of independent, interoperable packages:
**cell_flow** (orchestration), **cell_tissue** (application collections),
**cell_memory** (durable state), **cell_skin** (the network boundary),
and **cell_flutter** (Flutter bindings).

Although `cell` is the foundation, the packages are **interchangeable
building blocks** — each one is independent, each one composes with the
others on the same graph, and you adopt only the ones your application
needs: cell alone, cell + flow, cell + skin without tissue, or all of
them together. See [The Cell ecosystem](#the-cell-ecosystem).

> **Mitose pipeline — the umbrella feature.** The root repository ships an AI-executable pipeline that turns a business requirement into a working Cell + Flow + Tissue solution (plus Skin and Memory where the requirement needs them) with its BRD, WalkThrough, Demo, ARCHITECTURE, and FEATURES documents. An AI prompt agent follows [`guide/mitose/HowTo-Mitose.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose.md); this package supplies the **Cell layer** rules via [`guide/mitose/HowTo-Mitose-Cell.md`](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Cell.md). See the [root README](https://github.com/simon-m-lee/cell#readme).

---

## Overview

A **cell** holds a value or relays a signal. A **pulse** is the immutable
message that moves a change. Operators (`Cell.state`, `Cell.observe`, …) wire
cells together into a reactive graph — and that graph is governed:

- **Transaction ready, built into the foundation** — `Cell.txApply` (staged
  commands with Saga compensation and rollback) and `Cell.transaction`
  (buffered multi-cell atomic commits) are core factories of the `cell`
  package itself — an integral part of the reactive graph, not an add-on
  layer. Every mutation request is a first-class, auditable command
  (`apply` + `ApplyCommand` → sealed `ApplyOutcome`). Plain Dart state —
  and most reactive frameworks — have no equivalent: a multi-step update
  that throws halfway through leaves permanent, partial state; here it
  rolls back through recorded compensation.
- **Observable** — every change emits a typed `Pulse` that downstream cells
  react to; plain Dart requires hand-rolled listener or `Stream` plumbing.
- **Validated** — a `TestCell` gate runs on every write, so validation is
  enforced by the framework instead of being an `if` you remember to call.
- **Deputy-able** — hand out zero-copy read-only views (`.unmodifiable`) or
  restricted proxies (`.deputy()`); a deputy *is* the principal
  (`cell == cell.deputy()` is `true`) and its rules can only narrow what the
  principal already allows.
- **Auditable** — `ApplyReceipt` forensics, causal trace, and provenance
  metadata ride every pulse; `Cell.sanitized` redacts before egress.
- **Causal replay** — record a graph's complete history into a
  tamper-evident, hash-chained `Ledger` and re-execute it exactly in a
  fresh graph (`ReplayEngine`), or branch history with what-if forks
  (`CellGraph.fork` + `ReplayEngine.replayFork`). Opt-in behind
  `package:cell/replay.dart`.
- **Synchronized** — transactional writes serialize through the ledger, and
  governed cells carry synchronization locks for high-integrity paths.
- **Timing control** — `debounce`, `throttle`, and `distinct` are
  library behavior, not ad-hoc `Timer`s.
- **Composable** — 16 core operators cover state, events, projection,
  fan-in, async mapping (`asyncMap` with concurrency control), routing
  (`hub`), and switching (`switchMap`); `fromFuture` / `fromStream` bridge
  `dart:async`.
- **Extensible** — `Receptor` / `Instruction` transform pipelines,
  `Synapses` + `PropagationPolicy` control delivery, `Context` carries
  authority, and `Nucleus` / `Cell.governed` unlock high-integrity nodes.

Where plain Dart gives you a field, `cell` gives you a field **with a
governance contract**:

| Capability | Plain Dart (`setState` / `ValueNotifier` / `Stream`) | `cell` |
|---|---|---|
| Change notification | Manual listener or stream wiring | Built-in pulse graph — every change emits |
| **Transactions** | None — failures leave partial state | Built-in `Cell.transaction` / `Cell.txApply`: commands with compensation, atomic staging, and rollback |
| Validation | Manual `if` checks at call sites | `TestCell` gate on every write |
| Restricted views | None, or copying the data | Zero-copy `unmodifiable` / `deputy` proxies |
| Audit trail | None | `ApplyReceipt`, causal trace, provenance |
| **Causal replay** | None — history is lost when listeners return | Built-in `Ledger` + `ReplayEngine`: record, verify, replay, fork |
| Timing operators | Hand-rolled `Timer`s | `debounce` / `throttle` / `distinct` |
| Async combinators | Hand-rolled `Future`/`Stream` plumbing | `asyncMap` (concurrency/latest/exhaust), `switchMap`, `fromFuture`/`fromStream` |
| Multi-source aggregation | Manual bookkeeping | `Cell.synthesis` fan-in |

> **Transaction ready, in one breath:**
>
> ```dart
> final counter = Cell.state<int>(initial: 0);
>
> // One audited, compensable command:
> final outcome = await counter.cell.command(increment)
>     .args([5])
>     .undo(decrement, args: [5])
>     .run(); // ApplyAccepted with a receipt — or ApplyRejected, never a throw
>
> // Stage commands with recorded compensation inside a transaction ledger:
> final tx = Cell.txApply();
> await tx.execute(participants: [counter.cell], body: (scope) {
>   counter.cell.apply<dynamic>(
>     (
>       function: increment,
>       arguments: (positionalArguments: [5], namedArguments: null),
>       compensation: (
>         function: decrement,
>         arguments: (positionalArguments: [5], namedArguments: null),
>         cell: counter.cell,
>       ),
>     ),
>     tx: scope,
>   ); // buffered — invisible to readers until the transaction commits
> });
>
> // Or buffer several cells into one atomic commit:
> final tx2 = Cell.transaction();
> await tx2.begin([counter.cell, settings.cell]);
> tx2.update(counter.cell, 5);      // buffered
> tx2.update(settings.cell, theme); // buffered
> await tx2.commit();               // both land together — or neither does
> ```

Defaults are pass-through and allow-all — you can ship a counter without
learning `Nucleus`. Validation, deputies, provenance, and timing control are
available when you need them.

## The Cell ecosystem

`cell` is the foundation, not the whole story. The Cell Framework
(Mitosis) is a small set of independent, interoperable packages, and they
are **interchangeable building blocks**: each one works on its own, each
one composes with the others on the same graph, and you adopt only what
your application needs.

| Package | What it adds | Where to start |
|---|---|---|
| **cell** (this package) | State and events, validation gates, deputies, transactions, causal replay, pulse serialization | [HowTo-Start.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Start.md) |
| **cell_flow** | 100+ orchestration operators on `Flow` (`map`, `filter`, `debounce`, `switchMap`, `mergeMap`, `zip`, `retry`, …) plus fluent chaining | [cell_flow README](https://github.com/simon-m-lee/cell/blob/master/packages/cell_flow/README.md) |
| **cell_tissue** | Governed reactive collections (`TissueList`, `TissueSet`, `TissueMap`, `TissueQueue`, `TissueValue`) with validation, deputies, capacity/backpressure, serialization | [cell_tissue README](https://github.com/simon-m-lee/cell/blob/master/packages/cell_tissue/README.md) |
| **cell_memory** | Durable state: `MemoryCell` over a `MemoryStore` (in-memory, file, Firestore, SQLite) with compare-and-swap revisions, replay without write-back, and durable Tissue persistence | [cell_memory README](https://github.com/simon-m-lee/cell/blob/master/packages/cell_memory/README.md) |
| **cell_skin** | The network boundary: expose a Cell graph over REST/MCP with binding tables, cursor and idempotency semantics, and the cell-shaped client | [cell_skin README](https://github.com/simon-m-lee/cell/blob/master/packages/cell_skin/README.md) |
| **cell_flutter** | Flutter bindings: widgets (`CellBuilder`, `CellSelector`, …), hooks, error boundary, and a full testing surface | [cell_flutter README](https://github.com/simon-m-lee/cell/blob/master/packages/cell_flutter/README.md) |

How the pieces fit together:

- **cell_flow** and **cell_tissue** build directly on this package —
  `cell_flow` even re-exports `package:cell` — so flow pipelines and
  collections run on the same graph, gates, and transactions described
  above.
- **cell_memory** is the durability runtime: `MemoryCell` keeps a `Cell`
  under a stable id and writes it through to a `MemoryStore`, so a
  value survives restarts with the same revision and conflict semantics
  the graph already enforces.
- **cell_skin** is the network boundary: it exposes the same graph to
  remote consumers as a `Pulse<WireMessage>` stream, preserving
  receipts, cursors, and authority gates end to end.
- **cell_flutter** is the widget layer for Flutter applications; plain
  Dart applications simply skip it.

Any combination is supported: a CLI can use only `cell`; a pipeline can
use `cell` + `cell_flow`; a service can use `cell` + `cell_tissue`; a
server can expose `cell` + `cell_skin`; a restart-safe app can use
`cell` + `cell_memory`; a Flutter app can use all six. The current
release line of every package is listed in the [root README](https://github.com/simon-m-lee/cell#readme).

---

## Table of Contents

- [Overview](#overview)
- [The Cell ecosystem](#the-cell-ecosystem)
- [Command gateway and performance](#command-gateway-and-performance)
- [When it fits](#when-it-fits)
- [Install](#install)
- [Quick example](#quick-example)
- [Core operators](#core-operators)
- [Causal replay](#causal-replay)
- [How much you need to know](#how-much-you-need-to-know)
- [Documentation](#documentation)
- [Status](#status)
- [JSON reconstruction](#json-reconstruction)
- [License](#license)
- [Authors](#authors)

## Command gateway and performance

Two properties of the stable release deserve a closer look.

### Forensic `Cell.apply`

Every mutation request is a first-class, auditable command — not a bag of positional parameters.

```dart
final outcome = await userCell.command(updateProfile)
    .args(['Simon'])
    .named({#active: true})
    .undo(updateProfile, args: ['Original Name'])
    .run();

switch (outcome) {
  case ApplyAccepted(result: final user):
    print('Update successful: ${user.name}');
  case ApplyRejected(reason: final error):
    print('Safety gate blocked the change: $error');
  case ApplyStaged():
    print('Staged in the transaction ledger');
}
```

`apply<R>(ApplyCommand, {tx})` is the only gateway: sealed `ApplyOutcome<R>` results, `ApplyReceipt` forensics, the `cell.command(...)` builder DSL, vetted/trusted `modifiable` whitelists, and Saga compensation through `Cell.txApply` — with validation running through the deputy's full `testRule` chain. The complete list is in [CHANGELOG.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/CHANGELOG.md).

### Performance

Six optimization phases, tracked by a committed benchmark suite with a regression gate ([`benchmark/`](https://github.com/simon-m-lee/cell/tree/master/packages/cell/benchmark)):

| Shape | Before | Measured |
|---|---|---|
| Single-hop emit (`ingress` → observer) | ~170 µs | **~5–6 µs** (~30×) |
| `Cell.distinct`, duplicate-heavy | ~1.7 ms | **~8 µs** (~210×) |
| Chain depth 50 | ~8.3 s (exponential) | **~12.7 ms** (linear) |
| `Cell()` construction | ~3.7 µs | **~2.1 µs** |
| `Cell()` heap footprint | ~2.7 KB | **~1.1 KB** |

Run `dart run benchmark/runner.dart --out current.json` and compare against `benchmark/baseline.json`; the honest comparison story is feature-accounted in [benchmark/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/benchmark/README.md).

---

## When it fits

Cell is a good match if you want:

- Persistent reactive state with an explicit update path
- Events (clicks, sockets, sensors) entering the same graph as state
- Validation that is a gate, not a callback you remember to call
- Restricted views of the same data without copying it (`deputy`, `unmodifiable`)
- Multi-cell commits (`transaction`) or staged commands with undo (`txApply`)
- Debounce / throttle as library behavior rather than ad-hoc `Timer`s

It is more machinery than you need for a couple of flags, a basic form, or a single `Future`. For Rx-style combinators (`merge`, `zip`, `scan`, windows), use **cell_flow**; for governed collections, **cell_tissue**; for restart-safe values, **cell_memory**; for a REST/MCP surface over the graph, **cell_skin**; for Flutter widgets, **cell_flutter**.

---

## Install

The package is on pub.dev. From this monorepo:

```yaml
dependencies:
  cell: ^3.1.0   # unified async error pulses + causal replay
```

From git:

```yaml
dependencies:
  cell:
    git:
      url: https://github.com/simon-m-lee/cell.git
      path: packages/cell
```

Requires Dart `>=3.5.0 <4.0.0`.

```dart
import 'package:cell/cell.dart';
```

---

## Quick example

```dart
import 'package:cell/cell.dart';

void main() {
  final counter = Cell.state<int>(
    initial: 0,
    evolve: (host, input) {
      final delta = input.payload as int? ?? 1;
      return Pulse((host.value ?? 0) + delta);
    },
  );

  final observer = Cell.observe(
    source: counter.cell,
    effect: (Pulse pulse) => print('Counter: ${pulse.payload}'),
  );

  counter.update(5); // prints: Counter: 5
  observer.stop();
}
```

`evolve` returning `null` rejects the update. Omit `evolve` to treat `update` as a direct assignment.

Runnable demos live in [`example/`](https://github.com/simon-m-lee/cell/tree/master/packages/cell/example). Start with `example/state_demo.dart`.

---

## Core operators

You can build most application graphs from these factories. None of them require configuring `Receptor`, `TestCell`, `Context`, or `Synapses`.

| | Factory | Use when |
|---|---------|----------|
| 1 | `Cell.state` | Persistent mutable state |
| 2 | `Cell.ingress` | Manual `emit` / `ingest` of external events |
| 3 | `Cell.observe` | Side effects; `start` / `stop` |
| 4 | `Cell.derive` | Pure projection of one source |
| 5 | `Cell.debounce` | Emit after a silence window |
| 6 | `Cell.distinct` | Skip equal consecutive payloads |
| 7 | `Cell.throttle` | Cap emission frequency |
| 8 | `Cell.synthesis` | Aggregate several sources |
| 9 | `Cell.asyncMap` | Map each value to a `Future` (`concurrency`, `latestOnly`, `exhaust`) |
| 10 | `Cell.hub` | Route by `Pulse.type` |
| 11 | `Cell.switchMap` | Follow the latest inner cell |
| 12 | `Cell.fromFuture` / `Cell.fromStream` | Bridge `dart:async` |
| 13 | `Cell.sanitized` | Redact before egress |
| 14 | `Cell.open` | Manual topology (`emit` / `link`) |
| 15 | `Cell.transaction` | Multi-cell buffered writes |
| 16 | `Cell.txApply` | Staged `apply` + compensation |

Also implemented, outside that numbered set: **`Cell.valve`** (predicate gate) and **`Cell.apply` / `cell.command(...)`** (audited mutations with receipts and Saga compensation). Fan-in of several sources is `Cell.synthesis` (or combinators in cell_flow).

Learning order: get data in → hold state → react → shape streams → go async → combine → isolate writes. Operators 1–4 are enough for a first app.

---

## Causal replay

**Opt-in forensic history, shipped in the same package.** Import
`package:cell/replay.dart` to record a graph's complete causal history and
re-execute it — exactly, or as a deliberate what-if branch.

The module stacks in five layers, all source-verified and unit-tested:

- **Identity + purity** — `CellGraph` / `CellGraphBuilder` give every
  cell a stable registered name; `Purity` declares whether a receptor or
  test rule touches the outside world.
- **Journal** — `EffectJournal` records every non-deterministic
  observation (clock, UUID, I/O, timer, verdict, policy tick);
  `RecordingJournal` captures, `ReplayJournal` serves, `NullJournal`
  fails loudly.
- **Ledger** — `Ledger` + `LedgerStore` append `StateDelta`s and
  `EffectRecord`s into a SHA-256 hash chain; `verify()` makes tampering
  loud; `FileLedgerStore` persists JSONL.
- **Engine** — `ReplayEngine.replay` re-injects every recorded pulse into
  a fresh graph and asserts the recorded deltas re-occur; a
  `DivergenceReport` names the exact `seq`, effect ordinal, and reason.
- **Forks + governance + tooling** — `graph.fork(...)` branches history
  at any sequence with a `Mutation`; `VersionRegistry` /
  `ContextTranslator` replay across receptor, rule, and mandate versions;
  the `cell-replay` CLI covers `verify`, `diff`, `fork`, `visualise`,
  `inspect`.

```dart
import 'package:cell/cell.dart';
import 'package:cell/replay.dart';

final counter = Cell.state<int>(initial: 0);
final graph = (CellGraph.builder()
      ..registerState('counter', counter))
    .build();

// Record: bind a ledger and mutate inside graph.run.
final ledger = await graph.bindLedger(
  store: InMemoryLedgerStore(genesisHash: Ledger.genesisHashOf(graph.id)),
);
await graph.run(() => counter.update(3));
await ledger.verify();

// Replay: same names, fresh graph, no ledger.
CellGraphRegistry.forceReset(); // test/demo context only
final freshCounter = Cell.state<int>(initial: 0);
final fresh = (CellGraph.builder()
      ..registerState('counter', freshCounter))
    .build();
final result = await ReplayEngine.replay(ledger: ledger, target: fresh);
assert(result.success && freshCounter.cell.value == 3);
```

The full walkthrough — the 15-minute path, the machinery, the seven-item
pre-flight checklist, recipes, and failure modes — lives in
[`guide/HowTo-Causal-Replay.md`](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Causal-Replay.md).
Runnable forensic demos (record-and-replay, what-if, audit ledgers) live
in [`example/replay/`](https://github.com/simon-m-lee/cell/tree/master/packages/cell/example/replay).

---

## How much you need to know

Layers are optional, not a reading list.

1. **Operators** — intended default for application code.
2. **Pipelines and propagation** — custom `Receptor` / `Instruction`, and `Synapses` + `PropagationPolicy`, when a factory's default is not enough.
3. **Validation and authority** — `TestCell` and `Context`. Off by default (`TestCell.allowAll`, `Context.system`).
4. **Internals** — `Nucleus`, `Cell.governed`, `Cell.fromNucleus`, lifecycle policies. For extending the framework or high-integrity nodes.

A deputy is a proxy, not a copy: `cell == cell.deputy()` is true. Rules on a deputy can only **narrow** what the principal already allows.

See [ARCHITECTURE.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/ARCHITECTURE.md) for the design rationale.

---

## Documentation

| Document | What it is |
|----------|------------|
| [HowTo-Start.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Start.md) | Walkthrough of the core concepts |
| [HowTo-16_Essential_Operators.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-16_Essential_Operators.md) | Operator reference and learning path |
| [FEATURES.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/FEATURES.md) | Source-checked feature catalog |
| [ARCHITECTURE.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/ARCHITECTURE.md) | Why the pieces are shaped this way |
| [TEST_VERIFICATION.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/TEST_VERIFICATION.md) | Unit-test inventory, measured coverage, and how to run the suite |
| [HowTo-TestCell.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-TestCell.md) | Validation rules |
| [HowTo-Synapses.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Synapses.md) | Linking, filters, propagation |
| [HowTo-Receptor.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Receptor.md) | Transformation pipelines |
| [HowTo-Instruction.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Instruction.md) | Instruction stages |
| [HowTo-Transaction.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Transaction.md) | Buffered multi-cell writes |
| [HowTo-TransactionOnApply.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-TransactionOnApply.md) | Staged `apply` + compensation |
| [HowTo-Causal-Replay.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Causal-Replay.md) | Record, verify, replay, fork, governance replay, CLI |
| [HowTo-Advanced.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/guide/HowTo-Advanced.md) | Index of optional governance machinery |
| [benchmark/README.md](https://github.com/simon-m-lee/cell/blob/master/packages/cell/benchmark/README.md) | Benchmark suite, pass criteria, and the feature-accounted comparison story |

Guides use `HowTo-*.md` (hyphens). Generate API docs with `dart doc .` and open `doc/api/index.html`.

If a guide and the source disagree, **the source is current**.

---

## Status

**Stable on pub.dev** (`2.2.0`). Public APIs for cells, pulses, operators, transactions, the integrity-gated `apply`/`txApply` command model, and the Causal Replay module are exercised by a passing unit-test suite.

Release verification:

- `cell` **1174/1174**, `cell_flow` **1091/1091**, `cell_tissue` **362/362** unit tests pass; the Causal Replay suite adds **197/197** (`test/replay/`).
- `dart analyze lib` reports **no issues**; the test files carry a few pre-existing informational lints.
- `dart doc .` completes with **zero warnings**; `doc/api` is generated.
- The benchmark suite's 60 tracked results pass the 15% regression gate (`benchmark/compare.dart`).
- `Context`, `PulseContext`, and `Sensitivity` let you *attach* classification, actor, and purpose. They do not implement or certify GDPR, HIPAA, PCI-DSS, or any other regulation. `Context.describe('…')` stores text; it is not a legal basis or an audit log.

Feedback and issues are useful at this stage.

```bash
dart analyze lib
dart test
dart format .
dart doc .
```

---

## JSON reconstruction

`Cell.fromJson` decodes a JSON record produced by `Tissue.toJson`,
demoting the collection to a plain `Cell` while preserving governance
(`testRule`, `context`, `bind`, `synapses`, `user`). Collection facts
(`kind`, `elements`, `config.container`, `config.capacity`) and the tissue
receptor are dropped. See
[Reconstructing a Cell from Tissue JSON](https://github.com/simon-m-lee/cell/blob/master/guide/mitose/HowTo-Mitose-Cell.md#cell-fromjson).

## License

MIT or Apache-2.0. See [LICENSE](https://github.com/simon-m-lee/cell/blob/master/packages/cell/LICENSE).

## Authors

Lee Man Hoi Simon. See [AUTHORS](https://github.com/simon-m-lee/cell/blob/master/packages/cell/AUTHORS) for copyright holders.
