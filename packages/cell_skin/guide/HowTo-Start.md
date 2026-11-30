# HowTo-Start

**Five steps from a bare Cell graph to a remote-capable skin.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

`cell_skin` puts a membrane between a [Cell](https://pub.dev/packages/cell)
graph and remote consumers — REST clients, MCP hosts, and Dart clients.
You keep the graph (gates, ledger, replay) exactly as it is; the skin
adds a wire surface without touching it.

This guide is the five-minute path. It is written in two parts:

- **Part I — Human Guide.** A runnable walkthrough: graph → binding table
  → membrane → client cell → egress stream, using the Echo Home scenario
  (a thermostat the whole family of guides reuses).
- **Part II — AI Coding Agent Decision Tree.** Procedural rules for AI
  prompt agents generating skin code.

---

# Part I — Human Guide

## When to use

- A requirement says "expose the graph over REST", "stream ledger
  entries", "bind a tool for MCP", or "let remote callers apply
  commands".
- You already have a working `Cell` graph and want a wire surface without
  touching it.

## When not to use

- Pure graph work — use `package:cell` directly.
- The decision layer — that is `cell_flow`.
- The books — that is `cell_tissue`.

## Step 1 — a graph

```dart
import 'package:cell/cell.dart';

final thermostat = Cell.state<int>(initial: 20);
final graph = (CellGraph.builder(graphId: 'home')
      ..register('home.living.thermostat', thermostat.cell))
    .build();
```

The graph id and the registered names are the wire addresses — choose
them as a public contract, not an afterthought.

## Step 2 — a binding table

```dart
import 'package:cell_skin/cell_skin.dart';

final bindings = SkinBindingTable()
  ..register(SkinBinding.state(
    cellId: 'home.living.thermostat',
    functionName: 'setTarget',
    target: thermostat.cell,
    nextValue: (int target) => target,
  ));
```

`SkinBinding.state` is the canonical write binding: the returned value
becomes one pulse routed through the target receptor, and the wire
receipt pairs with that one ledger row. The table is the whole exposure
registry — register everything **before** opening the membrane; it
seals at `open()`.

## Step 3 — open the membrane

```dart
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  journal: RecordingJournal(),
  send: (_) {}, // your transport's writer (or a no-op for in-process use)
);
```

`open()` validates every binding target against the graph, builds the
four-cell pipeline (inbound → router → egress → outbound) over it, and
seals the table.

## Step 4 — drive it with a client cell

```dart
final client = SkinClient.open(membrane: membrane);

final outcome = await client.invoke(
  'home.living.thermostat',
  'setTarget',
  positional: [21],
);
// ApplyAccepted(result: true) — a real framework ApplyOutcome.
print('${outcome.runtimeType} -> ${thermostat.cell.value}'); // 21
```

`SkinClient` is the in-process caller — a real `Cell` that runs every
mutation through the framework's `apply` → `validate.action` gateway and
broadcasts one resumed event per command. The method is named `invoke`,
not `apply`, because `Cell` already owns `apply` (the command gateway).

## Step 5 — observe the state change

```dart
client.observe('home.living.thermostat').listen((pulse) {
  final change = pulse.payload as WireStateChange;
  print('${change.cellId} -> ${change.payload}');
});
await client.invoke('home.living.thermostat', 'setTarget', positional: [22]);
// home.living.thermostat -> 22
```

Egress is `WireStateChange` — an observation, **not a reply**. With a
bound ledger it carries the ledger entry's own receipt; without one it
is honest with `pendingReceipt: true`. For a reactive composition
instead of a stream subscription:

```dart
final handle = EgressCell.bindTo(
  client,
  'home.living.thermostat',
  effect: (pulse) {
    final change = pulse.payload as WireStateChange;
    print('egress ${change.cellId} -> ${change.payload}');
  },
);
// ... later:
handle.stop(); // cancel the subscription and the observation
```

## The whole Echo Home in one listing

```dart
Future<void> main() async {
  // Domain graph.
  final thermostat = Cell.state<int>(initial: 20);
  final graph = (CellGraph.builder(graphId: 'home')
        ..register('home.living.thermostat', thermostat.cell))
      .build();

  // Exposure.
  final bindings = SkinBindingTable()
    ..register(SkinBinding.state(
      cellId: 'home.living.thermostat',
      functionName: 'setTarget',
      description: 'Sets the target temperature in degrees Celsius.',
      target: thermostat.cell,
      nextValue: (int target) => target,
    ));

  // The skin.
  final membrane = await SkinMembrane.open(
    graph: graph,
    bindings: bindings,
    journal: RecordingJournal(),
    send: (_) {},
  );

  // The in-process remote caller.
  final client = SkinClient.open(membrane: membrane);
  client.observe('home.living.thermostat').listen((pulse) {
    final change = pulse.payload as WireStateChange;
    print('egress ${change.cellId} -> ${change.payload}');
  });

  final outcome = await client.invoke(
    'home.living.thermostat',
    'setTarget',
    positional: [23],
  );
  print(outcome); // ApplyAccepted(result: true)

  await membrane.close(); // idempotent; stops egress and fails pendings
}
```

## Common patterns

- **Expose a command, not the graph.** Every remote reachable mutation
  is a `SkinBinding`; the graph's internal cells stay private by simply
  not being registered.
- **One membrane per process.** Open it once, share it between the REST
  adapter, the MCP seam, and the in-process client — they all sit behind
  the same router.
- **Add the ledger when audit matters.** `graph.bindLedger` turns egress
  into receipt-paired entries and enables `strictCursor` bindings
  (see `HowTo-Egress.md` and `HowTo-Cursors.md`).

## Anti-patterns

❌ **Registering bindings after `open()`.** The table seals; late
registrations throw `StateError`.
❌ **Binding a target cell that is not the graph's registered cell.**
`open()` validates identity and throws `StateError`.
❌ **Using `SkinBinding.state` with `update()` inside the function.**
The write is the pulse the binding routes; a manual `update()` writes a
second, synthetic receipt.
❌ **Treating egress as a reply.** `WireStateChange` has no correlation
id and can never complete `membrane.request(...)`.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Procedural specification for AI prompt agents generating `cell_skin`
code. Follow the decision tree first; do not read Part I first. ✅ =
post-condition, ⚠️ = failure mode, ❌ = prohibition, 📋 = canonical
template.

**Live signatures (pinned at `cell_skin: 1.1.0`):**

```dart
SkinBindingTable()..register(SkinBinding.state(
  cellId: ..., functionName: ..., target: ..., nextValue: ...,
  description: ..., argumentSchema: ..., strictCursor: ...,
  compensation: ..., positionalNames: ...));

SkinMembrane.open({
  required CellGraph graph,
  required SkinBindingTable bindings,
  SkinWhitelist? whitelist,
  Ledger? ledger,
  required EffectJournal journal,
  required void Function(Pulse<WireMessage>) send,
  Context inboundContext = /* least privilege */,
  Map<String, String>? descriptions,
  void Function(String)? onPolicyWarning,
  bool strictReceipts = true,
  IdempotencyStore? idempotency,
  SkinAuthorizer? authorizer,
  int? maxQueued,
});

SkinClient.open({required SkinMembrane membrane, ...});
Future<ApplyOutcome<Object?>?> invoke(String cellId, String function,
    {List<Object?>? positional, Map<String, Object?>? named,
     int? lastSeenSeq, PulseContext? context, SkinPrincipal? principal});
Stream<Pulse<WireMessage>> observe(String cellId);
Stream<Pulse<WireMessage>> ledger({int since = -1});
```

## Decision tree

1. **Remote exposure needed?** No → stop; use `package:cell` alone.
   Yes → Step 2.
2. **Commands only (no HTTP)?** → open the membrane, use `SkinClient`
   (§Procedure A).
3. **HTTP surface needed?** → also `RestAdapter.bind` (`HowTo-RestAdapter.md`).
4. **MCP host integration?** → `mcpToolSpecs` + an `McpAdapter`
   (`HowTo-McpSeam.md`).
5. **Audit/retry/concurrency requirements?** → ledger
   (`HowTo-Egress.md`), idempotency store (`HowTo-Idempotency.md`),
   strict cursors (`HowTo-Cursors.md`).

## Procedure A: Wire the minimal skin

### Steps

1. Build the domain graph and register the exposed cells by name.
2. Create the `SkinBindingTable`; register every exposed function with
   the correct binding kind (`state` for value writes, `command` for
   JSON-safe commands, raw `SkinBinding(...)` for pass-throughs).
3. Open the membrane with the table and a transport writer.
4. Open the in-process client and invoke.

📋 Canonical template:

```dart
final bindings = SkinBindingTable()
  ..register(SkinBinding.state(
    cellId: '<cellId>',
    functionName: '<fn>',
    target: <registeredCell>,
    nextValue: (<T> arg) => arg,
  ));

final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  journal: RecordingJournal(),
  send: (pulse) => transport.write(pulse),
);

final client = SkinClient.open(membrane: membrane);
final outcome = await client.invoke('<cellId>', '<fn>', positional: [<arg>]);
```

✅ Post-conditions: the table is registered before `open()`; the target
is the graph's registered cell; `invoke` returns an `ApplyOutcome?`.

⚠️ Failure modes: late registration throws (`sealed`); an unregistered
cell id yields `WireError{code: 'unknown_tool'}`; `nextValue` returning
a raw value on the wrong binding kind breaks strict receipts.

❌ Prohibitions: no binding after open, no `update()` inside
`SkinBinding.state`, no `apply` name on the client (`invoke` only).

## Verification checklist

✅ `SkinBindingTable` fully populated before `SkinMembrane.open`.
✅ Every binding `target` is `identical` to the graph-registered cell.
✅ Writes use `SkinBinding.state`; JSON-safe commands use
`SkinBinding.command`.
✅ The client calls `invoke`, and egress is read from `observe` /
`EgressCell.bindTo`.
✅ `membrane.close()` is called on shutdown (idempotent).
✅ Code compiles under `dart analyze`; any ambiguity resolved with the
user.

## See also

- `HowTo-Bindings.md` — descriptions, schemas, compensation, cursors.
- `HowTo-RestAdapter.md` — the HTTP surface (`cell_skin_rest.dart`).
- `HowTo-Auth.md` — principals and per-request provenance.
- `example/lib/mock/mock_home.dart` — the Echo Home membrane end to end.
- `ARCHITECTURE-Skin.md` — the four-cell pipeline and its invariants.
