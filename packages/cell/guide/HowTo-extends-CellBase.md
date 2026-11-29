# HowTo-extends-CellBase.md

*A dual-audience guide to extending `CellBase` to build a custom `Cell`
that is a true, fully functional citizen of the Cell framework.*

- **Humans** read [§0](#0-how-to-read-this-guide) → [§1](#1-when-to-extend-cellbase--and-when-not) → [§2](#2-the-ten-laws-of-a-true-cell) → [§3](#3-the-reference-how-each-piece-works), then audit the pipeline phases in [§5–§12](#4-the-ai-build-pipeline--pipeline-rules) and the references in [§13–§17](#13-verification-checklist-by-phase).
- **AI agents** execute [§5–§12](#4-the-ai-build-pipeline--pipeline-rules) **phase by phase**. Every phase has an entry gate, work items, tests to add, and an exit gate. **Do not proceed to the next phase until the exit gate is green.**

Verified against `cell 2.2.0`; the production reference implementation is
`cell_memory` 1.1.0 (`MemoryCell` + `MemoryCellNucleus`), whose three
behavior suites pin every rule below.

---

## Table of Contents

1. [How to read this guide](#0-how-to-read-this-guide)
2. [When to extend CellBase — and when not](#1-when-to-extend-cellbase--and-when-not)
3. [The ten laws of a true Cell](#2-the-ten-laws-of-a-true-cell)
4. [The reference: how each piece works](#3-the-reference-how-each-piece-works)
5. [The AI build pipeline — pipeline rules](#4-the-ai-build-pipeline--pipeline-rules)
6. [Phase 0 — Ground truth and decision record](#5-phase-0--ground-truth-and-decision-record)
7. [Phase 1 — Nucleus and runtime holder](#6-phase-1--nucleus-and-runtime-holder)
8. [Phase 2 — Cell wiring and identity](#7-phase-2--cell-wiring-and-identity)
9. [Phase 3 — Receptor and one-broadcast discipline](#8-phase-3--receptor-and-one-broadcast-discipline)
10. [Phase 4 — The apply gateway](#9-phase-4--the-apply-gateway)
11. [Phase 5 — Deputies and the unmodifiable view](#10-phase-5--deputies-and-the-unmodifiable-view)
12. [Phase 6 — Transactions and lifecycle](#11-phase-6--transactions-and-lifecycle)
13. [Phase 7 — Final audit and release docs](#12-phase-7--final-audit-and-release-docs)
14. [Verification checklist (by phase)](#13-verification-checklist-by-phase)
15. [Traps and failure modes](#14-traps-and-failure-modes)
16. [Complete annotated skeleton](#15-complete-annotated-skeleton)
17. [Pinned live signatures (cell 2.2.0)](#16-pinned-live-signatures-cell-210)
18. [Summary and key rules](#17-summary-and-key-rules)
19. [AI Agent Guide](#18-ai-agent-guide)

---

## 0. How to read this guide

| Audience | Path |
|---|---|
| **Human — architect/reviewer** | §1 → §2 → §3, then audit §5–§12 and §13–§17 |
| **Human — implementer** | §3 as you reach each phase; the skeleton in §15 is the map |
| **AI agent — implementer** | §4 rules, then §5 → §6 → … → §12, one phase at a time |
| **AI agent — reviewer** | §2, §13 checklist, §14 traps, §18 |

Pipeline rules that both audiences must honor:

1. **Gates are hard.** A phase's exit gate is a set of green tests plus
   specific structural checks. Nothing downstream starts before it.
2. **Tests are part of the deliverable.** Write them with the phase — the
   test list in each phase is the contract, not a suggestion.
3. **Never paper over.** If a test fails, fix the implementation or update
   the Phase 0 decision record — never edit the test to match the
   implementation, and never add an `// ignore` that changes meaning.
4. **Re-run everything.** Every phase ends with the *full* suite of all
   previous phases plus its own.
5. **One seam per edit.** Phases 2 and 3 each swap one architectural seam
   (constructor, receptor). Do not half-swap: a cell with both the old
   closure and the new chain delivers every pulse twice.

---

## 1. When to extend CellBase — and when not

`CellBase` is the framework's public extension seam: the abstract base that
implements `Cell` for concrete cell types (`_Cell`, `_OpenCell`,
`SynthesisCell`, `ValueCell`, `MemoryCell`). It supplies the plumbing that
makes a cell a cell — nucleus activation, `bind` linking, the
`apply`/`validate` gateway, deputy identity — and expects you to supply the
*distinctive* part: state, transformation, and egress discipline.

| Scenario | Use |
|---|---|
| `Cell.state` covers it | do **not** extend — use the factory |
| `Cell.ingress` / `Cell.open` + operators cover it | do **not** extend — compose |
| You need a new kind of retained state (durable value, buffer, connection pool) | extend `CellBase` |
| You need a cell type with its own commands and integrity rules | extend `CellBase` |
| You need a deputy-aware, transaction-ready domain object | extend `CellBase` |
| You can express it as a transform + `ValueCell` | do **not** extend |

Do **not** try `implements Cell`: it compiles (11 public members) but fails
at runtime — the framework reads its library-private `Cell._nucleus` and
`Cell._stepString` on every cell it touches, and a foreign implementer
cannot provide them. `extends Cell` is illegal (`Cell` has only factory
constructors). `extends CellBase` is the only seam that receives synapse
delivery, works as a link source, can be `bind`-ed, and joins
`Cell.transaction`.

---

## 2. The ten laws of a true Cell

These are the acceptance criteria. If any law is violated, the cell *looks*
like a cell but is not a fully functional one. Every phase below exists to
satisfy one or more laws.

| # | Law | Meaning | Phase |
|---|---|---|---|
| 1 | **One identity, one root** | `==`, `hashCode`, and `Cell.id` resolve to the root principal. A deputy equals its principal. Domain keys never share the framework id namespace. | 2, 5 |
| 2 | **Blueprint immutable, state in one holder** | Behavior lives on the nucleus record (immutable); mutable state lives in exactly one holder per `open`. `clone`/`evolve` share the principal's holder. | 1, 2 |
| 3 | **Every mutation passes the gate** | All public mutation entry points go through `apply` → `validate.action`. A "fast path" method that skips the gate is a hole. | 4 |
| 4 | **One instruction decides; one continuation delivers** | Exactly one broadcast per event. An instruction returns or resumes a pulse; it never calls `synapses` itself. | 3 |
| 5 | **Adopt or project — never both** | A cell either *adopts* ingress (a pulse writes state) or *projects* a bound upstream. A deputy of an adopt-cell must not `bind` the principal, or every principal pulse is re-adopted. | 5 |
| 6 | **Echoes and cycles are silenced** | Self-emitted pulses, removed/unloaded terminal events, and cycle-checker revisits are dropped without writes or broadcasts. | 3 |
| 7 | **Deputies narrow, never widen** | Additive `TestCell` chains only; default arguments return `this`; the unmodifiable view seals the mutation methods themselves. | 4, 5 |
| 8 | **Transactions honor the gate** | Governed commits reach the receptor and the same `validate`; rejections roll back loudly (`TransactionValidationException`). | 6 |
| 9 | **Lifecycle is explicit** | `close`/`unload` latch, flush once, release once. Invalidation is the `EphemeralPolicy`'s job — `close()` does not set `isInvalidated`. | 6 |
| 10 | **The command is not the signal** | Command pulses carry completers and are never broadcast; observers see only the resumed event pulses. | 3, 4 |

---

## 3. The reference: how each piece works

Read the subsection for the phase you are in. Everything here is a measured
fact at cell 2.2.0, not folklore.

### 3.1 State and nucleus (Phases 1–2)

Dart records are immutable and `NucleusBase.record` is `final`, so a
mutable field can never be a record field. `ValueNucleus` stores a
`Box<V>` in the `others` overflow and walks `principal` when the local
record has none; `MemoryCellNucleus` stores a `MemoryCellSlots<T>` record
that points at one `MemoryRuntime<T>`. Copy that split:

| Group | Where it lives | Rules |
|---|---|---|
| Per-`open` configuration (id, store, codec, policy, …) | immutable record fields on the nucleus | never changes after `open` |
| Mutable state (value, flags, queues, error sink, attach wiring, …) | **one** runtime holder class, one instance per `open` | every cell-side field is a forwarding getter/setter |

The chains are created in the runtime **constructor** — a getter that did
`..` would build a new queue on every read and serialize nothing.

The nucleus:

- `NucleusBase.mask(..., others: (slots: slots))` stores the slots in the
  overflow slot; the exported `get<T>(fn, {fallback, orElse})` helper reads
  them and falls back to `principal`. Do **not** put the runtime in `user`
  — `evolve` does not copy `others` the same way, and the deputy walk needs
  this slot.
- `clone` allocates **no** runtime: its local record has no `others`, so
  `runtime` walks to the principal. It clones the receptor (unactivated)
  and materializes `Synapses()` unless the principal is terminal.
- `evolve` is a **named constructor, not a method**. A redirecting *method*
  returning the class type (`TallyNucleus<T> evolve(...) : this._(...)`)
  is misparsed by Dart as a constructor declaration — use
  `TallyNucleus.evolve(...)` exactly like `ValueNucleus.evolve`.
- `synapses ?? Synapses.enabled` in `evolve`: a `null` falls through the
  mask to `Synapses.disabled`, silently orphaning every observer linked to
  the derivative.
- Copy the constructor posture of the cell you are replacing (forceLock,
  context, testRule, ephemeralPolicy, bind). Do not silently change
  locking or gating while extracting.

### 3.2 The cross-library `_nucleus` rule (Phase 2)

`CellBase` declares a `final` library-private field `_nucleus`. Dart
private names are library-scoped, so a cross-package subclass **cannot
override it** — and `super._nucleus` is a compile error
(`undefined_super_member`). The framework's own `fromNucleus` stores the
nucleus under the framework-private name; your subclass needs its own typed
handle. There is exactly one safe pattern:

```dart
final class TallyCell<T> extends CellBase {
  TallyCell._(TallyNucleus<T> super.nucleus)
      : _nucleus = nucleus,     // runs BEFORE the super constructor body
        super.fromNucleus();

  final TallyNucleus<T> _nucleus; // shadow, not override, never late
```

- `super.nucleus` forwards the positional argument into
  `CellBase.fromNucleus(Nucleus nucleus)` — the framework stores its own
  copy.
- `_nucleus = nucleus` in the **initializer list** runs before the super
  constructor body, so the field is ready when your code reads it and the
  framework's body never sees an uninitialized member.
- A `late` field set in a constructor body is the trap `cell_tissue` hit:
  the framework's super body runs first. Never declare
  `late final TallyNucleus _nucleus;` on the cell.

Also know: `CellBase.fromNucleus` **clones an already-activated nucleus**
(`nucleus.isActivated ? nucleus.clone : nucleus`). Because `isActivated`
resolves the receptor through the principal chain, an evolved deputy
nucleus whose receptor falls back to the principal's activated receptor
reads as "activated" and gets cloned. Always build cells from **fresh,
unactivated** nuclei; after a clone your typed field and the framework's
stored nucleus would diverge.

### 3.3 The receptor (Phase 3)

A closure `Receptor((cell, pulse, {user}) => ...)` is fine for a simple
pass-through; a cell with more than one operation should use the
**one-stage dispatcher chain**:

```dart
final dispatcher = Instruction<TallyCell<T>, Pulse, Pulse>.future(
  (pulse, {cell, user, future, token}) {
    final host = cell!;
    final chosen = catalog[TallyCommand.of(pulse)]!;
    final out = chosen.call(pulse, cell: host, future: future, token: token);
    if (out != null) future?.call(result: out, token: token);
    return null; // the continuation owns the single broadcast
  },
);

final receptor = Receptor<Cell>.instruction(
  Instruction<TallyCell<T>, Pulse, Pulse>.chain([dispatcher]),
);
```

Why this exact wiring (all measured):

- **A custom `strategy` never receives the continuation.**
  `InstructionChain.call` invokes a strategy as
  `custom(pulse, cell: cell, user: _user)` — no `future` parameter — so an
  `Instruction.future` selected by a strategy has its resumed result
  silently dropped.
- **`InstructionBase.call` passes `token: null` into every long function.**
  A multi-stage chain therefore never resumes its *next* stage from an
  async instruction. One stage per chain; selection belongs in your own
  dispatcher.
- **The dispatcher returns `null` always.** A non-null return would be
  broadcast by `_proceed`, and the continuation would broadcast again —
  the forbidden double delivery.

The dispatcher receives the continuation and forwards it to the chosen
action; a synchronous action's non-null result is forwarded through the
same continuation; an asynchronous action calls it exactly once when its
turn finishes; a drop never calls it.

**Host type.** Build the receptor as `Receptor<Cell>`, not
`Receptor<TallyCell<T>>` (see the typed-receptor trap in §14). Action
bodies are instance methods reached through the framework's `cell`
argument — resolve the host there, never by capturing the constructor's
runtime local.

**The step wrapper.** `ReceptorBase._proceed` wraps every non-composite
incoming pulse:

```dart
pulse = pulse.isComposite ? pulse : (pulse.withStep(step) as PulseBase);
```

Inside any instruction, `pulse is MyCommand` is therefore **false** — the
runtime type is the framework's step wrapper. The wrapper delegates
`payload`, `type`, `source`, `context`, `policy`, `isGoverned`, and `trace`
through to the wrapped pulse. Consequences:

- Classify commands through **`pulse.type`** — have your command pulse
  report itself (or its action tag) as its own `type` tag.
- Read the wrapped payload through **`pulse.payload`**.
- Suppress echoes through **`pulse.source`** plus an event-kind check on
  `pulse.type` — never through `pulse is MemoryPulse`-style runtime checks.
- The base `Pulse` has no public `parent` getter; do not attempt to unwrap.

**The one-broadcast rule.** Exactly one of these may run per event:

| Path | Who broadcasts | Count |
|---|---|---|
| synchronous action returns a pulse | the framework's `_proceed` | 1 |
| dispatcher returns `null`, action resumes `future(result:)` | the receptor continuation (`synapses.call` on the host nucleus) | 1 |
| action also calls `synapses.call` itself | continuation plus the action | 2 — **forbidden** |
| dispatcher returns a pulse *and* resumes | `_proceed` plus the continuation | 2 — **forbidden** |

Two refinements:

- The pulse **cycle checker** is per-pulse and per-cell (identity-based):
  re-delivering the *same* pulse instance to the same registry is silently
  deduplicated. The forbidden pattern can appear to pass on one registry —
  it still completes the pulse early and double-delivers across
  registries. Write the two-observer test anyway.
- When the action is dropped at the dispatcher's synchronous `null`
  return, `_proceed` completes the **command pulse** immediately: the
  command's `onComplete` fires *before* any observer sees a resumed pulse.
  Public methods must await their own reply completer, never the command's
  `onComplete`.

Emissions that do **not** travel through the dispatcher continuation (a
write engine's late `stored` pulse, an attach observer's adopted pulse) are
the only places your cell may call `synapses` directly — through one
`_emit` helper — and that helper must mirror to the root cell's registry
when the acting host is a deputy (law 4 with two registries, one callback
each).

### 3.4 The apply gateway (Phase 4)

Stable tear-offs are the capability manifest:

```dart
late final Pulse Function({required Completer<void> reply}) _reset =
    _resetCommand;

@override
Iterable<Function> get modifiable => {apply<dynamic>, _set, _reset};
```

- Tear-offs are **per instance**: `identical(deputy._load, principal._load)`
  is false by construction. Narrowing rules map a function back to its
  action through the *host's* tear-offs, never through cross-instance
  identity or `toString()`.
- Each tear-off only builds the command pulse and returns it — no I/O. The
  instruction does the work. `CellBase.apply` invokes the tear-off via
  `Function.apply`, so the tear-off's named parameters are the command
  arguments (`{#reply: reply, ...}`).

What `validate.action` actually checks:

- `TestCell.action` runs two phases: **argument integrity** (every
  positional and named argument through `call`) and **action rules**
  (`_checkActionRules`). The second phase iterates only the rules listed
  inside `TestCell.chain` — a plain `TestCell(rule)` **never consults its
  rule for the action function**. For an action gate, wrap the rule:
  `TestCell.chain([rule])`.
- `TestCell.readOnly.action` returns `false` for every `Function` and
  `true` for pulses — read-only blocks actions, not observation.
- `TestCell.chain` is **conjunctive** (every rule must pass; then the
  parent).
- `CellBase.apply` consults the overridable `validate` getter — override
  `validate` (not `_nucleus.testRule`) when a subclass must layer rules on
  a shared nucleus.

Rejection vs. failure:

- `ApplyRejected` means the gate refused the tear-off; no instruction ran,
  no I/O happened. Surface it (the reference implementation throws
  `StateError('<action> rejected')`).
- Instruction failures (`MemoryCorrupt`, `MemoryConflict`, `StateError`)
  travel on the reply completer untouched — do not remap them onto
  `ApplyRejected`.
- `ApplyStaged` only occurs when the caller passed `tx:`; plain methods do
  not stage.
- The dispatcher must **not** validate a second time — `apply` already ran
  the gate. (Pulses arriving through direct `receptor.call`, e.g.
  transaction commits, are gated by `ReceptorBase.call`'s pulse
  validation.)

**Foreign hosts.** Downstream terminals created by `Cell.observe` inherit
the source cell's `testRule` through their `bind`, and they validate with
**themselves** as host. A rule that casts `host` to your cell type throws
a `TypeError` on the first broadcast to an observer. Action rules must be
host-tolerant (the skeleton's `allow` shows the pattern).

### 3.5 Identity (Phases 2, 5)

Do not implement anything — verify that you did not break what
`CellBase`/`NucleusBase` already provide: `==` and `hashCode` walk to the
**root principal** and compare by identity, and `Cell.id` walks the same
root. A deputy is therefore `==` its principal and shares its hash and id.
Do **not** override `==`/`hashCode` with a domain key; keep the domain key
as a plain public getter from the slots record.

### 3.6 Deputies and the unmodifiable view (Phase 5)

`Cell.deputy`'s signature is fixed; override it with the same parameters
and a covariant return type. The method:

1. Checks **causal integrity first**: both contexts non-system and the new
   context not descended from the current one → the same
   `StateError('Causal Integrity Violation: ...')` as the framework
   deputies. The framework reads its library-private `Context._parent`;
   cross-package code cannot. The published surface exposes ancestry only
   through `lineage`/`[]` — the reference implementation compares identity
   lineages and documents the approximation.
2. Returns `this` when every argument is at its default.
3. Otherwise builds a typed deputy:

```dart
super._(TallyNucleus.evolve(
  principal: bind._nucleus,
  bind: null,                       // law 5 for adopt-cells
  receptor: bind._nucleus.receptor.clone, // unactivated; fromNucleus activates
  testRule: identical(testRule, TestCell.allowAll)
      ? null
      : TestCell<Cell>.chain([bind._nucleus.testRule, testRule]),
  context: identical(context, DeputyContext.system) ? null : context,
  synapses: synapses,
  ephemeralPolicy: ephemeralPolicy,
));
```

Key rules:

- **`bind: null` for adopt-cells.** `ValueCell` deputies *do* bind, because
  `ValueCell.postProcessRule` projects the principal's pulse into the shared
  box. If your receptor *adopts* (a pulse writes state), a bind would
  re-adopt every principal emission — the echo guard cannot see it because
  the source is the principal. Bind only projection cells.
- **`receptor.clone`, unactivated.** `fromNucleus` activates it on the
  deputy. Never reuse the principal's activated receptor, and keep the
  receptor's host type `Cell` so the clone can activate on the deputy.
- **Deputy `modifiable`** = the principal's manifest plus this deputy's
  `apply` and its own tear-offs. Membership only sets the vetted bit; the
  deputy's chained rule is what narrows.
- **`deputy()` on a deputy** chains again — permissions can only shrink;
  default arguments return *that* deputy, not the principal.
- **A deputy's registry is its own.** Pulse delivery goes to the host that
  ran the action; mirror deputy-produced pulses to the root registry once
  so principal observers are not blind to a context-only deputy's writes.

**Action-set narrowing** (the reference `MemoryCell.allow`):

| Object | Result |
|---|---|
| your command pulse | `true` — the tear-off was already gated; rejecting here hangs the public method on its reply |
| any other `Pulse` | `true` only when the adopt/`apply` action is in the set |
| `Function` | `true` only when `host.actionOf(fn)` is in the set; everything else (including `Cell.apply`) is `false` |
| anything else | `true` (arguments, link objects) |

`actionOf` is an instance method comparing `identical(fn, _load)` etc.
against the host's tear-off fields.

**The unmodifiable view** is a deputy with `testRule: TestCell.readOnly`, a
`validate` override chaining `[principal.testRule, TestCell.readOnly,
dropAdopts]` (where `dropAdopts` returns `false` for every pulse that is
not a command), and **sealed methods**: every mutating public method throws
`UnsupportedError` *before* `apply`. `TestCell.readOnly` alone is not
enough — a method that forgot to call `apply` would skip `validate`
entirely. The view's `unmodifiable` returns `this` and its `deputy(...)`
returns `this` for every argument set. `value` still reads the shared
runtime.

### 3.7 Transactions (Phase 6)

A non-`ValueCell` participant is committed by the framework with a
governed pulse:

```dart
cell._nucleus.receptor.call(Pulse.governed(payload: value, source: cell));
```

Consequences:

- The classifier must map "governed, not a command" → the adopt action
  (the wrapper delegates `isGoverned` and `type`, so classify through
  those).
- Do **not** treat `source == this` as an echo for non-command pulses —
  the transaction's own commit pulse carries exactly that source.
- `Cell.transaction` **validates before commit** through the cell's
  `validate`; a narrowed deputy or the unmodifiable view that refuses the
  governed value raises `TransactionValidationException` and rolls back —
  value and store unchanged, but the caller must handle the exception.
- `CellBase.apply` is *not* called on the transaction path; the receptor is
  the seam. When a ledger is bound, `apply` records the **command** pulse
  while the graph observes the **resumed** pulse — keep those two objects
  distinct (law 10).

### 3.8 Lifecycle, locking, and governance (Phase 6)

- **`close()` is not invalidation.** `close`/`unload` latch ingress
  synchronously, flush once, detach, and release an owned store exactly
  once; `isInvalidated` stays the nucleus `EphemeralPolicy`'s flag.
- **An expired governed cell drops at `_proceed`**, before the dispatcher
  runs: `if (cell.isGoverned && cell.isInvalidated) return null;`. A public
  method that awaits its reply completer will then **never complete**.
  Document this drop on your API, and have callers check `isInvalidated`
  before driving a governed handle.
- **Lock posture.** `NucleusBase` defaults `forceLock: true` (reentrant);
  `Nucleus.evolve` omits the lock so deputies inherit the principal's.
  Keep one order and no inversion: if the nucleus lock is non-null, enter
  it before your runtime chains; the lock is reentrant because `apply` can
  run an instruction that waits on the same chain. `cell.async.apply` and
  your public methods should share one lock.
- **Async ingress ordering.** Async validators belong on an ingress chain
  that is ordered after the turn that accepted the pulse, so pulses adopt
  in arrival order, never completion order, and a validator in flight must
  not adopt after detach/close.

---

## 4. The AI build pipeline — pipeline rules

The pipeline is seven phases plus a final audit. Each phase block has the
same shape:

- **Laws covered** — which of the ten laws this phase satisfies.
- **Entry gate** — what must already be true (usually: the previous
  phase's exit gate, stated explicitly).
- **Work items** — numbered, imperative, in order.
- **Tests to add** — the test cases that pin this phase. All must pass.
- **Exit gate — do NOT proceed until** — the hard conditions for the next
  phase.
- **If a gate fails** — how to recover without papering over.

Additional rules:

1. Write the tests **with** the implementation, not after the whole cell
   compiles. A green gate is the definition of "done" for the phase.
2. Every phase ends by running the **entire** suite accumulated so far.
3. If a framework behavior contradicts an assumption, stop and record a
   spike probe (like the reference implementation's receptor probe): one
   throwaway test that measures the real behavior, with the verdict
   written into the test header. Update the Phase 0 decision record, then
   resume.
4. Never start a phase from a failing tree.

---

## 5. Phase 0 — Ground truth and decision record

**Laws covered:** all — this phase produces the design contract.

**Entry gate:** a requirement for a new cell type that §1 says warrants
`extends CellBase`.

**Work items:**

1. Pin the framework version (`dart pub deps`, record `cell` exactly) and
   note it in the decision record.
2. Read the five seam sources in the resolved package:
   `src/internal/cell.dart` (`CellBase`, `fromNucleus`, `apply`, the
   inherited `deputy`), `src/internal/nucleus.dart` (`NucleusBase`,
   `mask`, `get`), `src/receptor.dart` + `src/internal/receptor.dart`
   (`Instruction`, chains, `_proceed`, the continuation), and
   `src/test_cell.dart` + `src/internal/test_cell.dart` (`action`,
   `chain`, `readOnly`). Record file+line citations for every behavior the
   design relies on.
3. Write the **state inventory**: every mutable field with its initializer
   → one row per field, each marked "runtime holder".
4. Decide **adopt vs. project** (§3.6) and write it down — this decision
   rules Phase 5's `bind`.
5. List the **commands** (the action enum entries) and the public method
   that owns each.
6. Scaffold an empty `class MyCell<T> extends CellBase {}` stub and make
   `dart analyze` clean.

**Tests to add:**

- ☐ a compile-check test that constructs the stub through
      `CellBase.fromNucleus` (red is fine at this phase only if the stub
      is still empty — from Phase 1 onward the tree must be green).
- ☐ any spike probes for uncertain framework behavior, with the measured
      verdict in the test header.

**Exit gate — do NOT proceed to Phase 1 until:**

- the decision record contains: pinned version, adopt/project decision,
  state inventory, command list, and behavior citations;
- the stub compiles and analyze is clean;
- every uncertain framework behavior has either a citation or a green
  probe.

**If a gate fails:** resolve the uncertainty now. The cheapest bug is the
one not built yet.

---

## 6. Phase 1 — Nucleus and runtime holder

**Laws covered:** 2.

**Entry gate:** Phase 0 exit.

**Work items:**

1. Create the runtime holder class (`MyRuntime<T>`): every field from the
   state inventory, **same initializers**, chains created in the
   constructor.
2. Create the slots record typedef (`MySlots<T>`) with the immutable
   per-open configuration plus `runtime`.
3. Create `MyNucleus<T> extends NucleusBase`:
   - private `fromRecord` constructor;
   - public constructor mirroring the constructor posture of the cell
     being built (`forceLock`, `context`, `testRule`, `synapses`,
     `ephemeralPolicy`, `bind` — do not change defaults), with
     `others: (slots: slots)`;
   - `runtime`/`slots` getters using `get<T>(..., fallback: principal!)`;
   - typed `principal` override;
   - `clone` — no `others`, `receptor.clone`,
     `Synapses()` unless the principal is disabled;
   - `MyNucleus.evolve` — a **named constructor**, no `others`,
     `synapses ?? Synapses.enabled`.
4. Do **not** touch the cell class yet — the nucleus is independently
   testable.
5. Expose a `@visibleForTesting` seam for the runtime/nucleus if the
   nucleus type is not public.

**Tests to add (all must pass):**

- ☐ two constructions with different ids/slots → `!identical` runtimes.
- ☐ `clone` and `evolve` → `identical` runtime with the principal;
      identical chains (turn/write/ingress) and store/config references.
- ☐ slots fields immutable and exactly the constructor arguments.
- ☐ no second holder is allocated (a second read of `runtime` returns
      the same instance).

**Exit gate — do NOT proceed to Phase 2 until:** all tests green; analyze
clean; the cell class is still untouched (the nucleus stands alone).

**If a gate fails:** the holder or the walk is wrong — re-read §3.1.
Common causes: putting the runtime in `user`, giving `clone` a local
`others`, or making `evolve` a method.

---

## 7. Phase 2 — Cell wiring and identity

**Laws covered:** 1, 2.

**Entry gate:** Phase 1 exit.

**Work items:**

1. Give the cell the super-parameter constructor and the typed
   `_nucleus` shadow (§3.2). Never `late`; never `super._nucleus`.
2. Replace every moved mutable field with a forwarding getter/setter of
   the same name; public getters read the runtime; public config members
   forward to `slots`.
3. Build the factory (`open`-style): runtime → slots → **fresh** nucleus →
   `MyCell._(nucleus)`. Keep any constructor-body statements in the same
   order relative to `super` (e.g. an initial `load`) — a `late` field
   that throws when read early must still throw.
4. Keep every method body **unchanged** — if a body must change, the
   extraction is wrong.
5. Keep the domain key separate from `Cell.id`; nothing writes one into
   the other.

**Tests to add (all must pass):**

- ☐ two `open`s → `!identical` runtimes; setting one value leaves the
      other unchanged.
- ☐ `Cell.id != <domain key>` for two different keys.
- ☐ if replacing an existing cell: its entire pre-existing test suite
      passes **with no expectation edits**.
- ☐ inherited `deputy()` default still returns `identical(this)` (no
      custom deputy yet).

**Exit gate — do NOT proceed to Phase 3 until:** all tests green; the only
production diff is the nucleus type, the forwarders, and the constructor
pointing at `fromNucleus`; analyze clean.

**If a gate fails:** a behavior changed — diff the method bodies against
the pre-phase version and find the moved field that was not forwarded.

---

## 8. Phase 3 — Receptor and one-broadcast discipline

**Laws covered:** 4, 6, 10.

**Entry gate:** Phase 2 exit.

**Work items:**

1. If the cell has more than one operation: create the command pulse class
   (action tag + reply completer; **reports itself as its own `type`**;
   `iterator => [this]`; payload never carries the completer) and the
   action enum with the `of(pulse)` classifier — command → its action,
   governed/anything else → the adopt action.
2. Build the catalog: the synchronous adopt instruction returns the event
   pulse; the other instructions are `Instruction.future` bodies that
   enqueue on the runtime's turn chain, complete the command reply, and
   then call `future(result: event, token: token)` exactly once. Drops
   never call `future`.
3. Build the one-stage dispatcher chain (no `strategy`) and install it
   with `Receptor<Cell>.instruction(...)`. Delete the old closure **in the
   same edit** — a cell with both delivers every pulse twice.
4. Echo/cycle suppression through the delegating `type`/`source` surface
   (§3.3) — never through runtime-type checks.
5. No instruction may call `synapses` itself. Non-dispatcher emissions
   (write engine, attach observer) go through one `_emit` helper.

**Tests to add (all must pass):**

- ☐ one action + one observer → exactly one callback, carrying the
      **resumed event pulse** (never the command; assert the runtime type
      and payload).
- ☐ two observers → one callback each.
- ☐ forbidden-pattern probe: an action that also calls `synapses.call`
      delivers twice — the review marker (§3.3). Production never does.
- ☐ echo of the cell's own emitted pulse back into the receptor → no
      re-adopt, no write, no broadcast.
- ☐ `removed`/`unloaded` terminal events from a chained cell of the same
      family → dropped.
- ☐ a governed pulse → only the adopt action runs; exactly one write is
      scheduled.
- ☐ two overlapping public operations → serialized on the turn chain;
      one compare-and-swap attempt; no hot loop.
- ☐ a drop never calls the continuation, and the command's `onComplete`
      fires before any observer sees a resumed pulse (assert the order);
      the public method awaits its own reply completer.

**Exit gate — do NOT proceed to Phase 4 until:** all tests green; every
pre-phase test green; a grep confirms no instruction body references
`synapses.call`; the old closure is gone.

**If a gate fails:** isolate with a spike probe (Phase 0's rule 3). The
usual suspects: classification through `pulse is MyCommand` (wrapper!),
a `strategy` on the chain (no continuation), or the dispatcher returning a
non-null result.

---

## 9. Phase 4 — The apply gateway

**Laws covered:** 3, 7, 10.

**Entry gate:** Phase 3 exit.

**Work items:**

1. Stable tear-off fields, one per command; `modifiable` manifest
   `{apply<dynamic>, ...tear-offs}`. Tear-offs only build the command
   pulse.
2. Rewrite public methods as the `apply` + `Completer` wrapper (§3.4):
   build the `ApplyCommand`, submit through `apply`, return the reply
   future; `ApplyRejected` → `StateError('<name> rejected')`; async
   outcomes handled; instruction errors travel on the reply untouched.
3. Add `actionOf(Function)` — `identical` against the tear-off fields.
4. Add the narrowing rule factory (`allow(Set<MyAction>)`) installed
   through `TestCell.chain`, host-tolerant (§3.4).

**Tests to add (all must pass):**

- ☐ every public mutating method's tear-off is in `modifiable`.
- ☐ a tear-off rejected by a test rule → `ApplyRejected` from `apply`,
      instruction count 0, no I/O; the public method surfaces the
      rejection.
- ☐ instruction failures keep their original types (corrupt / conflict /
      closed cell) — not remapped onto `ApplyRejected`.
- ☐ the rule tolerates a foreign host (an observer terminal inherited
      the rule through its bind).
- ☐ a command pulse is never broadcast — observers only ever see event
      pulses.

**Exit gate — do NOT proceed to Phase 5 until:** all tests green; every
mutation path begins with `apply`; analyze clean.

**If a gate fails:** check whether the rule sits in `TestCell.chain`
(plain rules do not gate actions), or whether a "fast path" method still
bypasses `apply`.

---

## 10. Phase 5 — Deputies and the unmodifiable view

**Laws covered:** 1, 5, 7.

**Entry gate:** Phase 4 exit.

**Work items:**

1. Override `deputy()` with the fixed `Cell.deputy` signature and a
   covariant return type: causal-integrity check (§3.6), default-arguments
   short-circuit returning `this`, then the typed deputy.
2. Build `_MyDeputy<T> extends MyCell<T> with Deputy<MyCell<T>>` on
   `MyNucleus.evolve` (§3.6): `bind: null` for adopt-cells (`bind: bind`
   only for projection cells), `receptor.clone` unactivated, additive
   `TestCell.chain` rule, context/synapses/ephemeralPolicy as given.
3. Deputy `modifiable` = principal's manifest + this deputy's `apply` +
   its own tear-offs; deputy `unmodifiable` delegates to the principal's
   cached view.
4. Build `UnmodifiableMyCell`: `validate` chains
   `[principal.testRule, TestCell.readOnly, dropAdopts]`; **seal every
   mutating method** with `UnsupportedError` before `apply`; `deputy(...)`
   and `unmodifiable` return `this`; cache the view in a `late final` on
   the principal.
5. Add the root-registry mirror (§3.3): when the acting host is not the
   root cell, the dispatcher continuation wrapper and the `_emit` helper
   deliver once to the root registry and once to the host registry.

**Tests to add (all must pass):**

- ☐ `deputy()` with default arguments → `identical` to the receiver, on
      both the principal and a deputy.
- ☐ context that is not a descendant of the current context →
      `StateError`, and no extra cell.
- ☐ action-set deputy: allowed action works; disallowed action rejects
      and writes nothing; `identical` runtime with the principal;
      `deputy == principal`, same `hashCode`, same `id`, `id != domain key`.
- ☐ deputy of a deputy with a wider set → the disallowed action is still
      rejected (sets only shrink).
- ☐ context-only deputy action → one write; principal observer called
      once; deputy observer called once; the same observer on both → two.
- ☐ `unmodifiable` mutating methods → `UnsupportedError`, store
      unchanged; `deputy(...)`/`unmodifiable` return the view itself.
- ☐ `unmodifiable.value` reflects a principal save; observers of the
      view do **not** hear principal emissions.

**Exit gate — do NOT proceed to Phase 6 until:** all tests green; a deputy
nucleus has no `bind` (adopt-cells) and no local runtime; analyze clean.

**If a gate fails:** the three usual causes — deputy `bind`-ed when it
adopts (re-adoption), receptor reuse instead of `receptor.clone`, or the
missing root-registry mirror (principal observers silent).

---

## 11. Phase 6 — Transactions and lifecycle

**Laws covered:** 8, 9.

**Entry gate:** Phase 5 exit.

**Work items:**

1. Confirm the governed commit path (§3.7): the classifier routes it to
   the adopt action and the same `validate` applies. Do not treat the
   transaction's `source == this` as an echo.
2. Confirm and pin the lifecycle contract (§3.8): latch at call time,
   flush once, release once, idempotent `close`, `close` never sets
   `isInvalidated`.
3. Document the expired-governed-cell drop: `_proceed` rejects before the
   dispatcher, so reply-completer-based public methods never complete.
   State this on the affected APIs.

**Tests to add (all must pass):**

- ☐ `Cell.transaction` commit through the principal → adopts.
- ☐ commit through a narrowed deputy and through `unmodifiable` →
      `TransactionValidationException`, value and store unchanged.
- ☐ `close()` twice is a no-op; an owned store closes exactly once;
      `save`-after-`close` keeps its original error.
- ☐ `close()` does not set `isInvalidated`.
- ☐ a deputy whose `EphemeralPolicy` is already invalidated → the next
      command is dropped before any store read or write (assert the
      counters, and that the public future stays pending).

**Exit gate — do NOT proceed to Phase 7 until:** all tests green;
lifecycle behavior is documented on the public API.

**If a gate fails:** re-read §3.7/§3.8 — transaction validation happens
*before* commit, and the expired-cell drop happens at `_proceed`, not in
your code.

---

## 12. Phase 7 — Final audit and release docs

**Laws covered:** all ten.

**Entry gate:** Phase 6 exit.

**Work items:**

1. Run the complete [verification checklist](#13-verification-checklist-by-phase)
   top to bottom — every box checked.
2. Run the full test suite plus `dart analyze`; both clean.
3. Run or compile the package examples; they must be unchanged or
   intentionally updated.
4. Update the README (capabilities, an honest-caveats section listing the
   package's real limitations in plain language) and the CHANGELOG
   (version bump, user-visible behavior, tests).
5. Record the "verified against" line: framework version, resolved
   source, date.

**Tests to add:** none — this phase audits.

**Exit gate — the work is DONE when:** all checklist boxes are checked,
the full suite is green, analyze is clean, and the docs describe the cell
the tests proved.

**If a gate fails:** return to the failing phase, fix, and re-run the
pipeline from that phase forward. Do not release a cell with an unchecked
law.

---

## 13. Verification checklist (by phase)

Copy this into the PR description and check the boxes as the phases land.

### Phase 0 — Ground truth
- ☐ pinned `cell` version recorded; seam sources cited
- ☐ decision record: adopt/project, state inventory, command list
- ☐ stub compiles; analyze clean

### Phase 1 — Nucleus & runtime (law 2)
- ☐ two constructions → `!identical` runtimes
- ☐ `clone`/`evolve` → `identical` runtime, chains, and config
- ☐ cell has **no** mutable fields after the move

### Phase 2 — Cell wiring & identity (laws 1, 2)
- ☐ constructed only via `CellBase.fromNucleus`; `_nucleus` shadow in the
      initializer list, never `late`
- ☐ two `open`s independent; `Cell.id != <domain key>`
- ☐ pre-existing suites green with no expectation edits

### Phase 3 — Receptor & broadcast (laws 4, 6, 10)
- ☐ one action → one callback with the resumed event pulse
- ☐ two observers → one callback each
- ☐ forbidden double-delivery probe → two callbacks (review marker)
- ☐ echo / removed / unloaded → dropped without write
- ☐ governed pulse → adopt action only; one write scheduled
- ☐ overlapping operations serialized; no hot loop
- ☐ drop completes the command before any observer; public method awaits
      its own completer

### Phase 4 — Gate & manifest (laws 3, 7, 10)
- ☐ every mutation in `modifiable`, through `validate.action`
- ☐ rejected tear-off → `ApplyRejected`, count 0, no I/O
- ☐ instruction errors keep their original types
- ☐ rule tolerates a foreign host

### Phase 5 — Deputy & unmodifiable (laws 1, 5, 7)
- ☐ default deputy `identical` on principal and deputy
- ☐ non-descendant context → `StateError`, no cell
- ☐ narrowed deputy: allowed works, disallowed rejects, runtime shared,
      `==`/`hashCode`/`id` root-based
- ☐ deputy-of-deputy only shrinks
- ☐ deputy action mirrored: principal observer 1, deputy observer 1,
      both → 2
- ☐ unmodifiable sealed (`UnsupportedError`), view returns itself, value
      live, view observers do not hear principal emissions

### Phase 6 — Transactions & lifecycle (laws 8, 9)
- ☐ governed commit adopts on the principal
- ☐ narrowed deputy / unmodifiable commit → `TransactionValidationException`,
      unchanged
- ☐ `close` idempotent; owned store released once; `close` ≠ invalidated
- ☐ invalidated governed deputy → next command dropped before I/O

### Phase 7 — Release
- ☐ full suite green; analyze clean; examples run
- ☐ README + CHANGELOG updated; verified-against line recorded

---

## 14. Traps and failure modes

All measured at cell 2.2.0 (or fixed in the reference implementation).
Read the symptoms first — each looks like an unrelated bug.

| Symptom | Cause | Fix |
|---|---|---|
| `super._nucleus` compile error; "undefined super member" | cross-library private names cannot override | super-parameter + initializer-list field (§3.2) |
| First broadcast to an inherited `_CellDeputy` asserts `'isActivated'` | the cloned receptor's host type is your cell type; `late final C cell` can't hold the deputy, `activate` swallowed the `TypeError` | host the receptor as `Receptor<Cell>`; dispatch dynamically (§3.3) |
| Instruction sees the wrapper; `pulse is MyCommand` always false; casts throw | `_proceed` wraps every non-composite pulse with `withStep` | classify via `pulse.type`, read `payload`/`source` (§3.3) |
| Resumed async result never reaches observers | a chain `strategy` never receives the continuation | one-stage dispatcher chain, no strategy (§3.3) |
| Second chain stage never runs after an `Instruction.future` | `InstructionBase.call` passes `token: null` into long functions | one stage per chain (§3.3) |
| Action gate rule is never consulted; everything passes | a plain `TestCell(rule)` gates arguments/pulses only | wrap in `TestCell.chain([rule])` (§3.4) |
| Observer terminal throws `TypeError` in your rule | terminals inherit the source rule via `bind` and validate as themselves | host-tolerant rules (§3.4) |
| Two callbacks expected, one observed | per-pulse cycle checker dedupes the same instance on one registry | test with two registries; the pattern is still forbidden (§3.3) |
| `MySlots<T>(...)` "isn't a function"; record assignment type errors | record typedefs are types, not constructors; literals must carry the **exact** field set | `final MySlots<T> slots = (a: ..., b: ...);` include every field (§3.1) |
| Redirecting `MyNucleus<T> evolve(...) : this._()` misparses as a constructor | method returning the class type + redirecting initializer is the constructor grammar | declare `MyNucleus.evolve(...)` as a named constructor (§3.1) |
| `Instruction.chain<C,I,O>` / `Receptor.instruction<C>` syntax errors | type arguments go on the class, before the named constructor | `Instruction<C,I,O>.chain(...)`, `Receptor<Cell>.instruction(...)` |
| Deputy re-adopts principal pulses; writes double | adopt-cell deputy was `bind`-ed to the principal | `bind: null` for adopt-cells (§3.6) |
| `CellBase.fromNucleus` silently swaps your nucleus | an "activated" nucleus (receptor resolved through principal) is cloned | always build cells from fresh nuclei (§3.2) |
| `load()` future never completes on an expired governed deputy | `_proceed` drops before the dispatcher; the reply completer never runs | document the drop; check `isInvalidated` (§3.8) |
| Command's `onComplete` fires before the observer sees the result | the dispatcher's synchronous `null` return completes the command at `_proceed` | public methods await the reply completer, never the command's `onComplete` (§3.3) |
| Causal-integrity check can't read `context._parent` | `_parent` is library-private to the framework | use the published lineage surface and document the approximation (§3.6) |

---

## 15. Complete annotated skeleton

A minimal but complete adopt-style cell, phase-labeled: one value, one
`set` command through the gate, a deputy, and an unmodifiable view. Every
rule from the phases is applied; comments cite laws and phases. This
skeleton compiles against cell 2.2.0.

```dart
import 'dart:async';

import 'package:cell/cell.dart';

// ── Phase 1 · mutable holder (law 2) ─────────────────────────────────────
class TallyRuntime<T> {
  TallyRuntime(this.value);
  T? value;
}

typedef TallySlots<T> = ({TallyRuntime<T> runtime});

// ── Phase 1 · nucleus (law 2) ────────────────────────────────────────────
class TallyNucleus<T> extends NucleusBase {
  TallyNucleus._(super.record) : super.fromRecord();

  TallyNucleus({
    required TallySlots<T> slots,
    Cell? bind,
    Context context = Context.system,
    Receptor receptor = Receptor.passThrough,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
    EphemeralPolicy? ephemeralPolicy,
    bool forceLock = true,
  }) : this._((
          local: NucleusBase.mask(
            bind: bind,
            context: context,
            receptor: receptor,
            testRule: testRule,
            synapses: synapses,
            ephemeralPolicy: ephemeralPolicy,
            forceLock: forceLock,
            others: (slots: slots),
          ),
        ));

  TallyRuntime<T> get runtime => get<TallyRuntime<T>>(
        () => record.local.others.slots.runtime,
        fallback: () => principal!.runtime,
      );

  @override
  TallyNucleus<T>? get principal =>
      super.principal as TallyNucleus<T>?;

  @override
  TallyNucleus<T> get clone {
    final handle = inheritable;
    return TallyNucleus<T>._((
      local: NucleusBase.mask(
        bind: handle.bind,
        context: handle.context,
        receptor: handle.receptor.clone,
        testRule: handle.testRule,
        ephemeralPolicy: handle.ephemeralPolicy,
        synapses:
            synapses != Synapses.disabled ? Synapses() : Synapses.disabled,
        forceLock: lock != null,
      ),
      principal: this,
    ));
  }

  TallyNucleus.evolve({
    Cell? bind,
    Context? context,
    Receptor? receptor,
    TestCell? testRule,
    Synapses? synapses,
    EphemeralPolicy? ephemeralPolicy,
    required TallyNucleus<T> principal,
  }) : this._((
          local: NucleusBase.mask(
            bind: bind,
            context: context,
            receptor: receptor,
            testRule: testRule,
            synapses: synapses ?? Synapses.enabled,
            ephemeralPolicy: ephemeralPolicy,
          ),
          principal: principal,
        ));
}

// ── Phase 3 · commands (laws 3, 10) ──────────────────────────────────────
enum TallyAction { set, reset }

final class TallyCommand<T> extends PulseBase<T?> {
  TallyCommand(this.action, {this.reply, this.value})
      : super(payload: null);

  final TallyAction action;
  final Completer<void>? reply;
  final T? value;

  /// The dispatcher classifies through `type`: the framework hands the
  /// instruction a step wrapper whose runtime type is not this class.
  @override
  dynamic get type => this;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;

  static TallyAction of(Pulse pulse) {
    final tag = pulse.type;
    if (tag is TallyCommand) return tag.action;
    return TallyAction.set; // governed commits and domain pulses adopt
  }
}

// ── Phase 2 · the cell (laws 1–10) ───────────────────────────────────────
final class TallyCell<T> extends CellBase {
  TallyCell._(TallyNucleus<T> super.nucleus)
      : _nucleus = nucleus,
        super.fromNucleus();

  final TallyNucleus<T> _nucleus; // shadow, initializer list, never late

  static TallyCell<T> open<T>({required T initial}) {
    final runtime = TallyRuntime<T>(initial);
    final TallySlots<T> slots = (runtime: runtime);
    final catalog = _catalog<T>();
    final dispatcher = Instruction<TallyCell<T>, Pulse, Pulse>.future(
      (pulse, {cell, user, future, token}) {
        final host = cell!;
        final chosen = catalog[TallyCommand.of(pulse)]!;
        final out = chosen.call(pulse, cell: host, future: future, token: token);
        if (out != null) future?.call(result: out, token: token);
        return null; // law 4: the continuation owns the broadcast
      },
    );
    return TallyCell<T>._(TallyNucleus<T>(
      slots: slots,
      receptor: Receptor<Cell>.instruction(
        Instruction<TallyCell<T>, Pulse, Pulse>.chain([dispatcher]),
      ),
    ));
  }

  static Map<TallyAction, Instruction<TallyCell<T>, Pulse, Pulse>>
      _catalog<T>() => {
            TallyAction.set: Instruction<TallyCell<T>, Pulse, Pulse>(
              (pulse, {cell, user}) => cell!._setAction(pulse),
            ),
            TallyAction.reset: Instruction<TallyCell<T>, Pulse, Pulse>(
              (pulse, {cell, user}) => cell!._resetAction(pulse),
            ),
          };

  T? get value => _nucleus.runtime.value;

  // ── Phase 4 · stable tear-offs (law 3) ─────────────────────────────────
  late final Pulse Function({required Completer<void> reply, required T value})
      _set = _setCommand;

  Pulse _setCommand({required Completer<void> reply, required T value}) =>
      TallyCommand<T>(TallyAction.set, reply: reply, value: value);

  late final Pulse Function({required Completer<void> reply}) _reset =
      _resetCommand;

  Pulse _resetCommand({required Completer<void> reply}) =>
      TallyCommand<T>(TallyAction.reset, reply: reply);

  @override
  Iterable<Function> get modifiable => {apply<dynamic>, _set, _reset};

  TallyAction? actionOf(Function fn) {
    if (identical(fn, _set)) return TallyAction.set;
    if (identical(fn, _reset)) return TallyAction.reset;
    return null;
  }

  static TestCell<Cell> allow(Set<TallyAction> allow) =>
      TestCell<Cell>.chain([
        TestCell<Cell>((object, {host, arguments, user}) {
          if (object is TallyCommand) return true;
          if (object is Pulse) return allow.contains(TallyAction.set);
          if (object is Function) {
            final h = host;
            if (h is TallyCell) {
              final action = h.actionOf(object);
              if (action != null) return allow.contains(action);
            }
            return false;
          }
          return true;
        }),
      ]);

  // ── Phase 3 · action bodies (laws 4, 6) ────────────────────────────────
  Pulse? _setAction(Pulse pulse) {
    // The wrapper hides the command's runtime type; `type` delegates to it.
    final tag = pulse.type;
    final T? next = tag is TallyCommand<T> ? tag.value : pulse.payload as T?;
    _nucleus.runtime.value = next;
    return Pulse<T?>(next); // the continuation owns the broadcast
  }

  Pulse? _resetAction(Pulse pulse) {
    _nucleus.runtime.value = null;
    return Pulse<T?>(null);
  }

  Future<R> _submit<R>(ApplyCommand command, Completer<R> reply, String name) {
    final outcome = apply(command);
    if (outcome is ApplyRejected) {
      return Future.error(StateError('$name rejected'));
    }
    if (outcome is Future<ApplyOutcome>) {
      return outcome.then((next) {
        if (next is ApplyRejected) throw StateError('$name rejected');
        return reply.future;
      });
    }
    return reply.future;
  }

  Future<void> set(T value) {
    final reply = Completer<void>();
    final ApplyCommand command = (
      function: _set,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{#reply: reply, #value: value},
      ),
      compensation: null,
    );
    return _submit(command, reply, 'set');
  }

  Future<void> reset() {
    final reply = Completer<void>();
    final ApplyCommand command = (
      function: _reset,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{#reply: reply},
      ),
      compensation: null,
    );
    return _submit(command, reply, 'reset');
  }

  // ── Phase 5 · deputy (laws 1, 5, 7) ────────────────────────────────────
  @override
  FutureOr<TallyCell<T>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    final bool isAttenuationRequested = ephemeralPolicy != null ||
        !identical(context, DeputyContext.system) ||
        !identical(testRule, TestCell.allowAll) ||
        !identical(synapses, Synapses.enabled);
    if (!isAttenuationRequested) return this;
    return _TallyDeputy<T>(
      this,
      context: context,
      testRule: testRule,
      ephemeralPolicy: ephemeralPolicy,
      synapses: synapses,
    );
  }

  @override
  late final TallyCell<T> unmodifiable = UnmodifiableTallyCell<T>._(this);
}

final class _TallyDeputy<T> extends TallyCell<T> with Deputy<TallyCell<T>> {
  _TallyDeputy(
    TallyCell<T> bind, {
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    EphemeralPolicy? ephemeralPolicy,
    Synapses synapses = Synapses.enabled,
  })  : _principal = bind,
        super._(TallyNucleus.evolve(
          principal: bind._nucleus,
          bind: null, // law 5: adopt-cells must not bind the principal
          receptor: bind._nucleus.receptor.clone,
          testRule: identical(testRule, TestCell.allowAll)
              ? null
              : TestCell<Cell>.chain([bind._nucleus.testRule, testRule]),
          context: identical(context, DeputyContext.system) ? null : context,
          synapses: synapses,
          ephemeralPolicy: ephemeralPolicy,
        ));

  final TallyCell<T> _principal;

  @override
  TallyCell<T> get unmodifiable => _principal.unmodifiable;

  @override
  Iterable<Function> get modifiable => {
        ..._principal.modifiable,
        apply<dynamic>,
        _set,
        _reset,
      };
}

final class UnmodifiableTallyCell<T> extends _TallyDeputy<T> {
  UnmodifiableTallyCell._(super.bind) : super(testRule: TestCell.readOnly);

  @override
  late final TestCell validate = TestCell<Cell>.chain([
    _principal._nucleus.testRule,
    TestCell.readOnly,
    _dropAdopts,
  ]);

  static final TestCell<Cell> _dropAdopts = TestCell<Cell>(
    (object, {host, arguments, user}) {
      if (object is TallyCommand) return true;
      return object is! Pulse;
    },
  );

  @override
  Future<void> set(T value) => throw UnsupportedError(
      'TallyCell: cannot call set() on the read-only view.');

  @override
  Future<void> reset() => throw UnsupportedError(
      'TallyCell: cannot call reset() on the read-only view.');

  @override
  TallyCell<T> get unmodifiable => this;

  @override
  FutureOr<TallyCell<T>> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) =>
      this;
}
```

What the skeleton deliberately omits so it stays readable — add these
where the phases call for them:

- the causal-integrity context check (§3.6, Phase 5) — the framework reads
  its private `Context._parent`; use the lineage approximation;
- the async action pattern (§3.3, Phase 3) — `Instruction.future` plus a
  reply completer, as in the reference implementation's `load`;
- the deputy root-registry mirror (§3.3/§3.6, Phase 5) — wrap the
  continuation and `_emit` so principal observers hear deputy-performed
  actions.

---

## 16. Pinned live signatures (cell 2.2.0)

```dart
// CellBase — the seam
abstract class CellBase implements Cell {
  CellBase({EphemeralPolicy? ephemeralPolicy, Cell? bind,
      Context context = Context.system, Receptor receptor = Receptor.passThrough,
      TestCell testRule = TestCell.allowAll, Synapses synapses = Synapses.enabled});
  CellBase.fromNucleus(Nucleus nucleus); // clones when isActivated
  // virtual members: apply, modifiable, validate, context, id, deputy,
  // unmodifiable, async, isInvalidated, isGoverned, isTerminal, hashCode, ==
}

// NucleusBase — the blueprint base
abstract class NucleusBase implements Nucleus {
  final record; // record.local.{inheritable|synapses|lock|user|others|bind}
  static Record mask({EphemeralPolicy? ephemeralPolicy, Cell? bind,
      Context? context, Receptor? receptor, TestCell? testRule,
      Synapses? synapses, bool forceLock = false, Record? user, dynamic others});
}
factory Nucleus({...}) = _Nucleus;
factory Nucleus.evolve(Nucleus principal, {ephemeralPolicy, bind, context,
    receptor, testRule, synapses, user, override}) = _Nucleus.fromRecord;

// Exported helper for the others-walk
T get<T>(Function fn, {Function? fallback, T? orElse});

// Instruction — the dispatcher building blocks
const factory Instruction(O? Function(I pulse, {C? cell, dynamic user}) fn,
    {dynamic user}) = _Instruction;
const factory Instruction.future(
    O? Function(I pulse, {C? cell, dynamic user,
        void Function({required Pulse? result, required dynamic token})? future,
        dynamic token}) fn, {dynamic user}) = _Instruction.future;
const factory Instruction.chain(Iterable<Instruction> instructions,
    {dynamic user,
     O? Function(I pulse, {C? cell, dynamic user})? strategy}) = InstructionChain;

// Receptor
factory Receptor(Pulse? Function(C cell, Pulse pulse, {dynamic user}) fn) = _Receptor;
factory Receptor.instruction(Instruction<C, Pulse, Pulse> instruction, {user}) = _Receptor;
Receptor<C> get clone; // shallow, unactivated
FutureOr<Pulse?> call(Pulse pulse);

// Apply
typedef ApplyCommand = ({Function function, ApplyArguments arguments,
    ApplyCompensation? compensation});
typedef ApplyArguments = ({List<Object?>? positionalArguments,
    Map<Symbol, Object?>? namedArguments});
FutureOr<ApplyOutcome<R>> apply<R>(ApplyCommand command, {ApplyTransactionScope? tx});

// Pulse — the wrapper reality
abstract class PulseBase<P> with IterableMixin<Pulse> implements Pulse<P>;
factory Pulse.governed({policy, context, P? payload, type, source, step,
    priority, onComplete, onError, onProgress}) = _Pulse;

// Observer / transaction seams
static EgressHandle<P> observe<P extends Pulse>(
    {required Cell source, required void Function(P) effect,
     bool initiallyStarted = true});
static TransactionScope transaction([...]);

// Deputy — the fixed signature you must mirror
FutureOr<Cell> deputy({DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll, EphemeralPolicy? ephemeralPolicy,
    Synapses synapses = Synapses.enabled});
```

Cross-reference the companion guides for the detailed semantics of each
seam: `HowTo-Nucleus.md`, `HowTo-Receptor.md`, `HowTo-Instruction.md`,
`HowTo-TestCell.md`, `HowTo-Cell.apply.md`, `HowTo-Transaction.md`,
`HowTo-DeputyContext.md`, `HowTo-EphemeralPolicy.md`.

---

## 17. Summary and key rules

| Phase | Delivers | Law |
|---|---|---|
| 0 | decision record: adopt/project, state inventory, commands, citations | — |
| 1 | `MyRuntime` + `MySlots` + `MyNucleus` (walk, clone, evolve) | 2 |
| 2 | `_nucleus` shadow, factory, forwarders, identity | 1, 2 |
| 3 | dispatcher chain, classifier, one broadcast, echo | 4, 6, 10 |
| 4 | tear-offs, `modifiable`, apply wrapper, narrowing rule | 3, 7, 10 |
| 5 | typed deputy (`bind` rule), allow sets, sealed unmodifiable, mirror | 1, 5, 7 |
| 6 | governed commit, close/lifecycle, expired-cell drop | 8, 9 |
| 7 | checklist, full suite, docs, version | all |

The one-line version: **one nucleus, one runtime, one gate, one broadcast,
one identity, deputies narrow, transactions honor the gate, and the
command is never the signal.**

When in doubt, re-read the ten laws (§2). A cell that satisfies all ten —
and passes every phase gate — is a true, fully functional citizen of the
framework.

---

## 18. AI Agent Guide

**Layer:** Cell — the extension seam for custom reactive nodes. Not a Flow
operator, not a Tissue book, not a value transform.

**When to use:** the BRD names a new kind of *retained state or command
surface* that `Cell.state` / `Cell.ingress` / `Cell.open` cannot express.
**When NOT to use:** anything expressible by composing the shipped
factories and operators; collection history (`cell_tissue`); causal history
(the `Ledger`).

**Execution protocol (mandatory):** run the pipeline in
[§5–§12](#4-the-ai-build-pipeline--pipeline-rules) strictly in order.

1. **Phase 0** — record the decision contract; cite or probe every
   framework behavior you rely on.
2. **Phase 1** — nucleus + runtime holder; green identity tests before the
   cell exists.
3. **Phase 2** — wire the cell through `fromNucleus` with the
   super-parameter `_nucleus` shadow; no method-body rewrites.
4. **Phase 3** — one-stage dispatcher receptor (no strategy), classify
   through `type`/`source`, exactly one broadcast per event.
5. **Phase 4** — every mutation through `apply` + stable tear-offs;
   `TestCell.chain` for action gates; host-tolerant rules.
6. **Phase 5** — deputies via `evolve` (no `bind` for adopt-cells),
   additive narrowing, sealed unmodifiable, root-registry mirror.
7. **Phase 6** — governed commits, lifecycle, expired-cell drop.
8. **Phase 7** — full checklist, full suite, analyze, docs, version.

**Gates are hard:** never start phase *N+1* while any phase-*N* test is
red, and never edit a test to match wrong behavior — update the Phase 0
decision record instead. Re-run the entire accumulated suite at the end of
every phase.

**Live signatures:** pinned in §16 at `cell: 2.2.0`.

**Reference implementation:** `packages/cell_memory`
(`MemoryCell` / `MemoryCellNucleus` / `MemoryCell.allow`), with its three
behavior suites (`memory_cell_nucleus_test`, `memory_cell_chain_test`,
`memory_cell_deputy_test`) mapping to phases 1–2, 3–4, and 5–6
respectively.

**Do NOT confuse with:** `Nucleus` (the blueprint base — see
`HowTo-Nucleus.md`), `implements Cell` (compiles, fails at runtime), or
subclassing `ValueCell` when a transform plus `Cell.state` would do.
