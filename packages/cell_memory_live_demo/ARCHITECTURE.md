# Kiosk Twins — Architecture Guide

The complete design and assembly story of the **Kiosk Twins** live demo:
how every layer is built from the Mitosis (Cell) framework packages, how
the pieces are wired together at boot, and how one causal chain travels
from an MCP-style tool call all the way to a memory revision, a ledger
entry, and a replayable receipt.

**Live demo:** <https://simon-m-lee.github.io/cell/kiosk-twins/>
**Source:** this package (mirrored in
`packages/cell_flutter/example/kiosk_twins`).

---

## 1. What the demo is

Two kiosk windows share one stock book. Stock, cash, and the orders
counter are *governed* books whose non-negative invariants are enforced
by **Tissue**. Orders travel through a four-stage **Flow** pipeline
(validate → reserve → settle → receipt). Every book lives behind a
**memory boundary** (`cell_memory`) that persists the latest value and a
revision/generation pair — either to the local file system or to
Firestore (`cell_memory_firebase`), where the generation protocol
closes the cross-process ABA race between the twins. The same domain is
exposed to a scripted **Mock MCP agent** through a real **Skin**
membrane (`cell_skin`), whose accepted calls produce receipts and
forensic ledger entries, and whose governance denials surface as real
`ApplyRejected` outcomes. The ledger hash chain is verified and replayed
by the framework's own `ReplayEngine` into a fresh graph — zero
divergences is the demo's causal-integrity claim, shown live on screen.

In recording mode (`DEMO_MODE`), the beats play themselves:

1. Cold boot — stock 24, cash $0.00, orders 0.
2. The Mock MCP agent drives the membrane: three brews, a restock, a
   settlement, and a below-zero restock **denial**.
3. Sync books — the memory boundary settles every write.
4. Verify & replay — zero divergences, with the banner on screen.
5. Receipts finale — ledger entries, receipts, and memory
   revisions/generations side by side.

The two-kiosk Firestore race and the process restart are manual beats
covered by the runbook and the CI acceptance gate.

---

## 2. The whole demo in one diagram

```text
                    ┌────────────────────────────────────────────┐
                    │                 Kiosk UI                  │
                    │   cell_flutter: CellBuilder / CellValue    │
                    │   Builder / CellListView — no setState     │
                    │   tabs: Kiosk · Mock MCP · Receipts · Replay│
                    └──────┬──────────────┬──────────────┬──────┘
            button path     │              │              │
            (Flow ingress)  │              │              │
                    ┌───────▼───────┐      │       ┌──────▼───────┐
                    │ OrderPipeline │      │       │  Replay pane │
                    │  cell_flow    │      │       │  cell core   │
                    │  4 Flow-      │      │       │  Ledger.verify│
                    │  Instructions │      │       │  ReplayEngine │
                    └───────┬───────┘      │       └──────▲───────┘
                            │ settle       │               │ entries
                    ┌───────▼───────────────────────────────┴───────┐
                    │              KioskBooks (domain)              │
                    │  cell_tissue: governed TissueValue books      │
                    │  cell:       orders Cell, denials ingress,    │
                    │              stockView/cashView mirrors       │
                    └───────┬───────────────────────────────┬───────┘
                            │ mutate once                  │ verdict pulses
                    ┌───────▼────────┐              ┌───────▼────────┐
                    │ MemoryBoundary │              │  KioskMembrane │
                    │  cell_memory   │              │   cell_skin    │
                    │ one remember() │              │ graph + ledger │
                    │  per book      │              │  + bindings    │
                    └───┬────────┬───┘              │  + 4-cell      │
                        │        │                  │  SkinMembrane  │
              ┌─────────▼──┐  ┌──▼───────────┐      └───────┬────────┘
              │ FileMemory │  │ Firebase-    │              │
              │ Store      │  │ MemoryStore  │      ┌───────▼────────┐
              │ (local)    │  │ (emulator)   │      │ MockMcpAdapter │
              └────────────┘  └──────────────┘      │ (implements   │
                                                    │  McpAdapter)  │
                                                    └───────────────┘
```

