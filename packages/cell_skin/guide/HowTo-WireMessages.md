# HowTo-WireMessages

**The sealed wire vocabulary of the skin.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

`WireMessage` is the whole wire vocabulary — a sealed hierarchy with one
variant per intent. Every transport is a `Pulse<WireMessage>` whose
`type` (see `SkinPulseTypes`) discriminates the variant; the payload
classes are plain JSON-serialisable objects, so no envelope codec exists
on top of the framework's `PulseCodec`.

- **Part I — Human Guide.** The variants, the argument envelope, encode
  and decode, response semantics, and a small real-life Echo Home
  session written in messages.
- **Part II — AI Coding Agent Decision Tree.** Procedures and live
  signatures for AI prompt agents.

---

# Part I — Human Guide

## The variants

| Variant | Intent | Correlation |
| :--- | :--- | :--- |
| `WireRequest` | A command at `(cellId, function)`. | `correlationId` is server-assigned; `clientCorrelationId` is echo-only. |
| `WireResponse` | The target's real `ApplyOutcome` (or a `pendingReceipt` marker). | Echoes the request's ids. |
| `WireStateChange` | A state observation (`cellId`, payload, optional receipt). | **None** — egress is not a reply. |
| `WireError` | A pre-apply rejection: `unknown_tool`, `bad_arguments`, `cursor_required`, `conflict`, `transport_error`. | Echoes the request's ids. |
| `WireNotification` | Fire-and-forget. | None. |
| `WireManifestRequest` / `WireManifestResponse` | Tool catalogue. | Optional; omitted when null. |
| `WireLedgerEntry` | One audit entry (`LedgerEntry.toJson`). | None. |

## The argument envelope

`WireRequest` carries arguments as JSON-decoded maps:

- **positional** — an index-keyed map with contiguous keys `'0'..'n-1'`
  (never JSON insertion order). The REST adapter also accepts a plain
  JSON array.
- **named** — keys must be Dart identifiers
  (`[a-zA-Z_$][a-zA-Z0-9_$]*`).

Malformed envelopes — gaps, duplicates, bad names — are rejected with
`WireError{code: 'bad_arguments'}` **before** `target.apply` runs.

## Building and decoding

```dart
final request = WireRequest(
  cellId: 'home.living.thermostat',
  function: 'setTarget',
  positional: {'0': 21},
  correlationId: 'srv-1',
  clientCorrelationId: 'client-1',
);

final json = request.toJson();
final decoded = WireMessage.fromJson(json) as WireRequest;
print(identical(decoded.cellId, request.cellId)); // true
```

`WireMessage.fromJson` throws `FormatException` on unknown kinds and
malformed fields — never a raw `TypeError`.

## Response semantics

```dart
final response = WireResponse(
  correlationId: 'srv-1',
  outcome: ApplyAccepted<Object?>(true, receipt),
);

final decoded = WireMessage.fromJson(response.toJson()) as WireResponse;
decoded.outcome;     // null — a live ApplyOutcome needs the live cell
decoded.outcomeJson; // WireOutcome(kind: 'accepted', result: true)
```

A decoded response carries the wire form under `outcomeJson`; the
constructor asserts `pendingReceipt || outcome != null ||
outcomeJson != null`. Wire clients that only need the outcome read
`outcomeJson`; live in-process callers get the real `ApplyOutcome`.

## Errors have no receipts

`WireError` exists because an error produced *before* the target's
`apply` has no receipt and must not masquerade as a `WireResponse`.
Domain denials are different: `ApplyRejected` travels inside a
`WireResponse` with the domain's real receipt.

```dart
final preApplyFailure = WireError(
  correlationId: 'srv-1',
  code: 'bad_arguments',
  message: "positional keys must be contiguous '0'..'n-1'",
);
// The recipient switches on this, not on a response's outcome.
```

## Sanitisation

`WireOutcome` / `wireReceiptJson` sanitise everything before encoding:
unencodable results, reasons, and arguments become labelled
placeholders with `resultOmitted` / `reasonOmitted` /
`argumentsOmitted` flags. The wire is always JSON-encodable — a
non-JSON result is reported honestly, never as a post-apply 500.

## A real-life session, written in messages

An Echo Home scripted beat — request, response, egress, audit:

```dart
// 1. The agent commands the thermostat.
final request = WireRequest(
  cellId: 'home.living.thermostat',
  function: 'setTarget',
  positional: {'0': 21},
  correlationId: 'srv-7',
  clientCorrelationId: 'agent-beat-12',
);

// 2. The membrane answers with the real apply outcome.
final response = await membrane.request(request); // WireResponse

// 3. Egress announces the new value — an observation, never a reply.
final change = WireStateChange(
  cellId: 'home.living.thermostat',
  payload: 21,
  receipt: wireReceiptOf(21), // the entry's own receipt (ledgered skin)
);

// 4. The audit lane carries the ledger row itself.
final audit = WireLedgerEntry(entry: ledgerEntry);
```

## Common patterns

