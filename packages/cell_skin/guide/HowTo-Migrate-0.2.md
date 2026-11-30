# HowTo-Migrate-0.2

**The historical break list — what changed since 0.2, and how to move.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

This guide is the migration ledger: every deliberate break since 0.2,
with the mechanical fix for each. It exists so both humans upgrading an
application and AI agents rewriting call sites can find the exact
before/after pair.

- **Part I — Human Guide.** The break list, ordered chronologically,
  with migration snippets.
- **Part II — AI Coding Agent Decision Tree.** Detection rules and
  rewrite procedures for AI agents.

---

# Part I — Human Guide

## Breaks v0.2 already shipped from 0.1

The breaks v0.2 already shipped from 0.1, so they are not rediscovered
at 1.0:

- `McpToolSpec.name` is the escaped form — unsafe characters become
  `_`, at most 64 characters. `dottedName` is the raw
  `<cellId>.<functionName>`.
- `POST /skin/verify` failure returns `{"ok": false, "code":
  "verify_failed"}` — it no longer returns `message`.
- The 504 is split: `queue_timeout` means the request was still queued
  when its deadline passed and did not run; `outcome_unknown` means the
  handler gave up while `apply` may already be running.
- A different body with the same client id is `idempotency_conflict`
  (409), not a replay.

## 0.3 adds one break

- Encoded `WireMessage` bodies and SSE `data` lines gain `wire: "1"`.
  A 0.2 decoder already ignores unknown keys, so it still parses. A
  missing `wire` is version 1; any other value is `bad_json`.

## Migration to 0.5 and later

- Open a `FileIdempotencyStore` when a retry must survive a restart.
- Point readiness probes at `GET /ready`. `/health` stays liveness.
- Set `maxQueued` when a client can flood the process.

## The rc rule

A commit that changes `test/goldens/wire/` also changes this guide.
After the rc tag, such a commit means the release is not 1.0.

## Migration to 1.1

- The former facade classes are **removed** under their own names:
  `SkinClient` is now the cell-shaped client (construct with
  `SkinClient.open(membrane: m)`), and `RemoteClient` is the cell-shaped
  remote handle (`RemoteClient.inProcess(client, cellId)` or
  `RemoteClient.remote(...)`); the former `RemoteCellClient` is gone.
- Rename membrane calls: `client.apply(cellId, fn, ...)` becomes
  `client.invoke(cellId, fn, ...)` — `Cell` already owns `apply` (the
  framework command gateway), so the old signature cannot live on a
  `CellBase` subclass.
- `client.observe()` / `client.ledger()` keep their stream semantics on
  `SkinClient` (`observe` takes the `cellId`); for reactive handles
  use `EgressCell.bindTo` / `LedgerCell.bindTo`, and for the latest
  manifest use `ManifestCell.bindTo(client).cell.value`.
- `SkinClient` and `SkinMembrane` are no longer `final` (the remote
  subclass and the synthetic transport adapter need them); behavior is
  unchanged.

```dart
// before (0.x):
final client = SkinClient(membrane);
final outcome = await client.apply('home.living.thermostat', 'setTarget',
    positional: [21]);

// after (1.1):
final client = SkinClient.open(membrane: membrane);
final outcome = await client.invoke('home.living.thermostat', 'setTarget',
    positional: [21]);
```

```dart
// before: client.observe() stream of everything
// after:
final thermostat = client.observe('home.living.thermostat');
final manifestCell = ManifestCell.bindTo(client);
print(manifestCell.cell.value?.cells.length);
```

## Migration to the PulseObservation generation (`cell 3.0.0`)

`cell_skin`'s own surface does not expose the removed pulse callbacks —
but code that **governs pulses around the skin** must migrate:

```dart
// before (cell 2.x — no longer compiles):
Pulse.governed(
  payload: request,
  onComplete: (p) => print('done'),
  onError: (p, e, {stackTrace}) => log(e),
);

// after (cell 3.0.0):
Pulse.governed(
  payload: request,
  onObservation: (pulse, observation) => switch (observation) {
    PulseComplete() => print('done'),
    PulseError(:final error, :final stackTrace) => log(error),
    PulseProgress() => null,
  },
);
```

See the `cell` package's `doc/migration/pulse-observation.md` for the
full removal migration.

## Common patterns

- **Read this guide top-down when upgrading by more than one
  version.** Each section is additive; apply them in order.
- **Keep the old facade name in code search.** `client.apply(` is the
  quickest detector of pre-1.1 call sites.
- **Re-run the goldens after any wire edit.** The rc rule is a release
  gate, not advice.

## Anti-patterns

❌ **Porting 0.2 error handling to 1.x verbatim** — the 504 split
changed the retry contract.
❌ **Hiding a wire change from the goldens.** The guide and the
goldens move together.
❌ **Leaving `onComplete` / `onError` call sites after the cell 3.0.0
bump.** They no longer compile.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Detection and rewrite rules for AI agents migrating `cell_skin` code.
✅ = post-condition, ⚠️ = failure mode, ❌ = prohibition.

## Decision tree

1. **See `client.apply(`?** → rewrite to `SkinClient.open(...).invoke`
   (1.1 migration).
2. **See `SkinClient(membrane)`?** → rewrite to
   `SkinClient.open(membrane: ...)`.
3. **See `client.observe()` with no cellId?** → rewrite to
   `client.observe(cellId)` / `EgressCell.bindTo`.
4. **See `onComplete:` / `onError:` / `onProgress:`?** → rewrite to
   `onObservation:` with an exhaustive `PulseObservation` switch.
5. **See a 0.2-style `verify` body read?** → read `code`, not
   `message`.
6. **Retry logic treats all 504s alike?** → split `queue_timeout` (did
   not run) from `outcome_unknown` (may have run).

## Procedure A: 1.1 client rewrite

📋 Template:

```dart
// before → after
SkinClient(membrane)        → SkinClient.open(membrane: membrane)
client.apply(c, f, args)    → client.invoke(c, f, args)
client.observe()            → client.observe(cellId)
RemoteCellClient(...)       → RemoteClient.inProcess / RemoteClient.remote
```

✅ Post-condition: no facade names remain; the analyzer finds zero
references.

## Procedure B: PulseObservation rewrite

📋 Template:

```dart
onObservation: (pulse, observation) => switch (observation) {
  PulseProgress(:final cell, :final message) => /* progress */,
  PulseComplete() => /* success */,
  PulseError(:final error, :final stackTrace) => /* failure */,
},
```

✅ Post-condition: exhaustive switch, no `default:` arm, one terminal
event per execution assumed.

❌ Prohibitions: no legacy callback parameters; no
`onError`-then-`onComplete` chains.

## Verification checklist

✅ `dart analyze` reports zero references to removed facades and
callbacks.
✅ Goldens and this guide changed in the same commit as any wire edit.
✅ 504 handling distinguishes `queue_timeout` from `outcome_unknown`.
✅ Verify failure bodies read `code`, not `message`.
✅ The migration order was chronological (0.2 → 0.3 → 0.5 → 1.1 →
  cell 3.0.0).