---

## 3. Package map — what each Mitosis package contributes

| Package | Role in the demo | Where |
|---|---|---|
| `cell` (core) | `Cell.state`, `Cell.ingress`, `TestCell`, `Pulse`, `ApplyOutcome`, `CellGraph`/`CellGraph.builder`, `bindLedger` + `Ledger` (hash chain, verify, tail, `entriesSince`), `InMemoryLedgerStore`, `RecordingJournal`, `ReplayEngine` + `ReplayOptions`, `CellGraphRegistry` (the replay twin's reset), `Cell.txApply` | every layer |
| `cell_tissue` | `TissueValue.create` + `TestTissue` — the governed books whose rules decide every mutation | `lib/domain/books.dart` |
| `cell_flow` | `FlowInstruction` gates + `FlowHandle` — the validate → reserve → settle → receipt pipeline | `lib/domain/pipeline.dart` |
| `cell_skin` | `SkinBindingTable` + `SkinBinding` + `JsonSchema`, `SkinMembrane.open` (the four-cell membrane), `SkinClient`, `WireMessage`/`WireRequest`/`WireResponse`/`WireError`, `SkinPulseTypes`, `McpAdapter` seam, `mcpToolSpecs` | `lib/skin/membrane.dart`, `lib/skin/mock_mcp_adapter.dart` |
| `cell_memory` | `MemoryStore`, `MemoryCell`, `remember()`, `MemoryWritePolicy`/`firestoreWritePolicy`, `MemoryConflict`, `MemoryEnvelope` (revision + generation), `FileMemoryStore`, `InMemoryMemoryStore` | `lib/boundary/memory.dart`, `lib/boundary/stores.dart` |
| `cell_memory_firebase` | `FirebaseMemoryStore` — the same envelope protocol against Firestore, generation-based conflict detection | `lib/boundary/firebase.dart` |
| `cell_flutter` | Reactive UI binding: `CellBuilder`, `CellValueBuilder`, `CellListView`, `StateHandle` — the UI never calls `setState` for domain values | `lib/ui/*.dart` |

---

## 4. The domain layer — Tissue books + Flow pipeline

### 4.1 `KioskBooks` (`lib/domain/books.dart`) — governed books

- **Tissue owns the invariants.** `stock` and `cash` are
  `TissueValue.create(..., testRule: TestTissue(...))` whose rule is
  `non-negative`. Every mutation — a brew, a restock, an adoption after
  restart — goes through `TissueValue.set`, which consults the rule
  first. A rejected proposal returns `false` and **nothing changes**;
  the caller turns that into a denial, never a partial write.
- **The rule never throws.** The framework invokes the `TestTissue` rule
  through several shapes — the action shape (the proposed value rides in
  `arguments.positionalArguments.first`), the element shape (the value
  is the `object` itself and `arguments` is a mutation-vector
  `Function`), and the link shape (the `object` is the downstream `Cell`
  an observer wants to register). `_nonNegativeRule` handles all three
  and fails closed on anything unrecognised; a throwing rule would be an
  integrity failure, not a verdict.
- **The books are the single write path.** `settle(OrderLine)` mutates
  stock −1, cash +price, orders +1; `restock(amount)`, `settleCash(price)`,
  and the `adopt*` methods all funnel through the same governed gates.
  A same-value mutation is a successful no-op, not a denial.
- **Value mirrors for the UI.** A governed `TissueValue` broadcasts
  `elementUpdated` records (not raw values) and its internal principal
  rejects downstream observer links when a typed `TestTissue` is
  attached. So `stockView` / `cashView` are plain `Cell.state` mirrors
  updated only after an accepted mutation — the books stay the source of
  truth and the UI binds to the mirrors.
- **`orders`** is a plain `Cell.state<int>` — no invariant to govern.
- **`denials`** is a `Cell.ingress<String>` that carries governance news
  to the UI banner. The gates decide; the ingress only broadcasts.

### 4.2 `OrderPipeline` (`lib/domain/pipeline.dart`) — Flow gates

The pipeline is four `FlowInstruction` gates composed with `cell_flow`:

| Gate | User | Decision |
|---|---|---|
| `validated` | `validate` | drops empty drink names |
| `reserved` | `reserve` | consults the stock book; refuses out-of-stock with a denial |
| `settled` | `settle` | the only mutation — `books.settle(line)` |
| `receipted` | `receipt` | stamps the final stage |

- The **UI path** emits an `OrderLine` into the `ordersIn` ingress
  (`pipeline.order(line)`); one observer per gate cell records the stage
  into the `feed` cell — the pipeline's side effects stay in observers,
  the gates stay pure.
- The **Skin path** uses `pipeline.settleNow(line)`: the membrane's gate
  has already decided the verdict, so the settle runs directly —
  **bypassing the ingress emit**. This exists for a real reason (see
  §10, lesson 2): inside the membrane dispatch, observer deliveries are
  captured by the recording journal, so the live UI feed would never
  fill. `recordFeed(line)` is then called by the adapter *outside* the
  dispatch to project the four stages into the UI feed. The refusal
  branches of `settleNow` mutate nothing; the membrane's rejection is
  the surface.

---

## 5. The memory boundary (`lib/boundary/memory.dart`) — `cell_memory`

- **One `remember()` per book.** `stock`, `cash`, `orders` each get a
  `MemoryCell` over the same store with an identity JSON codec and a
  `project` function that pulls the book value out of the observed
  pulse.
- **Seed-before-observe.** The store's latest value is handed back
  through `seed` *before* the observer attaches, so a restored value is
  never echoed back as a new write. Adoption goes through the same
  governed gates as any mutation — a stored value that violates the
  invariant (a corrupt record) fails the open with a `StateError`
  instead of being silently adopted.
- **Write policy per store.** Firestore caps each document at roughly
  one sustained write per second, so the Firebase store uses the shipped
  `firestoreWritePolicy` (debounced); the file and in-memory stores use
  `MemoryWriteMode.immediate`.
- **`saveAll()`** settles every book's pending write (the Sync button);
  **`dispose()`** settles and unloads, then closes the store when the
  boundary owns it.
- **`syncAll()` is the conflict path.** A `MemoryConflict` on a book
  means the other kiosk won the race: the boundary adopts the winner's
  payload through the governed gate and reports the winner's revision
  and **generation** in the denial banner — that cross-reference is the
  provenance the demo is about.

---

## 6. The network boundary (`lib/boundary/firebase.dart`) — `cell_memory_firebase`

- `bootFirebase()` boots `firebase_core` against the emulator
  (`FIRESTORE_EMULATOR_HOST` wins; defaults `127.0.0.1:8088` /
  auth `127.0.0.1:9099`; project `demo-cell-memory` unless
  `--dart-define=PROJECT=...`).
- Both kiosks sign in as **one fixed user** (`kiosk@example.com` /
  `kiosk-password`, created on first boot). Two anonymous sign-ins would
  be two accounts and two Firestore paths; the twins are one venue.
- `selectFirebaseStore()` returns the `FirebaseMemoryStore` — the same
  `MemoryStore` interface and the same envelope protocol as the file
  store, so **the boundary code above it is store-agnostic**.
- The generation protocol: each stored record carries a generation
  minted per record life. Remove-and-recreate on one kiosk, then a stale
  write from the other, is detected not by revision (which restarts) but
  by generation — `MemoryConflict` carries the new generation. This is
  the demo's close of the classic ABA race, pinned by
  `integration_test/race_test.dart` and, at the framework level,
  `packages/cell_memory_firebase/integration_test/two_client_test.dart`.

---

## 7. The Skin layer (`lib/skin/`) — `cell_skin`

### 7.1 `KioskMembrane` (`lib/skin/membrane.dart`)

Assembled in `build()`, in exactly this order:

1. **Command cells.** `reserveGate` / `drawerGate` are
   `Cell.state<bool>` cells whose `TestCell` rule is a `KioskGate`.
2. **Graph.** `CellGraph.builder(graphId)` registers the three book
   cells (`kiosk.stock`, `kiosk.cash`, `kiosk.orders`) and the two
   command cells (`reserve`, `drawer`). The graph id is stable across
   the live graph and its replay twin.
3. **Ledger.** `graph.bindLedger(store: InMemoryLedgerStore(genesisHash:
   Ledger.genesisHashOf(graph.id)))` — the hash-chained forensic ledger.
4. **Bindings.** `SkinBindingTable` registers the plan's three tools
   with `SkinBinding(cellId, functionName, target, function,
   argumentSchema)`:
   - `reserve.brew(String drink)` — target `reserveGate`, schema
     `{drink: string}`;
   - `reserve.restock(num amount)` — target `reserveGate`, schema
     `{amount: number}`;
   - `drawer.settle(num price)` — target `drawerGate`, schema
     `{price: number}`.
5. **Membrane.** `SkinMembrane.open(graph:, bindings:, ledger:,
   journal: RecordingJournal(), send: (_) {})` builds the framework's
   four-cell membrane from primitives: `buildInboundCell`
   (`Cell.ingress`), the `SkinRouter` (`Cell.asyncMap`, `concurrency:
   1`), the mux (`Cell.synthesis`), and the outbound cell
   (`Cell.observe`). The `send` writer is a no-op here because the Mock
   MCP adapter reads outcomes through the client.
6. **Client.** `SkinClient(membrane:)`.

`applyMCP(cellId, function, positional)` wraps
`graph.run(() => client.invoke(..., type: SkinPulseTypes.mcpToolsCall))`
— every tool call travels as a real `mcp.tools.call` wire pulse through
the real membrane, never as a direct Dart call. `manifest()` fetches the
wire catalogue the same way; `mcpToolSpecs(manifest)` renders the three
tool names in the agent pane.

### 7.2 `KioskGate` — the pre-execution verdict gate

The membrane's gate is a `TestCell` whose **`action` channel is the
veto point**:

- `action(action, host:, arguments:, command:)` receives the decoded
  call arguments via `command.arguments.positionalArguments`.
  `SkinBinding.command` wraps the stored closure in a fresh per-request
  function, so identity matching is impossible; the gate decides by the
  address's argument shape — a `String` first argument is a brew, a
  `num` first argument is a restock (reserve) or a settle (drawer).
- The verdict is computed from the arguments **plus the live domain
  state, before the binding function runs**:
  - brew: known drink **and** stock ≥ 1;
  - restock: `stock + amount ≥ 0`;
  - settle: `cash + price ≥ 0`.
- A refusal is therefore always **pre-mutation and honest**: the books
  never move, the binding never runs, and the membrane reports a real
  `ApplyRejected`.
- `call()` admits links, function actions, and decoded call arguments
  (the framework consults the same gate for link registration and
  argument integrity) and accepts `Pulse<bool>(true)` verdicts at commit
  time. It is *not* the apply veto — see §10, lesson 1.

### 7.3 `MockMcpAdapter` (`lib/skin/mock_mcp_adapter.dart`)

The scripted agent **implements the real `McpAdapter` seam**
(`start`/`close`) over an in-process scripted transport — no network, no
LLM, and the Mock label is on screen at all times:

- `start()` runs the fixed script: discovery
  (`membrane.manifest()` + `mcpToolSpecs`) → three brews → restock +6 →
  settle 5.50 → restock −99 (the denial beat). `pace` (used by
  DEMO_MODE) spaces the calls so the recording shows every beat.
- Each call is `membrane.applyMCP(...)`; the outcome switch handles the
  framework's three outcomes — `ApplyAccepted` (records the receipt id),
  `ApplyRejected` (records the reason; no receipt), `ApplyStaged` — plus
  `null` (the pending-receipt case where the authoritative receipt
  arrives on the ledger stream).
- After each call the adapter awaits `boundary.saveAll()` and snapshots
  the store rows into a **`ProvenanceRow`**: tool, outcome, receipt id,
  ledger sequence, and the stock/cash/orders **memory revisions and
  generations**. This is the demo's receipt ↔ ledger ↔ memory
  cross-reference, rendered in the Receipts pane.
- Accepted brews also call `pipeline.recordFeed(...)` *outside* the
  dispatch so the Flow pipeline feed fills on screen.

---

## 8. The replay story — `cell` core

- The ledger is the forensic record: every accepted apply lands as a
  hash-chained entry; the **denial is recorded as an unvetted entry** —
  the demo surfaces the framework's own verdict per entry rather than
  hiding it (see §10, lesson 3).
- `KioskMembrane.verifyAndReplay()` is the Replay pane's one-shot:
  1. `ledger.verify()` — walk the hash chain;
  2. `CellGraphRegistry.forceReset()` — the *one* test-only call the
     replay requires (the twin registers the same graph id; the live
     membrane keeps running on its already-materialised cells);
  3. build a fresh `KioskBooks` + `OrderPipeline` + `KioskMembrane` with
     the **same graph id** and `buildGraphOnly()` (cells + graph, no
     ledger, no membrane);
  4. `ReplayEngine.replay(ledger:, target:, options:
     ReplayOptions(failOnDivergence: false))`.
- Zero divergences with every entry replayed is the live claim; the
  `RecordingJournal` captured the effects along the way, and the replay
  serves them from the record instead of re-running them against the
  real world.

---

## 9. The UI layer (`lib/ui/`) — `cell_flutter`

- **No `setState` for domain values.** `CellBuilder<int>` /
  `CellBuilder<double>` bind the book cards directly to
  `books.stockView.cell` / `books.cashView.cell` / `books.orders.cell`;
  `CellListView` renders the pipeline feed and the receipts/ledger rows;
  `CellValueBuilder` renders the denial banner and the DEMO_MODE beat
  banner. The only `setState` calls in the app belong to button
  enablement and the replay pane's progress — never to domain data.
- **Four tabs.** Kiosk (books, buttons, pipeline feed), Mock MCP
  (transcript + run button), Receipts (provenance rows + forensic ledger
  rows side by side), Replay (verify & replay + zero-divergence banner).
- **The buttons are the manual beats:** Brew Flat White / Brew Cold
  Brew (the Flow ingress path), Restock +6, Drain −99 (the governance
  denial), Sync books (save), and **Remove stock record** — the manual
  race drill's first move, deleting the stock row so the next write
  mints a fresh generation and the twin's stale sync conflicts.

---

## 10. How it is assembled — the boot sequence (`lib/main.dart`)

```text
main()
 ├─ selectStore()                    STORE=file  → FileMemoryStore.directory('kiosk_state')
 │                                   STORE=firebase → selectFirebaseStore() (emulator)
 │                                   web → InMemoryMemoryStore
 ├─ books    = KioskBooks()          Tissue books + orders + mirrors + denials
 ├─ boundary = MemoryBoundary(books, store, ownsStore: true)
 ├─ await boundary.open()            one remember() per book; adopts the store's
 │                                   latest values through the governed gates
 ├─ pipeline = OrderPipeline(books)  the four Flow gates + feed
 ├─ membrane = KioskMembrane(books, pipeline)
 ├─ await membrane.build()           graph → ledger → bindings → membrane → client
 ├─ transcript / provenance cells    the agent's visible trace
 ├─ adapter  = MockMcpAdapter(membrane, boundary, transcript, provenance,
 │                             pace: demoMode ? 900 ms : null)
 ├─ ledgerRows cell + membrane.entries.listen(...)   live ledger tail → Receipts pane
 ├─ if (demoMode) DemoDriver(...).run()              the self-playing beats
 └─ runApp(KioskTwinsApp(... KioskScreen(... tabs ...)))
```

The assembly order matters and is worth reading as the architecture's
spine:

1. **Store first** — the boundary needs a `MemoryStore` before anything
   observes the books.
2. **Books before boundary** — `remember()` observes the book cells; a
   restored value seeds the domain before the observer attaches.
3. **Boundary before pipeline** — the books must be restored before
   anything can settle them.
4. **Pipeline before membrane** — the membrane's `reserve.brew` settles
   through the pipeline's direct path.
5. **Membrane before adapter** — the adapter calls the membrane; the
   ledger tail listener attaches after `build()` so the Receipts pane
   sees every entry from sequence 0.
6. **Demo driver last** — DEMO_MODE only starts once every layer above
   is live, which is why the recorded beats can exercise the whole
   stack.

---

## 11. One causal chain, end to end

### Accepted: `reserve.brew("flat white")`

```text
MockMcpAdapter._call
  → SkinClient.invoke(reserve, brew, positional: ['flat white'],
                     type: SkinPulseTypes.mcpToolsCall)
    → WireRequest → membrane.inbound (Cell.ingress)
      → SkinRouter (Cell.asyncMap, concurrency 1)
        → KioskGate.action: arg is String ∧ drink ∈ menu ∧ stock ≥ 1  ✔
          → _brew runs:
              pipeline.settleNow(OrderLine(flat white, 2.50))
                → books.settle: Tissue gates pass → stock 23, cash 2.50,
                  orders 1  (each book mutation is a governed write)
                → returns true → Pulse<bool>(true) → reserveGate accepts
          → receipt (ApplyAccepted) + ledger entry + WireResponse
            → mux → outbound (Cell.observe) → send: (_) {}
  → adapter: ApplyAccepted(receipt) → transcript line
  → adapter: pipeline.recordFeed(order)          (outside the dispatch)
  → adapter: boundary.saveAll()                  (settles the writes)
  → adapter: store.read('stock'|'cash'|'orders') → ProvenanceRow with
    receipt id, ledger seq, memory revisions + generations
  → ledger tail → Receipts pane row (vetted verdict as recorded)
```

### Denied: `reserve.restock(-99)`

```text
  → KioskGate.action: arg is num ∧ stock + (-99) ≥ 0  ✗
  → ApplyRejected, binding never runs, books never move
  → WireError-free rejection surfaces in the transcript; the ledger
    records the rejection entry (unvetted); the provenance row carries
    no receipt id.
```

### The race: remove-and-recreate beats a stale twin

```text
Kiosk A: Remove stock record        → generation g₁ dies
Kiosk A: next write                 → row recreated, generation g₂
Kiosk B: stale sync (still on g₁)   → MemoryConflict carrying g₂
  → boundary.syncAll adopts the winner through the governed gate
  → denial banner: "stock conflict at expected revision … generation g₂"
```

Every one of those steps is a framework primitive — no demo-specific
protocol exists; the demo composes the published seams.

---

## 12. Design decisions and lessons (the honest engineering notes)

1. **`TestCell.action` is the apply veto; `call` is not.** A `call`
   that returns `false` for a routed `Pulse(false)` does *not* reject
   the apply in this path — the membrane accepted it until the gate
   decided in `action`, using `command.arguments`. The demo's
   `KioskGate` therefore computes the verdict pre-execution from the
   decoded arguments plus the live books.
2. **The recording journal captures observer deliveries inside the
   membrane dispatch.** `pipeline.order(...)` (ingress emit) mutated the
   books but never filled the UI feed, and a direct `feed.update` inside
   the dispatch threw (`SkinError(transport_error): dispatch failed`).
   The fix is architectural: the binding runs the domain settle only;
   the adapter projects the UI feed *outside* the dispatch.
3. **Surface the framework's ledger truth.** The ledger records the
   denial as an unvetted entry and a brew as three entries (one per book
   write). The demo shows that as-is instead of claiming "the ledger
   only records accepted mutations".
4. **Adopt through the governed gate.** A stored value that violates the
   invariant fails the open (`StateError`) rather than being adopted.
   And the boundary **seeds on a miss with the initial value**, so tests
   that want an out-of-stock book must drain it through the domain
   (`restock(-24)`), not construct `initialStock: 0`.
5. **Receipts land asynchronously.** The client response's receipt may
   carry `ledgerSeq: null`; the authoritative entry arrives on the
   ledger stream. The tests poll for entries exactly like the Echo Home
   agent does.
6. **Windows packaging notes** (why `windows/CMakeLists.txt` and
   `windows/runner/main.cpp` are modified): CMake 4 (Visual Studio 2026)
   rejects the Firebase C++ SDK's `cmake_minimum_required(3.5)`, fixed
   with `CMAKE_POLICY_VERSION_MINIMUM 3.5`; a stale configure cache left
   the install prefix at `C:/Program Files/<app>`, fixed by forcing the
   prefix into the build tree; and `gdigrab` window capture needs the
   native title, which lives in `main.cpp` (`window.Create(L"Kiosk
   Twins", ...)`) — not in the Flutter app title.
7. **One fixed Firebase user for both kiosks.** Two anonymous sign-ins
   are two accounts and two document paths; the twins are one venue and
   must race on the same rows.

---

## 13. Test map — what pins what

| Test file | Guarantee |
|---|---|
| `test/books_test.dart` | the Tissue gates: non-negative stock/cash, settle moves all three books, restock/denial semantics, adoption no-ops |
| `test/pipeline_test.dart` | the four Flow stages fire in order; empty drinks dropped at validate; out-of-stock refused at reserve with no book movement |
| `test/restart_test.dart` | a file-store boot → brew → relaunch restores every book; a stored stock of −5 fails the open and is not adopted |
| `test/widget_test.dart` | the button beats: brew drops stock/settles cash/fills the feed; the drain is denied by governance (boundary injected, IO inside `runAsync`) |
| `test/skin_mcp_test.dart` | the Mock MCP script: the three tools in `mcpToolSpecs(manifest)`; books land at 27/13.50/3; the feed fills through the membrane path; accepted rows carry receipt ids + memory revisions/generations; the denial is a real `ApplyRejected` with no receipt; 16 sequential ledger entries; an out-of-stock brew mutates nothing |
| `test/replay_test.dart` | `ledger.verify()` then `ReplayEngine` into a fresh twin with the same graph id — zero divergences, every entry replayed |
| `test/demo_mode_test.dart` | DEMO_MODE completes every beat within its budget and ends with the recorded finale state |
| `integration_test/race_test.dart` | the two-kiosk race: a stale generation after remove-and-recreate is a `MemoryConflict` carrying the new generation (needs the emulator suite) |
| `packages/cell_memory_firebase/integration_test/two_client_test.dart` | the framework-level two-client generation race, run by CI with `chromedriver` + the Firestore emulator |

---

## 14. Run, record, deploy

- **Run local (file store):** `flutter run -d windows --dart-define=STORE=file`
- **Recording mode:** `flutter run -d windows --dart-define=STORE=file --dart-define=DEMO_MODE=true`
  then `tool/gif/record.sh` (ffmpeg `gdigrab` by the "Kiosk Twins"
  window title; a full portable build lives at `D:\opt\ffmpeg` on the
  author's machine, honoured via the `FFMPEG` variable) and
  `tool/gif/make_gif.sh` → `packages/cell_memory/doc/live-demo.gif` +
  `live-demo.png`, embedded in the `cell_memory` README.
- **Two-kiosk race:** launch the integration test under
  `firebase emulators:exec --only firestore,auth --project demo-cell-memory`
  (or run the GitHub Actions acceptance job) — see the runbook README
  for the exact commands.
- **Web deploy:** GitHub Actions builds this demo from the monorepo
  (path overrides resolve the unpublished packages) and publishes it to
  GitHub Pages at `/cell/kiosk-twins/`.