- **Discriminate on `pulse.type`.** Transport code switches on
  `SkinPulseTypes` values first, then pattern-matches the payload
  variant — one taxonomy for every transport.
- **Echo `clientCorrelationId` verbatim.** The caller matches its own
  retries on it; the transport matches on the server-assigned
  `correlationId`.
- **Treat every `WireError` as "nothing ran".** No receipt exists for
  any of its codes; safe retry semantics follow (see
  `HowTo-Idempotency.md`).

## Anti-patterns

❌ **Matching a `WireStateChange` against a pending request.** Egress
has no correlation id by design.
❌ **Wrapping domain denials in `WireError`.** `ApplyRejected` belongs
inside `WireResponse` — it has a real receipt.
❌ **Encoding raw exception text on the wire.** Sanitise to labelled
placeholders; the wire must stay JSON-encodable.
❌ **Relying on JSON insertion order for positional arguments.** The
envelope is index-keyed; order is semantic, not incidental.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.0`):**

```dart
const WireRequest({required String cellId, required String function,
  Map<String, Object?>? positional, Map<String, Object?>? named,
  required String correlationId, String? clientCorrelationId,
  int? lastSeenSeq, DateTime? deadline});

const WireResponse({required String correlationId,
  String? clientCorrelationId, ApplyOutcome<Object?>? outcome,
  WireOutcome? outcomeJson, bool pendingReceipt = false,
  Map<String, Object?>? receiptJson, List<int>? ledgerSeqs});

const WireStateChange({required String cellId, Object? payload,
  WireReceipt? receipt, bool pendingReceipt = false});

const WireError({required String correlationId,
  String? clientCorrelationId, required String code,
  required String message});

const WireNotification({required String method,
  Map<String, Object?> params = const {}});

const WireManifestRequest({String? correlationId});
const WireManifestResponse({required SkinManifest manifest,
  String? correlationId});
const WireLedgerEntry({required LedgerEntry entry});

factory WireMessage.fromJson(Map<String, Object?> json);
Map<String, Object?> toJson(); // on every variant
```

## Decision tree

1. **Caller sends a command?** → `WireRequest`; the transport assigns
   `correlationId`, the caller supplies `clientCorrelationId` for retries.
2. **Server answers a command?** → `WireResponse` (domain outcome) or
   `WireError` (pre-apply rejection).
3. **State changed?** → `WireStateChange` on `skin.egress.<cellId>`.
4. **Audit row?** → `WireLedgerEntry` on `skin.ledger.entry`.
5. **Tool catalogue?** → `WireManifestRequest` / `WireManifestResponse`.
6. **One-way signal?** → `WireNotification`.

## Procedure A: Build a request

📋 Template:

```dart
final request = WireRequest(
  cellId: '<cellId>',
  function: '<function>',
  positional: {'0': <arg0>, '1': <arg1>}, // contiguous keys
  correlationId: transportNextId(),        // server-side
  clientCorrelationId: '<retry-key>',      // caller's id
);
```

✅ Post-conditions: positional keys are contiguous strings from `'0'`;
`correlationId` is non-empty; the retry key is stable across retries.

⚠️ Failure modes: gaps or duplicate positional keys are `bad_arguments`;
a reused retry key with a different body is `idempotency_conflict`.

## Procedure B: Decode a message

📋 Template:

```dart
final WireMessage message = WireMessage.fromJson(json);
switch (message) {
  case WireRequest request: /* ... */
  case WireResponse response: /* read response.outcomeJson */
  case WireStateChange change: /* observation */
  case WireError error: /* nothing ran */
  default: /* WireNotification / manifests / ledger entries */
}
```

✅ Post-condition: the switch is exhaustive over the sealed hierarchy;
no `default`-as-catch-all for logic (use it only for the remaining
variants explicitly).

⚠️ Failure modes: `FormatException` on unknown kinds — map it to
`transport_error` at the boundary, never to a 500 with raw text.

## Procedure C: Report a rejection honestly

📋 Template:

```dart
final error = WireError(
  correlationId: request.correlationId,
  clientCorrelationId: request.clientCorrelationId,
  code: 'bad_arguments',          // one of the frozen error codes
  message: 'positional keys must be contiguous',
);
```

❌ Prohibitions: no invented codes (see the frozen table in
`HowTo-WireStability.md`); no receipts on errors; no raw exception text
in `message` (runtime type only).

## Verification checklist

✅ Every constructed message satisfies its constructor's asserts
(`WireResponse` needs outcome / outcomeJson / pendingReceipt).
✅ Positional envelopes use contiguous `'0'..'n-1'` keys.
✅ Correlation ids: server-assigned `correlationId`, echoed
`clientCorrelationId`.
✅ Egress messages carry no correlation ids.
✅ Decoding handles `FormatException` at the boundary.
✅ Unencodable payloads rely on the sanitisation placeholders.

## See also

- `HowTo-Egress.md` — the state-change variant in depth.
- `HowTo-Idempotency.md` — correlation and retries.
- `HowTo-WireStability.md` — the frozen wire contract.
- `FEATURES-Skin.md` §3.
