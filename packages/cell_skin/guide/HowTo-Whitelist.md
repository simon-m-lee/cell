# HowTo-Whitelist

**The declarative exposure policy over the binding table.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

A `SkinWhitelist` shrinks the wire surface below "every registered
binding". It is one policy object read by the membrane and both
adapters — applies, egress, `/skin/observe/:cellId`, and `/skin/ledger`
all respect it.

- **Part I — Human Guide.** Basic usage, coverage, inverted policy,
  warnings, trust-domain split.
- **Part II — AI Coding Agent Decision Tree.** Live signatures,
  procedures, checklist.

---

# Part I — Human Guide

## When to use

- The graph has more bindings than the wire may show.
- You want one policy object instead of scattered checks.

## When not to use

- Creating exposure by listing names. The whitelist never creates
  exposure by itself; a function that is not bound does not exist on
  the wire no matter what the whitelist says. (The one exception is
  `SkinUnlisted.expose`, and it exposes only *bound* bindings.)

## Basic usage

```dart
final whitelist = SkinWhitelist({
  'home.living.thermostat': {'setTarget'},
  'home.living.light': {'optimize'},
});

final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  whitelist: whitelist,
  journal: RecordingJournal(),
  send: (_) {},
);

membrane.isExposed('home.living.thermostat'); // true
membrane.isExposed('home.front.door');       // false — bound but not whitelisted
```

## What the whitelist covers

| Surface | Behaviour without whitelist entry |
| :--- | :--- |
| `POST /skin/apply` | `WireError{code: 'unknown_tool'}` — the tool does not exist. |
| `skin.egress.<cellId>` | Not emitted for the cell. |
| `GET /skin/observe/:cellId` | 404 `unknown_tool`. |
| `GET /skin/ledger` | Entries for the cell are omitted. |

## A real-life split: the service tool stays internal

The Echo Home graph has three bound cells — thermostat, light, door —
but the door's maintenance command must stay off the wire:

```dart
final bindings = SkinBindingTable()
  ..register(thermostatBinding)
  ..register(lightBinding)
  ..register(SkinBinding(
    cellId: 'home.front.door',
    functionName: 'calibrate',
    target: door.cell,
    function: () => true,
  ));

final whitelist = SkinWhitelist({
  'home.living.thermostat': {'setTarget'},
  'home.living.light': {'optimize'},
  // home.front.door deliberately absent: bound, but not exposed.
});
```

Remote callers can command the thermostat and the light; the door's
calibration is reachable only in-process (`membrane.request`) — and it
is listed nowhere on `/skin/manifest`.

## Inverting the policy

`SkinUnlisted.hide` (the default) exposes only listed functions. For a
"deny the cells I name, allow the rest" policy, opt in:

```dart
final whitelist = SkinWhitelist(
  {
    'home.living.thermostat': {'setTarget'},
    'home.living.light': {}, // mentioned: its other functions stay hidden
  },
  unlisted: SkinUnlisted.expose,
);
```

In `expose` mode a bound binding whose cell the map does not mention is
reachable — applies, egress, observe, and ledger — and the membrane
warns about each one at open time so the widening is visible:

```dart
// binding "home.front.door.lock" is not listed and will be exposed
```

A function omitted from a cell the map *does* mention stays hidden in
both modes — and, in `hide` mode, silently so: the binding is not
reachable, so there is nothing to warn about.

## Policy warnings

Entries with no matching binding are likely typos. The membrane reports
them at open time, identically in both modes:

```dart
final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  whitelist: whitelist,
  journal: RecordingJournal(),
  send: (_) {},
  onPolicyWarning: print,
);
// whitelist entry "home.front.door.explodeTypo" has no registered binding
```

Without `onPolicyWarning`, nothing is printed — warnings are opt-in.
Wire the callback into your logger: a typo silently shrinks the surface
in `hide` mode.

## In-process vs transport

The in-process `membrane.responses` stream keeps the **full** stream —
callers in the same process are in the same trust domain. The REST
endpoints are the hostile boundary and enforce the whitelist there.
Keep anything unexposed out of the whitelist, and it never reaches a
remote caller.

## Common patterns

- **Whitelist exactly the consumer contract.** One entry per remote
  feature; the manifest, SSE, and ledger follow automatically.
- **Use `SkinWhitelist.empty` for a fully internal membrane.** No cell
  is exposed; in-process callers still work.
- **Log `onPolicyWarning` in production.** Silent typos are the most
  common exposure bug.

## Anti-patterns

❌ **Expecting the whitelist to create exposure.** Bind first; the
whitelist can only narrow.
❌ **Using `SkinUnlisted.expose` casually.** The warnings exist because
  the widening is easy to miss.
❌ **Skipping `onPolicyWarning` in CI.** A typo then ships silently.
❌ **Forgetting the in-process stream is unfiltered.** Trust-domain
  boundaries belong on the REST/SSE layer.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.1`):**

```dart
SkinWhitelist(Map<String, Iterable<String>> byCell,
    {SkinUnlisted unlisted = SkinUnlisted.hide});
static final SkinWhitelist empty;
enum SkinUnlisted { hide, expose }

// SkinMembrane:
bool isExposed(String cellId);
```

## Decision tree

1. **Default-deny surface?** → `SkinWhitelist(map)` with the default
   `SkinUnlisted.hide`.
2. **Deny-list style?** → same map plus `unlisted: SkinUnlisted.expose`,
   and read the open-time warnings.
3. **Nothing exposed?** → `SkinWhitelist.empty`.
4. **Every registered binding already final?** → omit the whitelist
   (null = everything bound is exposed).

## Procedure A: Apply a default-deny policy

1. Enumerate the remote consumer contract.
2. Build the map `cellId → {functions}` for exactly that contract.
3. Pass it to `SkinMembrane.open(whitelist: ...)` with an
   `onPolicyWarning` logger.

📋 Template:

```dart
final whitelist = SkinWhitelist({
  '<cellId>': {'<function>'},
});

final membrane = await SkinMembrane.open(
  graph: graph,
  bindings: bindings,
  whitelist: whitelist,
  journal: RecordingJournal(),
  send: (_) {},
  onPolicyWarning: (warning) => log.warning(warning),
);
```

✅ Post-conditions: `membrane.isExposed` reflects the map; unlisted
bound cells are `unknown_tool` on REST and silent in egress.

⚠️ Failure modes: a typo entry produces a warning but no exposure —
always log it; an unlisted-but-bound cell is still reachable
in-process.

❌ Prohibitions: no whitelist-only exposure; no divergent checks in
adapters — the membrane policy is the single source of truth.

## Verification checklist

✅ Every map key names a registered cell; every function is bound.
✅ `onPolicyWarning` is wired and warnings are acted on.
✅ The desired mode (`hide`/`expose`) is explicit in code.
✅ REST and SSE behaviour matches `membrane.isExposed`.
✅ In-process trust-domain expectations are documented.

## See also

- `HowTo-Bindings.md` — the registry the policy narrows.
- `HowTo-Egress.md` — what whitelisted-off cells do (and don't) emit.
- `ARCHITECTURE-Skin.md` §5 (the two gates).
