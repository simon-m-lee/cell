# HowTo-Egress

**How state changes leave the skin — observations with receipts.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

Egress is how state changes leave the skin: `skin.egress.<cellId>`
pulses carrying `WireStateChange`. It is an observation — **not a
reply** — with no correlation id, so it can never complete a pending
`request()`.

- **Part I — Human Guide.** The two egress modes, receipt pairing, the
  separate ledger lane, exposure.
- **Part II — AI Coding Agent Decision Tree.** Live signatures,
  procedures, checklist.

---

# Part I — Human Guide

## When to use

- Streaming target state to observers: SSE
  `/skin/observe/:cellId`, MCP notifications, `SkinClient.observe`.
- Pairing a state change with its own ledger receipt for audit-grade
  clients.

## Ledgered membranes — the entry's own receipt

With a bound ledger, egress is driven by `Ledger.tail` itself:

```dart
final ledger = await graph.bindLedger(
  store: InMemoryLedgerStore(
    genesisHash: Ledger.genesisHashOf(graph.id),
  ),
);
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  ledger: ledger,
  journal: RecordingJournal(),
  send: (_) {},
);

final client = SkinClient.open(membrane: membrane);
await client.invoke('home.living.thermostat', 'setTarget', positional: [21]);

client.observe('home.living.thermostat').listen((pulse) {
  final change = pulse.payload as WireStateChange;
  change.cellId;         // 'home.living.thermostat'
  change.payload;        // 21
  change.pendingReceipt; // false — the entry landed with its receipt
  change.receipt;        // that entry's own receipt, never an earlier one
});
```

`SkinClient.open` + `invoke` is the current spelling of the in-process
client; `observe(cellId)` yields `Pulse<WireMessage>` events whose
payload is the `WireStateChange`. For a reactive handle instead of a
raw stream, `EgressCell.bindTo(client, cellId, effect: ...)` filters
the same lane behind a start/stop handle.

Each `WireStateChange` is built from one ledger entry: the entry's own
receipt pairs with the entry's own pulse payload (from its canonical
stored JSON). Two sequential changes carry **different** receipt ids.

## A real-life audit-grade listener

```dart
Future<void> watchThermostat(SkinClient client) async {
  final handle = EgressCell.bindTo(
    client,
    'home.living.thermostat',
    effect: (change) {
      final state = change.payload as WireStateChange;
      if (state.pendingReceipt) {
        ui.show('change observed (no receipt yet)');
      } else {
        ui.show(
            '${state.cellId} -> ${state.payload} '
            '[receipt ${state.receipt!.id}, seq ${state.receipt!.ledgerSeq}]');
      }
    },
  );
  // ... later:
  handle.stop();
}
```

## Unledgered membranes — honest pending

Without a ledger, targets are observed directly and every change is
`pendingReceipt: true` — there is no receipt to attach, so none is
fabricated:

```dart
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,   // no ledger
  journal: RecordingJournal(),
  send: (_) {},
);
```

## Exposure

Egress is only emitted for exposed cells — binding table plus
whitelist. A bound-but-not-whitelisted cell changes state silently on
the wire (and `/skin/observe/:cellId` answers 404).

## Ledger entries are a separate stream

`skin.ledger.entry` (`WireLedgerEntry`) carries the audit rows
themselves — every mutation, in order, with the framework's own
`LedgerEntry.toJson` encoding. Denials write no entry; the rejection
travels as the apply outcome instead.

```dart
client.ledger().listen((pulse) {
  final entry = (pulse.payload as WireLedgerEntry).entry;
  print('ledger ${entry.seq}: ${entry.pulseJson?['payload']}');
});
```

## Common patterns

- **Ledger + observe = audit-grade UI.** The state lane shows values;
  the ledger lane shows every row in order.
- **Treat `pendingReceipt` as a first-class state.** Unledgered skins
  say "observed, receipt pending" — never fabricate a receipt.
- **Use `EgressCell.bindTo` for widget subscriptions.** The handle's
  `stop()` is the deterministic unsubscribe.

## Anti-patterns

❌ **Awaiting egress as a reply.** It cannot complete `request()`.
❌ **Assuming two changes share a receipt.** Each change pairs with its
own entry.
❌ **Reading egress for a whitelisted-off cell.** It never emits.
❌ **Expecting ledger entries on the observe lane.** They are separate
streams.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.1`):**

```dart
const WireStateChange({required String cellId, Object? payload,
    WireReceipt? receipt, bool pendingReceipt = false});

const WireLedgerEntry({required LedgerEntry entry});

SkinClient.observe(String cellId) → Stream<Pulse<WireMessage>>;
SkinClient.ledger({int since = -1}) → Stream<Pulse<WireMessage>>;

abstract final class EgressCell {
  static EgressHandle<Pulse<WireMessage>> bindTo(SkinClient client,
      String cellId, {required void Function(Pulse<WireMessage>) effect});
}
```

## Decision tree

1. **State stream needed?** → `SkinClient.observe(cellId)` /
   `EgressCell.bindTo`; every event is a `WireStateChange`.
2. **Receipt pairing required?** → bind a ledger at
   `SkinMembrane.open`; then `pendingReceipt` is `false` and
   `receipt` is the entry's own.
3. **Audit rows needed?** → `SkinClient.ledger()` — the separate
   `WireLedgerEntry` lane.
4. **No ledger?** → honest `pendingReceipt: true` on every change.

## Procedure A: Stream state with receipts

📋 Template:

```dart
final ledger = await graph.bindLedger(
  store: InMemoryLedgerStore(
    genesisHash: Ledger.genesisHashOf(graph.id),
  ),
);
final membrane = await SkinMembrane.open(
  graph: graph, bindings: bindings, ledger: ledger,
  journal: RecordingJournal(), send: (_) {},
);

final client = SkinClient.open(membrane: membrane);
client.observe('<cellId>').listen((pulse) {
  final change = pulse.payload as WireStateChange;
  assert(!change.pendingReceipt);      // ledgered
  assert(change.receipt != null);      // the entry's own receipt
});
```

✅ Post-conditions: changes pair with their own entry receipts;
sequential changes have different receipt ids.

⚠️ Failure modes: unledgered membranes report `pendingReceipt: true`;
whitelisted-off cells emit nothing.

❌ Prohibitions: no fabricating receipts; no correlating egress with
requests.

## Procedure B: Consume the audit lane

📋 Template:

```dart
client.ledger().listen((pulse) {
  final entry = (pulse.payload as WireLedgerEntry).entry;
  // entry.seq, entry.pulseJson — the framework's own encoding.
});
```

✅ Post-condition: every mutation appears in order; denials write no
entry.

## Verification checklist

✅ The ledger is bound when receipt pairing is asserted.
✅ Observers pattern-match `WireStateChange` (and tolerate
`pendingReceipt`).
✅ `EgressCell.bindTo` handles are stopped on teardown.
✅ Ledger consumption uses the `WireLedgerEntry` lane, not observe.
✅ Code compiles under `dart analyze`.

## See also

- `HowTo-RestAdapter.md` — SSE observe/ledger endpoints.
- `HowTo-Whitelist.md` — which cells emit egress.
- `ARCHITECTURE-Skin.md` §4 (receipt provenance).
