# Skin-to-Cell — Design Record

**Date:** 2026-11-27
**Commit:** `4823e3126d8048b66a3891635e79595af00bdee2` (monorepo, 2026-11-26 01:54:35 +0100)

This record pins the ground truth behind the `SkinClient` conversion:
the resolved framework version, the seam citations the design relies on, the
state and command inventory, the adopt decision, the decisions the later
work needs (emission policy, adopt semantics, naming), the non-cell
justifications, and the integration seams between the cell and the
infrastructure. It is a design contract for the implementation and the
integration audit.

---

## A — Environment pinning

| Item | Value |
|---|---|
| `cell` (resolved) | **2.2.0** — local workspace source `packages/cell` (`rootUri: ../packages/cell`), **not** pub.dev |
| `cell_skin` | **1.0.0** — `packages/cell_skin` (workspace member) |
| `cell_flow` (resolved) | 1.2.0 — local workspace source `packages/cell_flow` (unused by this work) |
| `cell_tissue` (resolved) | 2.0.0 — local workspace source `packages/cell_tissue` (unused by this work) |
| Dart SDK | 3.11.5 (stable, windows_x64) |
| Baseline analyze | clean (no issues) |
| Baseline tests | **228/228 passed** (`dart test` in `packages/cell_skin`) |
| Workspace | All Cell-framework dependencies resolve **locally** from `packages/` via `resolution: workspace` |

Environment repair recorded for transparency (not part of the skin design):
`packages/cell_memory/pubspec.yaml` gained `resolution: workspace`, dropped a
`dependency_overrides: cell: path: ../cell` (illegal under workspace
resolution), and moved `lints` from `^5.0.0` to `^6.0.0` so the workspace
resolves. `dart pub get` is green at the monorepo root.

---

## B — Seam citations (cell 2.2.0, local `packages/cell`)

Every claim below was read, not remembered. File + line are against the
resolved local package.

### B.1 `src/internal/cell.dart` — `CellBase`, `fromNucleus`, `apply`, `deputy`, `unmodifiable`

| # | Line(s) | Claim the design relies on |
|---|---|---|
| C1 | 235–237, 276–289 | `CellBase` is the public extension seam; the framework stores the nucleus in its library-private `final Nucleus _nucleus` — a cross-package subclass cannot override it, so a typed shadow field is required. |
| C2 | 342–343 | `CellBase.fromNucleus(Nucleus nucleus) : _nucleus = nucleus.isActivated ? nucleus.clone : nucleus` — an **already-activated nucleus is silently cloned**; factories must build **fresh, unactivated** nuclei. |
| C3 | 350–355 | `fromNucleus` activates the nucleus and auto-links a `bind` upstream into the upstream's synapses — a deputy with `bind: principal` would re-adopt every principal emission. |
| C4 | 403–418 | Inherited `deputy` signature: `{EphemeralPolicy? ephemeralPolicy, DeputyContext context = DeputyContext.system, TestCell testRule = TestCell.allowAll, Synapses synapses = Synapses.enabled}`; all-default → `this`, else a framework deputy. |
| C5 | 421 | `validate => _nucleus.testRule` — overridable getter, the gate seam. |
| C6 | 470–542 | `apply`: `modifiable.contains(fn)` only sets the receipt's *vetted* flag; `validate.action(fn, host: this, arguments, command)` **always** runs before `Function.apply`; sync/async gates are awaited; a throwing gate → `ApplyRejected`; the tear-off result is run via `Function.apply`. |
| C7 | 552–573 | `_acceptExecuted`: a `Pulse` returned by a command function is routed through `_nucleus.receptor.call(result)` before `ApplyAccepted` — the tear-off pulse is the **command**; the receptor turns it into the event. |
| C8 | 576 | Default `modifiable` is `{apply<dynamic>}` — the override adds the cell's tear-offs. |
| C9 | 581–590 | `unmodifiable` is a `late final` cached read-only deputy on the principal. |
| C10 | 596–599 | `isInvalidated`/`isGoverned` are nucleus flags; `close()` must not set them. |
| C11 | 438–467, 263 | `hashCode`/`==` walk to the **root principal** (identity); `Cell.id` delegates to the nucleus id — do **not** override. |

### B.2 `src/internal/nucleus.dart` — `NucleusBase`, `mask`, `get`, `clone`/`evolve` shape

