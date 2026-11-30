# HowTo-Cursors

**Optimistic concurrency — prove you saw the current state first.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

Opt-in `strictCursor` bindings turn the skin into an optimistic
concurrency surface: a caller must prove it has seen the current state
before its command runs. Cursors are **off** by default — ordinary
tools keep their simple signature.

- **Part I — Human Guide.** Opt-in, exact-equality semantics, the
  client refresh loop, requirements.
- **Part II — AI Coding Agent Decision Tree.** Live signatures,
  procedures, checklist.

---

# Part I — Human Guide

## When to use

- Commands that must not run against stale state: configuration
  changes, approvals, anything where "read, then write" needs a
  guarantee.
- Per-binding opt-in — cursors are **off** by default.

## When not to use

- Fire-and-forget commands (no `lastSeenSeq` is fine on non-strict
  bindings).
- Read-heavy tools where a conflict is more harmful than a stale
  write.

## Opt in

```dart
SkinBinding.state(
  cellId: 'home.living.thermostat',
  functionName: 'setTargetStrict',
  target: thermostat.cell,
  nextValue: (int target) => target,
  strictCursor: true,
)
```

## Semantics — exact equality

A strict binding requires `lastSeenSeq == ledger.head` **exactly**:

| Condition | Result |
| :--- | :--- |
| cursor missing | `WireError{code: 'cursor_required'}` (428 on REST) |
| cursor behind head | `WireError{code: 'conflict'}` (409) — stale caller state |
| cursor ahead of head | `WireError{code: 'conflict'}` (409) — cannot have seen current state |
| cursor == head | proceeds |

The cursor is the **global** ledger head — a deliberate, stateless
design. The router's `concurrency: 1` removes intra-skin races; the
check-then-apply window against *external* writers is documented and
narrow.

## Client side

```dart
final client = SkinClient.open(membrane: membrane);

final outcome = await client.invoke(
  'home.living.thermostat',
  'setTargetStrict',
  positional: [21],
  lastSeenSeq: 4, // the head the caller last observed
);
```

`SkinClient.open` + `invoke` is the current spelling of the in-process
client — `invoke` is the former facade's `apply`, renamed because `Cell`
already owns `apply`.

## A real-life refresh-and-retry loop

```dart
Future<bool> setTargetOrRefresh(
  SkinClient client, {
  required int target,
}) async {
  // Track the head from the ledger stream.
  var lastSeen = -1;
  final sub = client.ledger().listen((pulse) {
    final entry = (pulse.payload as WireLedgerEntry).entry;
    lastSeen = entry.seq;
  });

  final outcome = await client.invoke(
    'home.living.thermostat',
    'setTargetStrict',
    positional: [target],
    lastSeenSeq: lastSeen,
  );

  await sub.cancel();

  if (outcome is ApplyRejected) {
    final reason = (outcome.reason as Map<String, Object?>?)?['code'];
    if (reason == 'conflict') {
      // Refresh the view and retry with the new head.
      return false; // caller decides: re-read, then retry
    }
  }
  return outcome is ApplyAccepted;
}
```

On `conflict`, the caller refreshes its view (the ledger SSE stream is
the natural source) and retries.

## Requirements

- A strict binding needs a **bound ledger** — without one every
  request conflicts.
- Rejections happen before `target.apply`: no receipt, no ledger
  entry.

## Common patterns

- **Strict only where stale writes are dangerous.** One strict binding
  for the approval; everything else stays simple.
- **Subscribe to `client.ledger()` as the cursor source.** The stream
  carries `WireLedgerEntry` with the monotonically increasing seq.
- **Map conflicts to a user action.** "Someone else changed this —
  review and retry" is the product behaviour, not an exception log.

## Anti-patterns

❌ **Strict bindings without a bound ledger** — every call is a 409.
❌ **Caching `lastSeenSeq` forever.** Refresh from the ledger stream.
❌ **Treating `conflict` as a server bug.** It is the contract working.
❌ **Using per-cell cursors.** The cursor is the global head by design.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.0`):**

```dart
// SkinBinding.state / SkinBinding.command / SkinBinding(...)
//   all accept: bool strictCursor = false;

SkinClient.invoke(String cellId, String function,
    {List<Object?>? positional, Map<String, Object?>? named,
     int? lastSeenSeq, String type = SkinPulseTypes.restApplyRequest,
     PulseContext? context, SkinPrincipal? principal});
```

## Decision tree

1. **Command must refuse stale state?** → `strictCursor: true` on the
   binding; require the caller's `lastSeenSeq`.
2. **Ordinary command?** → leave `strictCursor` at its `false`
   default; a missing cursor is fine.

## Procedure A: Add a strict binding

1. Bind a ledger to the graph.
2. Register the binding with `strictCursor: true`.
3. Callers pass `lastSeenSeq` (the head they observed).
4. On `conflict`, refresh from `client.ledger()` and retry.

📋 Template:

```dart
bindings.register(SkinBinding.state(
  cellId: '<cellId>',
  functionName: '<function>',
  target: graph['<cellId>']!,
  nextValue: (<T> arg) => arg,
  strictCursor: true,
));

final outcome = await client.invoke(
  '<cellId>', '<function>',
  positional: [<arg>],
  lastSeenSeq: <observedHead>,
);
```

✅ Post-conditions: the ledger is bound; missing cursor →
`cursor_required` (428); mismatched cursor → `conflict` (409); no
receipt and no row on rejection.

⚠️ Failure modes: without a ledger, every request conflicts; reusing a
stale head after another caller's commit is the expected conflict.

❌ Prohibitions: no cursor checks outside the strict-binding path; no
inventing per-cell cursor semantics.

## Verification checklist

✅ Strict binding registered with a bound ledger.
✅ Callers pass the observed global head as `lastSeenSeq`.
✅ Conflict handling re-reads the ledger stream before retrying.
✅ Rejection happens before `target.apply` (no ledger row).
✅ Code compiles under `dart analyze`.

## See also

- `HowTo-Bindings.md` — where the flag lives.
- `HowTo-Idempotency.md` — the retry story.
- `ARCHITECTURE-Skin.md` §8.
