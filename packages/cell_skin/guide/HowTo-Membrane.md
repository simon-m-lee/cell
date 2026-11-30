# HowTo-Membrane

**The four-cell pipeline: assemble it, call it, close it.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

`SkinMembrane.open` assembles the four cells — inbound, router, egress,
outbound — over your graph. Every transport shares this one pipeline:
REST, MCP, and Dart clients all sit behind the same membrane.

- **Part I — Human Guide.** Assembly, the correlated `request`, the
  `responses` broadcast, provenance, lifecycle.
- **Part II — AI Coding Agent Decision Tree.** Live signatures,
  procedures, checklist.

---

# Part I — Human Guide

## When to use

- Any transport work: one pipeline for REST, MCP, and Dart clients.
- You want the router's serialised dispatch (`concurrency: 1`), the
  sealed binding table, and ledger-driven egress without assembling
  them by hand.

## When not to use

- Pure in-graph messaging — a membrane adds routing and exposure
  semantics you do not need.

## Basic usage

```dart
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  whitelist: whitelist,        // optional exposure policy
  ledger: ledger,              // optional — enables cursors + receipt pairing
  journal: RecordingJournal(),
  send: (pulse) => transport.write(pulse),
  descriptions: {'home.living.thermostat': 'Living-room thermostat'},
  onPolicyWarning: print,
);
```

What `open` does, in order: validates every binding's target against
the graph, builds the inbound ingress and the router (`Cell.asyncMap`,
`concurrency: 1`), builds egress (ledger-tail driven with a ledger,
target observers without one), **seals the binding table**, fans
everything into the mux, and starts the outbound observer.

## request — the correlated command

```dart
final message = await membrane.request(
  WireRequest(
    cellId: 'home.living.thermostat',
    function: 'setTarget',
    positional: {'0': 21},
    correlationId: 'srv-1',
  ),
  type: SkinPulseTypes.restApplyRequest,
  timeout: const Duration(seconds: 30),
);

switch (message) {
  case WireResponse response:
    print(response.outcome);
  case WireError error:
    print('${error.code}: ${error.message}');
}
```

Matching is on `WireRequest.correlationId` — a server-side id. A
`WireStateChange` can never complete the future (egress is not a
reply), and a `WireNotification` passed to `request` throws
`ArgumentError` immediately.

## A real-life echo round trip

```dart
Future<void> setTarget(SkinMembrane membrane, int target) async {
  final message = await membrane.request(
    WireRequest(
      cellId: 'home.living.thermostat',
      function: 'setTarget',
      positional: {'0': target},
      correlationId: 'srv-${_seq++}',
      clientCorrelationId: 'ui-beat-$_seq',
    ),
    timeout: const Duration(seconds: 5),
  );

  switch (message) {
    case WireResponse(:final outcome):
      print('accepted: $outcome');
    case WireError(:final code, :final message):
      print('rejected before apply: $code ($message)');
    default:
      // Egress and ledger entries never complete request().
  }
}
```

## Provenance

```dart
await membrane.request(
  request,
  type: SkinPulseTypes.restApplyRequest,
  context: PulseContext(actor: 'alice', reason: 'evening setback'),
);
```

The pulse travels through `Pulse.governed`. The router installs a
`SkinCall` zone around the target apply, so the domain's `TestCell`
reads the caller through `SkinCall.current` — the request context is
not visible inside `TestCell.action`. The recorded pulse carries the
actor when the binding returns a stamped pulse (`SkinBinding.state` or
`SkinPulses.payload`). The membrane's default inbound context is
least privilege (`skin:untrusted`) — never `Context.system`.

## responses — the broadcast

```dart
membrane.responses.listen((pulse) {
  // WireResponse (router replies), WireStateChange (egress),
  // WireLedgerEntry (audit), WireError (transport).
});
```

The in-process stream is the full stream (same trust domain); REST
endpoints apply the whitelist on top.

## close — the lifecycle

```dart
await membrane.close();
```

Idempotent and total: stops the outbound cell, every egress handle, the
ledger-tail subscription, and the event stream, and fails every pending
`request()` with `SkinError('closed')`. The graph and ledger remain
yours — the membrane never closes them.

## Common patterns

- **One membrane, many adapters.** Open once; pass the instance to
  `RestAdapter.bind`, the MCP seam, and `SkinClient.open`.
- **Check `membrane.isClosed` in long-lived loops** — a closed membrane
  fails requests fast instead of hanging.
- **Log `onPolicyWarning` at open.** Exposure typos surface exactly
  once, here.