| # | Line(s) | Claim |
|---|---|---|
| C12 | 213–215, 232–259 | `NucleusBase.record` is `final`; `id` resolves a graph-registered name or `'nucleus:<identityHashCode(root)>'` — the cell id is **not** a domain key. |
| C13 | 662–671, 724–736 | `NucleusBase.mask(...)` accepts `dynamic others` and stamps it into the local record — the slots record lives in `others`. |
| C14 | `src/internal/commons.dart:1285` | `T get<T>(Function fn, {Function? fallback, T? orElse})` — exported through `cell.dart:153`; slot walkers use `get(..., fallback: () => principal!.x)`; a missing record field is treated as absence. |
| C15 | 433–449 | `isActivated` resolves the receptor through the principal chain — an evolved nucleus whose receptor falls back to the principal's activated receptor reads as activated and **is cloned by `fromNucleus`** (C2). |
| C16 | 493–501 | On `NucleusBase`, the `Synapses.enabled` flyweight materializes a **fresh** `Synapses()` per read — subclasses must cache it (the reference `MemoryCellNucleus` overrides `synapses` as `late final`). |
| C17 | 531 | `principal` walks `record.principal`; the typed override casts. |

### B.3 `src/receptor.dart` + `src/internal/receptor.dart` — `Instruction`, chains, `_proceed`, continuation

| # | Line(s) | Claim |
|---|---|---|
| C18 | receptor.dart:115–117, 170–174 | `Instruction(...)` is sync; `Instruction.future(...)` hands the body `future` + `token` — the continuation is invoked **only** when the body calls it. |
| C19 | receptor.dart:222–225, internal/receptor.dart:250–271 | `Instruction.chain` accepts a `strategy` whose signature has **no** `future` parameter; `InstructionBase.call` passes `token: null` into every long instruction — a custom strategy silently drops resumes; a multi-stage chain never resumes stage 2 from an async stage. One stage per chain; selection in the cell's own dispatcher. |
| C20 | receptor.dart:903–905 | `Receptor.instruction(Instruction<C, Pulse, Pulse> instruction, {user})` — host the receptor as `Receptor<Cell>` **and type the instruction chain `Instruction<Cell, Pulse, Pulse>`** (measured correction below). |
| C20a | receptor.dart:682–747 (measured) | **Typed-instruction trap (2.2.0 measurement):** a chain typed `Instruction<_ProbeCell, Pulse, Pulse>` accepted by `Receptor<Cell>.instruction` via class covariance still throws a `TypeError` at the covariant `cell` parameter when the host is an inherited framework deputy; the chain rule swallows it (line 733–739) and the pulse silently drops. The instruction's `C` must be `Cell`; the body resolves the host dynamically. |
| C21 | receptor.dart:986, internal/receptor.dart:1157+ | `Receptor.clone` is a shallow **unactivated** copy; `fromNucleus` activates it on the deputy. |
| C22 | internal/receptor.dart:792–812 | `ReceptorBase.call` runs the cycle checker and **pulse validation** before `_proceed` — transaction commits are gated here, not through `CellBase.apply`. |
| C23 | internal/receptor.dart:814–872 | `_proceed`: **governed + invalidated cells drop before the dispatcher** (816–818); every non-composite pulse is wrapped `pulse.withStep(cell._stepString)` (838–839) — inside any instruction `pulse is MyCommand` is **false**; classify via `pulse.type`/`pulse.source`; on a synchronous `null` return the command pulse completes immediately (845–857). |
| C24 | internal/receptor.dart:987–1012 | The dispatcher continuation broadcasts through `cell._nucleus.synapses.call(result)` — exactly one broadcast owner; an action that also calls `synapses.call` double-delivers (forbidden). |
| C25 | internal/pulse.dart:519–546, 897–962 | `_StepPulse` delegates `payload`, `source`, `type`, `context` through its parent chain — the wrapper reality is total. |

### B.4 `src/test_cell.dart` + `src/internal/test_cell.dart` — `action`, `chain`, `readOnly`

| # | Line(s) | Claim |
|---|---|---|
| C26 | test_cell.dart:88–98, 106 | `TestCell` extends `TestRule`; `allowAll` is a singleton; `readOnly` is a constant. |
| C27 | test_cell.dart:377–403, 424–449 | `TestCell.action` runs **argument integrity** (every argument through `call`) then the action rules; `TestCell.chain([rule])` is how an action gate actually fires. |
| C28 | test_cell.dart:215–235 | `TestCell.chain` is conjunctive (all rules, then the parent). |
| C29 | internal/test_cell.dart:117–126 | `TestCell.readOnly.action` returns `false` for **every Function** and `true` for pulses — read-only blocks actions, not observation. |

### B.5 `src/pulse.dart` + `src/internal/pulse.dart` — `PulseBase`, `withStep`, `isComposite`, `governed`

| # | Line(s) | Claim |
|---|---|---|
| C30 | pulse.dart:376–431, internal/pulse.dart:1299 (measured) | `Pulse.governed({..., Cell? source, ...})` carries the committing cell as `source` — a transaction's commit pulse has `source == this`; that is **not** an echo. **2.2.0 measurement:** such a pulse reports `isGoverned == false` — governed-ness derives from a `policy` or `context` (`isGoverned = policy != null || context != null`), so the echo guard keys on the payload vocabulary instead (see §C.4). |
| C31 | pulse.dart:907, internal/pulse.dart:865, 430 | `Pulse.type` is `dynamic` (a command instance can be its own tag); `withStep` wraps in `_StepPulse`; single pulses report `isComposite == false`. |
| C32 | internal/pulse.dart:668–793 | `PulseBase` constructor accepts the full metadata set — the command family extends this base with `payload: null`. |

### B.6 Deputy facts

| # | Line(s) | Claim |
|---|---|---|
| C33 | internal/deputy.dart:9–27 | The framework's own deputy **binds** the principal (projection deputy) via `Nucleus.evolve`. |
| C34 | internal/deputy.dart:29–46 | The causal-integrity check reads `context._parent` — **library-private to `cell`**; cross-package code approximates through the published `lineage`/`[]` surface and documents the approximation. |
| C35 | deputy.dart:32 | `Deputy<C extends Cell>` is the public mixin the typed deputy applies. |

---

## C — Design contract

### C.1 State inventory

| Field | Type | Initializer | Where | Written by | Read by |
|---|---|---|---|---|---|
| `membrane` | `SkinMembrane` | constructor arg | **slots** (immutable) | `open()` only | every command + `observe`/`ledger`/`events` |
| `runtime` | `SkinClientRuntime` | per `open()` | **slots** reference | `open()` only | every cell-side getter |
| `lastOutcome` | `ApplyOutcome<Object?>?` | `null` | runtime | `apply` action (success), `adopt` action (`ApplyOutcome` payload) | observers/metrics |
| `lastManifest` | `SkinManifest?` | `null` | runtime | `manifest` action (success), `adopt` action (`SkinManifest` payload) | observers/metrics |
| `lastError` | `SkinError?` | `null` | runtime | any failed action; `adopt` action (`SkinError` payload) | observers/metrics |
| `applyCount` | `int` | `0` | runtime | `apply` action (per membrane apply) | metrics |
| `closed` | `bool` | `false` | runtime | `close()` | every command's pre-check, `isClosed` |
| `verifySucceeded` | `bool` | `false` | runtime | `verify` action | observers |
| `turn` | `Future<void>` | `Future<void>.value()` **in the constructor** | runtime | each action enqueues; dispatcher drains | serialization of membrane calls |

`_nextCorrelationId` is **not** a field: it stays the global `nextCorrelationId('skin')`
utility, called inside the `apply` instruction. `SkinClient.events` is forwarded as
`events => membrane.responses` (plain stream accessor, not a command).

### C.2 Adopt vs project — **ADOPT**

**Decision:** `SkinClient` **adopts**; it does not project.
**Consequence:** deputies always evolve with `bind: null` — a deputy of an
adopt-cell must never bind its principal, or every principal emission is
re-adopted. `open()` keeps a `bind` parameter for forward-compatible
projection wiring, defaulting to `null`.
**Justification:** the cell has no upstream `Cell` to project from — it drives the
`SkinMembrane`, a collaborator held in slots. Its runtime state is written by its
own actions, not by upstream emissions.

### C.3 Command set and tear-off mapping

**Naming decision (measured):** the public membrane-call method is named
**`invoke`**, not `apply`. `Cell` already owns `apply` (the framework's command
gateway, internal/cell.dart:470); a same-named method with the
`SkinClient.apply(String cellId, String function, {...})` signature is an
`invalid_override` compile error on a `CellBase` subclass — Dart has no
overloading. The framework `apply` therefore **stays** the vetted command
gateway, and the former `SkinClient.apply` surface is renamed:

- the former facade's `SkinClient.apply(cellId, fn, {...})` → `SkinClient.invoke(cellId, fn, {...})`
- the former `RemoteCellClient.call(fn, {...})` → `RemoteClient.invoke(fn, {...})`

| Public method | Tear-off | Action | Reply type | Observer event |
|---|---|---|---|---|
| `invoke(cellId, function, {...})` (framework `apply` stays the command gateway) | `_applyCmd` | `SkinAction.apply` | `ApplyOutcome<Object?>?` | primary resumed `Pulse<WireMessage>` carrying the `WireResponse` |
| `manifest()` | `_manifestCmd` | `SkinAction.manifest` | `SkinManifest` | secondary `_emit` event `Pulse<WireMessage>` carrying the `WireManifestResponse` (see C.4) |
| `verify()` | `_verifyCmd` | `SkinAction.verify` | `void` (completes `null`) | none — no wire message exists (see C.4) |
| governed commit (no public method) | — | `SkinAction.adopt` | — | resumed governed-payload pulse |
| `observe(cellId)`, `ledger({since})`, `events` | **none** | — | — | plain stream accessors; **not** commands, **not** in `modifiable` |

Justification for `observe`/`ledger`/`events` staying out of the gate: observing is
not mutation. Forcing streams through `apply` would make subscription a vetted
capability and would violate the command-is-not-the-signal contract.

### C.4 Pulse family and emission decisions

```dart
enum SkinAction { apply, manifest, verify, adopt }

sealed class SkinCommand<T> extends PulseBase<T> {
  SkinCommand() : super(payload: null);
  @override dynamic get type => this;               // classify via type, never `is`
  @override Iterator<PulseBase> get iterator => [this].iterator;
}

final class SkinApplyCommand extends SkinCommand<Never> {
  // request (WireRequest), reply (Completer<ApplyOutcome<Object?>?>)
}
final class SkinManifestCommand extends SkinCommand<SkinManifest> {
  // reply (Completer<SkinManifest>)
}
final class SkinVerifyCommand extends SkinCommand<void> {
  // reply (Completer<void>)
}
```

- Payload is `null` for every command; completers live on the subclasses.
- `SkinCommand.of(Pulse pulse)` classifies through `pulse.type`:
  command instance → its action; everything else → `SkinAction.adopt`.
- **Echo suppression (2.2.0 design):** a non-command pulse whose
  `source == this` **and** whose payload is a `WireMessage` is dropped at
  the top of the dispatcher — the cell's own emitted event pulses carry
  wire messages and must not re-enter. Transaction commits carry domain
  values (`ApplyOutcome`, `SkinManifest`, `SkinError`) with `source == this`
  and adopt — never dropped. The guard cannot use `isGoverned` (C30).
- **Emission decisions:**
  - `apply` → the instruction resumes the continuation exactly once with
    `Pulse<WireMessage>(wireResponse)`. Reply resolves with
    `SkinClient.outcomeOf(response)` (never reimplemented). On error the
    completer completes with the error and the continuation is **not** called.
  - `manifest` → the instruction **drops the continuation** and, after the
    reply completer resolves, broadcasts a **secondary**
    `Pulse<WireMessage>(wireManifestResponse)` through the cell's `_emit`
    helper (the non-dispatcher emission path; root-registry mirror for
    deputies). Observers see zero dispatcher events and exactly one `_emit`
    event. This is the feed for `ManifestCell`.
  - `verify` → the instruction **drops** and emits nothing; the reply
    completer completes with `null` and `runtime.verifySucceeded = true`.
    No wire message exists to broadcast.
  - Drops never call `future`.

### C.5 The adopt action (governed commits)

A governed commit (`Pulse.governed(payload: value, source: cell)`, C30)
classifies to `SkinAction.adopt`. **Decision:** the adopt instruction writes
the payload into the runtime cache by kind and resumes the payload as the
event pulse:

| Governed payload | Write |
|---|---|
| `ApplyOutcome` | `runtime.lastOutcome = value` |
| `SkinManifest` | `runtime.lastManifest = value` |
| `SkinError` | `runtime.lastError = value` |
| anything else (incl. `null`) | no write (accepted no-op) |