## Anti-patterns

❌ **Matching egress against a pending `request()`.** It can never
complete the future.
❌ **Passing a `WireNotification` to `request()`.** It throws
`ArgumentError` by design.
❌ **Closing the graph or ledger yourself after `membrane.close()`** —
  they are yours to keep; the membrane only stops its own cells.
❌ **Assuming the request `PulseContext` is visible inside
  `TestCell.action`** — read the caller through `SkinCall.current`.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.0`):**

```dart
static Future<SkinMembrane> open({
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
  DateTime Function() clock = DateTime.now,
  Duration maxQueueWait = Duration(seconds: 30),
  SkinAuthorizer? authorizer,
  int? maxQueued,
});

class SkinMembrane {
  Future<WireMessage> request(WireMessage message,
      {required String type, PulseContext? context,
       Duration timeout = Duration(seconds: 30), DateTime? deadline,
       SkinPrincipal? principal});
  Stream<Pulse<WireMessage>> get responses;
  int get routerQueueDepth;
  int get routerInFlight;
  bool get isClosed;
  IdempotencyStore? get idempotency;
  Future<bool> mayRead(SkinPrincipal principal, String cellId);
  Future<void> close();
}
```

## Decision tree

1. **Opening a skin?** → Procedure A (assembly).
2. **Sending a correlated command?** → Procedure B (`request`).
3. **Streaming outbound traffic?** → Procedure C (`responses`).
4. **Shutting down?** → Procedure D (`close`).

## Procedure A: Assemble

1. Build the graph; register exposed cells.
2. Build and fully populate the binding table.
3. Call `SkinMembrane.open` with journal + transport writer, and the
   optional whitelist / ledger / idempotency / authorizer.

📋 Template:

```dart
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  whitelist: whitelist,
  ledger: ledger,
  journal: RecordingJournal(),
  send: (pulse) => transport.write(pulse),
  onPolicyWarning: (w) => logger.warning(w),
);
```

✅ Post-conditions: table sealed; every binding target validated;
egress mode matches `ledger == null`; outbound observer running.

⚠️ Failure modes: a foreign target throws `StateError`; duplicate
bindings throw `StateError`; late registration throws.

## Procedure B: Correlated command

📋 Template:

```dart
final message = await membrane.request(
  WireRequest(
    cellId: '<cellId>',
    function: '<function>',
    positional: {'0': <arg>},
    correlationId: serverId(),
    clientCorrelationId: '<retry-key>',
  ),
  timeout: const Duration(seconds: 30),
);

switch (message) {
  case WireResponse response: /* outcome / outcomeJson */
  case WireError error:        /* pre-apply rejection */
  default:                      /* impossible for request() */
}
```

✅ Post-condition: the future completes with `WireResponse` or
`WireError`, matched by `correlationId`.

⚠️ Failure modes: a timeout surfaces as `SkinError('outcome_unknown')`
(or the adapter's 504); retry with the same retry key
(`HowTo-Idempotency.md`).

❌ Prohibitions: no `WireNotification` to `request`; no matching on
`clientCorrelationId` for delivery.

## Procedure C: Broadcast consumption

📋 Template:

```dart
final sub = membrane.responses.listen((pulse) {
  switch (pulse.payload) {
    case WireStateChange change: /* egress observation */
    case WireLedgerEntry entry:   /* audit row */
    case WireResponse response:   /* router reply */
    case WireError error:         /* transport error */
    default: break;
  }
});
```

⚠️ Failure mode: the in-process stream is unfiltered — REST applies the
whitelist; do not assume the stream is a trust boundary.

## Procedure D: Shutdown

📋 Template:

```dart
await membrane.close(); // idempotent
```

✅ Post-conditions: outbound stopped; egress handles and ledger-tail
subscription stopped; pending requests fail with `SkinError('closed')`;
graph and ledger untouched.

## Verification checklist

✅ The table is complete before `open()`; the membrane is opened once.
✅ `request` callers switch exhaustively on the returned message.
✅ Egress is consumed from `responses`, never awaited as a reply.
✅ Shutdown paths call `close()` and tolerate the idempotent repeat.
✅ `dart analyze` clean; ambiguity resolved with the user.

## See also

- `HowTo-Bindings.md` — what `open` validates and seals.
- `HowTo-Egress.md` — the two egress modes.
- `HowTo-Auth.md` — provenance end to end.
- `ARCHITECTURE-Skin.md` §2 (the pipeline diagram).