`applyCount` is **not** incremented by adopt. The cell's gate must accept the
governed value or the transaction rolls back. `source == this` is normal on
this path and is **never** treated as an echo (C30).

### C.6 Unmodifiable view decisions

- `manifest` and `verify` are **sealed** on the view (`UnsupportedError`),
  like `invoke`: they write the runtime cache. `observe`, `ledger`, `events`,
  and all getters stay open.
- The view's `validate` chains `[principal.testRule, TestCell.readOnly,
  _dropAdopts]`; `_dropAdopts` permits command pulses (already gated) and
  rejects every other pulse, including governed commits.
- **Measured observation interaction (2.2.0):** downstream observer
  terminals inherit the source cell's rule through their `bind` and validate
  with themselves as host. A deputy narrowed with `allow(...)` that does not
  include `SkinAction.adopt` therefore **gates its own resumed event pulses
  at its observers** (the rule's pulse branch rejects them). Observation and
  narrowing are orthogonal: use a context-only deputy for observation, or
  include `adopt` in the allowed set. Same behaviour as the production
  reference (`MemoryCell.allow`).

### C.7 Lifecycle contract

- `close()` is a **cell** close, not a membrane close: latch
  `runtime.closed = true` synchronously, flush pending reply completers
  exactly once with `SkinError('closed', ...)`. Idempotent. Never sets
  `isInvalidated`.
- The expired governed-cell drop (C23: 816–818) means a public method
  awaiting its reply on an invalidated governed deputy **never completes** —
  documented on the affected APIs.

### C.8 Identity

`SkinClient` has **no domain key**. `Cell.id` walks the root principal as
`CellBase` provides (C11); `==`/`hashCode` are inherited.

### C.9 Export and doc-lint strategy

- New files live under `lib/src/client/`, imported by tests as
  `package:cell_skin/src/...` until the public surface is frozen; the barrels
  and the FEATURES-Skin machine lists are updated together at release time,
  keeping the public-API tests green at every intermediate state.
- New AI-guide doc blocks are added with the release docs, pinned at the
  release version; the hard-coded `cell_skin: 1.0.0` pin in
  `public_api_test.dart` moves to the new version as part of the release
  version bump.

### C.10 RemoteClient (deputy variant)

- **adopt**, no bind — same deputy rule as the principal cell.
- Two `final` relaxations, required by the design and behavior-neutral:
  `SkinClient` loses `final` (the remote subclasses it) and
  `SkinMembrane` loses `final` (the synthetic adapter implements it).
- `_RemoteMembrane implements SkinMembrane`: `request` → the transport
  closure, `responses` → the bound cell's observation stream, neutral stubs
  for the graph-derived members (they throw `UnsupportedError`), `ledger`
  → null, an in-memory idempotency store, `close` latches a flag. It is a
  slot value, never a cell.
- `RemoteClient` overrides `modifiable` to `{apply<dynamic>, _applyCmd}`,
  seals `manifest`/`verify` with `UnsupportedError`, routes `observe` to the
  bound stream, and throws `SkinError('not_supported')` from `ledger`.
  `RemoteClient.inProcess(SkinClient client, String cellId)` replaces the
  construction path of the former `RemoteCellClient.inProcess`; the
  legacy facade was removed in the release.
- The deputy narrowing pipeline is inherited unchanged.

### C.11 Composition cells

- `ManifestCell.bindTo(client)` is `Cell.state<SkinManifest?>` + a
  `Cell.observe` effect. **Measured (2.2.0):** committing a `SkinManifest`
  through a `ValueCell` inside a ledger scope throws (the framework's
  JSON-encodable check), so the effect schedules the state update in the
  root zone — outside the ambient scope. The state cell therefore lands one
  microtask after the event.
- `LedgerCell.bindTo` and `EgressCell.bindTo` are `Cell.observe` handles
  whose effects bridge the client's own filtered stream accessors
  (`ledger(since:)` / `observe(cellId)`) plus the client's resumed events;
  `stop()` cancels both.
- None of the three extends `CellBase`.

---

## D — Non-cell justifications (infrastructure stays infrastructure)

One paragraph per family; "why not a Cell" names a specific mechanism.

### D.1 `SkinMembrane` — NOT a Cell
**Reason:** infrastructure collaborator (serial router over four framework cells).
**Why not:** it neither adopts nor projects — it routes; its binding table is
sealed at `open()` (incompatible with the immutable nucleus record), and
`FileIdempotencyStore` owns a `RandomAccessFile.lock` whose synchronous
per-key semantics would deadlock against a nucleus lock/turn chain.
**Alternative:** the cell holds it in slots; membrane health observability, if
ever needed, is a separate composition — out of scope.

### D.2 `SkinBinding` / `SkinBindingTable` — NOT Cells
**Reason:** sealed registry frozen at membrane open.
**Why not:** no retained mutable state of its own after `seal()`; a cell would
add a gate to a lookup table with no runtime holder to mutate.

### D.3 `SkinAuth` + `AllowAllSkinAuth` — NOT Cells
**Reason:** stateless identity predicates.
**Why not:** no state to hold; the membrane invokes them inside the router —
moving them into cells would move an authorization decision off the pulse
path where it belongs.

### D.4 `ContextBridge` + implementations — NOT Cells
**Reason:** stateless translation from `SkinPrincipal` to `PulseContext`.
**Why not:** pure functions; a cell would need a runtime holder just to store
nothing.

### D.5 `SkinAuthorizer` (typedef) — NOT a Cell
**Reason:** it is a `typedef`, not a class. No extension possible; the membrane
calls it per request.

### D.6 `SkinCall` — NOT a Cell
**Reason:** a per-apply `Zone` value with stack lifetime.
**Why not:** its whole meaning is "visible on exactly this async stack" (zone
semantics); a cell would have to record it somewhere, defeating the zone's
lifetime. The membrane/router owns the zone (router_cell.dart:645); the cell
consumes it indirectly — never installs one.

### D.7 `IdempotencyStore` + implementations — NOT Cells
**Reason:** synchronous-per-key claim semantics (two claims in one isolate must
never both see an empty key).
**Why not:** queuing `claim` on a turn chain breaks the synchronous guarantee;
the file store already owns a real OS lock.

### D.8 `RestAdapter` / `McpAdapter` — NOT Cells
**Reason:** transport pores binding sockets/SDK handles.
**Why not:** they are the membrane's environment seam; a cell cannot own a
listening socket without blurring the close/release lifecycle, which belongs
to the adapter.

### D.9 All `Wire*` envelopes — NOT Cells
**Reason:** already-pulse payloads.
**Why not:** they travel as `Pulse<WireMessage>` payloads today; sub-classing
them into cells would make a serialization format into a reactive node — no
state, no commands.

### D.10 `SkinError` / `SkinCredentials` / `SkinPrincipal` / `CorrelationId` — NOT Cells
**Reason:** immutable value types.
**Why not:** no behavior, no retained state; they are the failure/identity
vocabulary the cell *uses*.

### D.11 `nextCorrelationId` (`correlation_id.dart`) — NOT a Cell
**Reason:** stateless isolate-wide utility.
**Why not:** a cell would need a runtime holder just to call a global counter
— pure ceremony.

---

## E — Integration seams (verified in the integration audit)

### S1 — `SkinCall` zone
**Owner:** the membrane/router (`SkinCall.run` around the target's apply,
`src/cells/router_cell.dart:645`) — **not** `SkinClient`.
**Correct design:** the cell calls `membrane.request` bare; it consumes the zone
the membrane installs. Measured (2026-11-27): `SkinCall.current` non-null
inside the target's `TestCell.action`, null at the caller side.

### S2 — `SkinPulses.stamp`
**Owner:** the binding's returned pulse, inside the membrane — **not** the cell.
**Correct design:** the resumed event carries the membrane's message as-is;
the cell never re-stamps.

### S3 — Dual visibility
**Fact:** a membrane response appears on `membrane.responses` **and** (for the
event pulse the cell emits) on the cell's synapses — distinct `Pulse`
instances, distinct subscription paths.

### S4 — Error channel
**Fact:** `SkinError` travels on the reply completer as
`Future.error(SkinError)`, **not** as `ApplyRejected(reason:)`.
`ApplyRejected` is reserved for the narrowing rule; the public wrapper
surfaces it as `SkinError('policy_rejected', ...)`.

### S5 — Slot value vs cell
`SkinMembrane` (and the remote variant's synthetic membrane) are **slot
values**, never cells. The cell never reads membrane internals — only the
public `request`, `responses`, `ledger`, `manifest` surface.
