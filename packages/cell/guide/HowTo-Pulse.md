# HowTo-Pulse.md

**Working with Signals in the Cell Framework**
*A guide for human developers and AI prompt agents*

> Verified against `cell 3.0.0` (the PulseObservation release). The legacy
> `onComplete` / `onError` / `onProgress` callbacks no longer exist.

---

## Abstract

A `Pulse` is the fundamental unit of communication in the Cell Framework. It is
not an inert value passed to an API — it is a **participant** with identity,
provenance, lifecycle, authority, and now a first-class **execution report**.
Every signal that moves through the framework is a `Pulse` (or a subclass:
`EvolvedPulse`, `CollectivePulse`, `TissuePulse`, `RelatablePulse`). Every
mutation, every observation, every handshake is carried by a Pulse.

`cell 3.0.0` introduced **`PulseObservation`** — a sealed hierarchy
(`PulseProgress | PulseComplete | PulseError`) delivered through the canonical
`onObservation` channel of `Pulse.governed` / `Pulse.batch`. An observation is a
passive, one-way report about how a pulse's execution ended. It is the
modern replacement for the three removed legacy callbacks.

This guide is written in two parts:

- **Part I — Human Guide.** Prose sections with runnable snippets. Read
  sequentially.
- **Part II — AI Coding Agent Decision Tree.** A procedural specification for
  AI prompt agents generating pulse-related code. AI agents should jump
  directly to Part II.

Both parts cover the same material.

---

## Table of Contents

**Part I — Human Guide**

1. [What a Pulse Is](#1-what-a-pulse-is)
2. [Constructing a Pulse](#2-constructing-a-pulse)
3. [Observing a Pulse's Execution — `PulseObservation`](#3-observing-a-pulses-execution--pulseobservation)
4. [Governed Pulses and `PulseContext`](#4-governed-pulses-and-pulsecontext)
5. [Lifecycle: `PulseEphemeralPolicy`](#5-lifecycle-pulseephemeralpolicy)
6. [Evolving a Pulse](#6-evolving-a-pulse)
7. [Tracing a Pulse](#7-tracing-a-pulse)
8. [Collective Pulses](#8-collective-pulses)
9. [The Pulse Shell and the Reciprocal Handshake](#9-the-pulse-shell-and-the-reciprocal-handshake)
10. [Comparing Pulses and Equality](#10-comparing-pulses-and-equality)
11. [Serialising a Pulse](#11-serialising-a-pulse)
12. [Common Patterns](#12-common-patterns)
13. [Anti-Patterns](#13-anti-patterns)

**Part II — AI Coding Agent Decision Tree**

14. [How to Use This Section](#14-how-to-use-this-section)
15. [Decision Tree](#15-decision-tree)
16. [Procedure A: Construct an Ungoverned Pulse](#16-procedure-a-construct-an-ungoverned-pulse)
17. [Procedure B: Construct a Governed Pulse](#17-procedure-b-construct-a-governed-pulse)
18. [Procedure C: Observe a Pulse's Execution](#18-procedure-c-observe-a-pulses-execution)
19. [Procedure D: Attach a `PulseEphemeralPolicy`](#19-procedure-d-attach-a-pulseephemeralpolicy)
20. [Procedure E: Evolve a Pulse](#20-procedure-e-evolve-a-pulse)
21. [Procedure F: Add a Trace Step](#21-procedure-f-add-a-trace-step)
22. [Procedure G: Build a Collective Pulse](#22-procedure-g-build-a-collective-pulse)
23. [Procedure H: Defensively Shell a Pulse](#23-procedure-h-defensively-shell-a-pulse)
24. [Procedure I: Process a Pulse in a Receptor](#24-procedure-i-process-a-pulse-in-a-receptor)
25. [Procedure J: Serialise and Deserialise a Pulse](#25-procedure-j-serialise-and-deserialise-a-pulse)
26. [Verification Checklist for AI Agents](#26-verification-checklist-for-ai-agents)
27. [References](#27-references)

---

# Part I — Human Guide

## 1. What a Pulse Is

A `Pulse` is an immutable message that carries:

| Field | Type | Meaning |
|---|---|---|
| `payload` | `P?` | The actual data carried by the signal. |
| `type` | `dynamic` | A semantic classifier — usually a `String` tag, but any object (for example an `enum`) works. |
| `priority` | `int` | Urgency, `0–100`, higher = more urgent. Default `20` (`Pulse.defaultPriority`). |
| `context` | `PulseContext` | Provenance: who, why, with what sensitivity. Default `PulseContext.system`. |
| `policy` | `PulseEphemeralPolicy?` | Lifecycle governance: TTL / hop limit / invalidation hook. |
| `source` | `Cell?` | The cell that originally emitted the lineage. |
| `timestamp` | `DateTime` | When the root pulse was created. Inherited by descendants. |
| `trace` | `List<String>` | Breadcrumb trail of transformation steps. |
| `root` | `Pulse<P>` | The primordial ancestor of the lineage. |
| `parent` | `Pulse?` | The immediate ancestor (evolved pulses only). |
| `isComposite` | `bool` | `true` for collectives and evolved chains. |
| `isGoverned` | `bool` | `true` when the pulse carries a non-system `PulseContext` and/or a `PulseEphemeralPolicy`. |
| `isInvalidated` | `bool` | `true` after the lifecycle policy retired the pulse. |

A pulse is **immutable**. To "update" one, derive a new pulse with `evolve` or
`withStep` — the original never changes and the new pulse links back to it.

### A pulse vs. a cell observation

Two different "observation" words exist in this framework. Do not conflate
them:

| | `PulseObservation` (this guide) | `Cell.observe` |
|---|---|---|
| What it reports | **This one pulse's** execution: progress, completion, failure. | Every pulse a **cell** emits, forever. |
| Attached to | The pulse (`Pulse.governed(onObservation: …)`). | The cell (`Cell.observe(source: …, effect: …)`). |
| Lifetime | One execution of one pulse. | Until the returned handle is stopped. |
| Payload | A sealed `PulseObservation`. | The emitted `Pulse` itself. |

Use `onObservation` to know how *this signal's journey* ended. Use
`Cell.observe` to react to *everything a cell produces*.

---

## 2. Constructing a Pulse

### 2.1 The simple form

```dart
final pulse = Pulse('Hello, World!');
```

This creates an ungoverned pulse with `type: null`, `priority: 20`,
`context: PulseContext.system`, and `policy: null`.

### 2.2 The typed form

```dart
final pulse = Pulse<int>(42, type: 'counter', priority: 60);
print(pulse.payload);  // 42
print(pulse.type);     // 'counter'
print(pulse.priority); // 60
```

### 2.3 Semantic classifiers

The `type` slot accepts any classifier, not just `String`:

```dart
enum MailAction { update, archive }

final pulse = Pulse<String>('New Email', type: MailAction.update);

switch (pulse.type) {
  case MailAction.update:
    handleUpdate(pulse);
  case MailAction.archive:
    handleArchive(pulse);
}
```

### 2.4 Source and initial trace step

```dart
final ingress = Cell.ingress<int>();

final pulse = Pulse<int>(
  42,
  source: ingress.cell,
  step: 'origin',
);

print(pulse.source);   // the ingress cell
print(pulse.trace);    // ['origin']
```

The public factory is exactly:

```dart
Pulse<P>(P? payload, {dynamic type, Cell? source, int? priority, String? step})
```

There is no public `timestamp:` parameter — the timestamp is stamped at
construction. (For deterministic ordering in tests, compare pulses that were
created in a controlled order, or use `priority`.)

### 2.5 Fast pulses

Pulses produced by hot paths such as `Cell.ingress` may be internally
optimised flyweights. They expose the same `Pulse` interface, so application
code never branches on the internal representation.

---

## 3. Observing a Pulse's Execution — `PulseObservation`

This is the centrepiece of `cell 3.0.0`.

### 3.1 The sealed hierarchy

```dart
sealed class PulseObservation {}
final class PulseProgress extends PulseObservation {
  final Cell cell;       // where the milestone happened
  final String? message; // optional status description
}
final class PulseComplete extends PulseObservation {} // terminal: success
final class PulseError extends PulseObservation {
  final Object error;        // the failure
  final StackTrace stackTrace; // never null
}
```

A governed pulse emits **zero-or-more `PulseProgress`** events, then
**exactly one terminal event** — `PulseComplete` **or** `PulseError` — per
execution. The hierarchy is `sealed`, so the compiler forces every switch
over it to be exhaustive; a phase added in a future release becomes a
compile error in your code until you handle it.

### 3.2 Attaching an observer

```dart
final pulse = Pulse<int>.governed(
  payload: 42,
  onObservation: (pulse, observation) {
    switch (observation) {
      case PulseProgress(:final cell, :final message):
        print('processing at ${cell.runtimeType}'
            '${message == null ? '' : ': $message'}');
      case PulseComplete():
        print('done: ${pulse.payload}');
      case PulseError(:final error, :final stackTrace):
        print('failed: $error\n$stackTrace');
    }
  },
);
```

`onObservation` exists on every pulse factory:

```dart
Pulse.governed(payload: 1, onObservation: …);
Pulse.batch([a, b], onObservation: …);
CollectivePulse.governed([a, b], onObservation: …);
Pulse.fromJson(json, onObservation: …);
```

### 3.3 Driving a pulse to its terminal event

```dart
final observations = <PulseObservation>[];
final pulse = Pulse<int>.governed(
  payload: 7,
  onObservation: (p, o) => observations.add(o),
);

// An empty synapse board is a dead-end terminal: the pulse completes.
Synapses().call(pulse);

print(observations.single is PulseComplete); // true
```

### 3.4 Progress — when it fires

The framework reports `PulseProgress` each time the pulse is picked up by a
**cell's receptor** during its journey. A pulse that settles straight into an
empty terminal (the example above) therefore reports **no** progress at all:

```dart
final host = Cell(receptor: Receptor((cell, pulse, {user}) => pulse));
final observations = <PulseObservation>[];

Synapses(downstreams: [host]).call(Pulse.governed(
  payload: 1,
  onObservation: (p, o) => observations.add(o),
));

// One progress milestone (the host cell picked the pulse up),
// then exactly one PulseComplete at the terminal.
for (final o in observations) {
  print(o.runtimeType); // PulseProgress, PulseComplete
}
```

### 3.5 Failure is terminal — exactly one error

When a receptor or instruction stage throws, the framework catches the
failure, drops the pulse, and reports **one** `PulseError`. No `PulseComplete`
follows — the terminal latch guarantees it:

```dart
final receptor = Receptor((cell, pulse, {user}) => throw StateError('boom'));
Cell(receptor: receptor); // construction binds the template in place

final observations = <PulseObservation>[];
final pulse = Pulse<int>.governed(
  payload: 1,
  onObservation: (p, o) => observations.add(o),
);

receptor.call(pulse);

for (final o in observations) {
  print(o.runtimeType); // PulseProgress, PulseError — never PulseComplete
}
```

### 3.6 The terminal latch

Exactly one terminal event is delivered per pulse execution. The pulse's root
carries a latch:

- The **first** terminal event (`PulseComplete` or `PulseError`) is delivered
  and latches the pulse.
- Any **later** progress or terminal event for the same pulse — an
  asynchronous continuation racing a synchronous throw, a re-driven pulse —
  is **dropped** and reported to the ambient `Zone` via
  `Zone.current.handleUncaughtError`.

In tests, capture those warnings explicitly:

```dart
final zoneErrors = <Object>[];
await runZonedGuarded(() {
  Synapses().call(pulse);          // completes; latch set
  receptor.call(pulse);            // late progress -> dropped
}, (e, st) => zoneErrors.add(e));

print(zoneErrors.single); // StateError: Dropped progress observation …
```

### 3.7 A throwing observer never tears down the wave

Observer bookkeeping failures are isolated: the throw is routed to the
ambient zone and the reactive wave continues unchanged.

```dart
final zoneErrors = <Object>[];
await runZonedGuarded(() {
  final pulse = Pulse<int>.governed(
    payload: 1,
    onObservation: (p, o) => throw StateError('observer bug'),
  );
  Synapses().call(pulse); // completes normally despite the throw
}, (e, st) => zoneErrors.add(e));

print(zoneErrors.single is StateError); // true
```

### 3.8 Delivery semantics

- Observations are delivered **synchronously**, on the **same zone** and
  serialized thread that produced the settlement.
- Re-entering the graph from an observer should use the asynchronous paths
  (`cell.async.apply`, `synapses.async.call`) — a synchronous observer that
  re-enters the same serialized wave would deadlock.
- An observer is a **side channel**. It reports; it never decides, mutates,
  or retires anything.

### 3.9 Invalidation is orthogonal to execution

`PulseEphemeralPolicy.onInvalidate` is a **lifecycle** event on a different
axis. A pulse retired by its policy (TTL or hop limit) emits **no** terminal
observation — `onInvalidate` is the only signal that fires. Conversely, a
pulse whose execution settled *before* its TTL expired keeps its single
`PulseComplete`; the later invalidation adds nothing on the observation
channel.

```dart
final observations = <PulseObservation>[];
var invalidations = 0;

final pulse = Pulse<int>.governed(
  payload: 1,
  policy: PulseEphemeralPolicy(
    hopLimit: 1,
    onEvent: (cell, {required policy}) => (hops: 1),
    onInvalidate: (p) {
      invalidations++;
      return true;
    },
  ),
  onObservation: (p, o) => observations.add(o),
);

final receptor = Receptor((cell, pulse, {user}) => pulse);
Cell(receptor: receptor); // binds the template in place
receptor.call(pulse);     // retired mid-flight at the first hop

print(invalidations);   // 1
print(observations);    // [] — no progress, no complete, no error
```

### 3.10 Migrating from the removed legacy callbacks

`onComplete` / `onError` / `onProgress` were deprecated in `cell 2.x` and
**removed in `cell 3.0.0`**. The mechanical migration:

```dart
// before (no longer compiles):
Pulse.governed(
  payload: 'session_123',
  onComplete: (p) => print('done: ${p.payload}'),
  onError: (p, e, {stackTrace}) => log(e, stackTrace),
  onProgress: (p, cell, {message}) => updateBar(cell, message),
);

// after:
Pulse.governed(
  payload: 'session_123',
  onObservation: (p, o) => switch (o) {
    PulseProgress(:final cell, :final message) =>
        updateBar(cell, message),
    PulseComplete() => print('done: ${p.payload}'),
    PulseError(:final error, :final stackTrace) =>
        log(error, stackTrace),
  },
);
```

Two behaviour changes to internalise:

1. The legacy channel could fire `onError` **and then** `onComplete` for one
   execution. The canonical channel fires exactly **one** terminal event.
2. TTL / hop-limit invalidation used to fire `onError`. It no longer does —
   subscribe to `PulseEphemeralPolicy.onInvalidate` for that axis.

---

## 4. Governed Pulses and `PulseContext`

### 4.1 Governed vs. ungoverned

A pulse is **governed** when it carries a non-system `PulseContext`, a
`PulseEphemeralPolicy`, or both:

```dart
final plain = Pulse<int>(42);
print(plain.isGoverned); // false

final governed = Pulse<int>.governed(
  payload: 42,
  context: PulseContext.userAction(baseContext: Context.system, actor: 'user_42', reason: 'Manual edit'),
);
print(governed.isGoverned); // true
```

An observer alone does **not** make a pulse governed:

```dart
final watched = Pulse<int>.governed(
  payload: 42,
  onObservation: (p, o) {},
);
print(watched.isGoverned); // false
```

### 4.2 Building a `PulseContext`

```dart
final context = PulseContext(
  actor: 'admin',
  reason: 'Manual override',
  sensitivity: Sensitivity.restricted,
  auditLevel: AuditLevel.detailed,
  compliance: 'GDPR',
);

final pulse = Pulse<String>.governed(
  payload: 'Sensitive Operation',
  context: context,
  type: 'ops.override',
);
```

The factory forms are the ergonomic entry points:

```dart
PulseContext.userAction(baseContext: Context.system, actor: 'u_7', reason: 'tap:checkout');
PulseContext.system; // the default
PulseContext.fromEntries([
  Provenance.actor.entry('admin'),
  Provenance.reason.entry('override'),
]);
```

### 4.3 Context lineage is enforced

`evolve(context:)` requires the new context to descend from the current one
(or from `PulseContext.system`). Jumping to an unrelated context throws —
provenance cannot be forged:

```dart
final root = Pulse<int>.governed(
  payload: 1,
  context: PulseContext.userAction(baseContext: Context.system, actor: 'admin', reason: 'review'),
);

final next = PulseContext.fromEntries(
  [Provenance.reason.entry('reviewed')],
  parent: root.context,
);

final evolved = root.evolve(step: 'reviewed', context: next); // OK
```

---

## 5. Lifecycle: `PulseEphemeralPolicy`

A `PulseEphemeralPolicy` attaches a TTL, a hop limit, or both to a pulse.
**It governs existence; it does not report execution.**

### 5.1 The full shape

```dart
final policy = PulseEphemeralPolicy(
  duration: const Duration(seconds: 30),
  hopLimit: 5,
  onEvent: (cell, {required policy}) => (hops: policy.hops + 1),
  onInvalidate: (pulse) {
    print('Pulse expired');
    return true; // confirm the invalidation
  },
);

final pulse = Pulse<int>.governed(payload: 42, policy: policy);
```

### 5.2 The parameters

| Parameter | Meaning |
|---|---|
| `onEvent(cell, {required policy})` | Invoked each time the pulse reaches a cell. Returns `({int? hops})`; the returned hops value updates the policy's counter. |
| `onInvalidate(pulse)` | Invoked once when TTL or hop limit is exceeded. Return `true` to retire the pulse; `false` leaves it alive. |
| `hopLimit` | Maximum number of node traversals. |
| `duration` | Time-to-live. The timer is an **inactivity window**: every cell visit restarts it, so a pulse that keeps moving stays alive. |

### 5.3 Checking the pulse's lifecycle

```dart
if (pulse.isInvalidated) {
  // stale — the framework drops it automatically, and so should you
  return;
}
```

### 5.4 Policy vs. observation — the two axes

```dart
final events = <String>[];

final token = Pulse<String>.governed(
  payload: 'session_123',
  policy: PulseEphemeralPolicy(
    duration: const Duration(minutes: 5),
    onEvent: (cell, {required policy}) => (hops: 0),
    onInvalidate: (p) {
      events.add('invalidated');
      return true;
    },
  ),
  onObservation: (p, o) {
    if (o is PulseComplete) events.add('complete');
    if (o is PulseError) events.add('error');
  },
);

final host = Cell(receptor: Receptor((cell, pulse, {user}) => pulse));
Synapses(downstreams: [host]).call(token);
// events so far: ['complete'] — execution settled.

// … five minutes later the inactivity window expires …
// events: ['complete', 'invalidated'] — the lifecycle axis fired,
// but no second terminal observation appeared.
```

---

## 6. Evolving a Pulse

`evolve(...)` produces a new pulse that links back to the original:

```dart
final original = Pulse<int>(42);
final evolved = original.evolve(step: 'validated');

print(identical(evolved.parent, original)); // true
print(evolved.payload);                     // 42 (inherited)
print(evolved.trace);                       // ['validated']
```

### Parameters

- `pulse` — an optional sub-pulse to append (creates an `EvolvedPulse`
  causal branch).
- `step` — an optional description added to the trace.
- `context` — an optional new `PulseContext`; must descend from the current
  context (see §4.3).

At least one of `pulse`, `step`, or `context` must be non-null — otherwise an
assertion fails.

### `evolve` vs. `withStep`

```dart
final root = Pulse<int>(10);

final evolved = root.evolve(step: 'processed');
print(evolved is EvolvedPulse); // false — a flat marker, not a branch

final branched = root.evolve(pulse: Pulse<int>(20), step: 'mapped');
print(branched is EvolvedPulse); // true — a causal branch
print((branched as EvolvedPulse).parent == root); // true

final stepped = root.withStep('sanitized');
print(stepped.trace); // ['sanitized'] — lineage lengthened, no branch
```

Rule of thumb: `withStep` for breadcrumbs, `evolve(pulse:)` for a new causal
branch, `evolve(context:)` for a provenance transition.

### Observers survive evolution

The observer lives on the lineage root, so every descendant shares the same
observation channel and the same terminal latch:

```dart
final observations = <PulseObservation>[];
final root = Pulse<int>.governed(
  payload: 1,
  onObservation: (p, o) => observations.add(o),
);

final child = root.withStep('next');
Synapses().call(child);

print(observations.single is PulseComplete); // true — delivered on the root
```

---

## 7. Tracing a Pulse

### 7.1 The trace

```dart
final evolved = root
    .withStep('validation')
    .withStep('transformation')
    .withStep('persistence');

print(evolved.trace); // ['validation', 'transformation', 'persistence']
print(root.trace);    // [] — the root does not know about future steps
```

### 7.2 The parent chain

```dart
print(evolved.parent); // the pulse after 'transformation'
print(evolved.root);   // the original pulse
```

### 7.3 Full lineage

`lineage<T>(arg)` walks the chain from the root to the current pulse and
returns values in **chronological order**. Values are **filtered to the
requested type** — ancestors whose value does not match `T` are skipped,
never cast blindly:

```dart
final base = Pulse<double>(100.0, source: someCell, priority: 20);
final current = base.withStep('discount');

final history = current.lineage<double>(LineageArgument.payload);
print(history); // [100.0] — the payload is inherited, so the chain
                // contributes it once

final priorities = current.lineage<int>(LineageArgument.priority);
final sources = current.lineage<Cell?>(LineageArgument.source);
final types = current.lineage<Object?>(LineageArgument.type);
final policies = current.lineage<PulseEphemeralPolicy?>(LineageArgument.policy);
print(policies); // [] — no policy was ever attached
```

Available arguments: `payload`, `source`, `policy`, `type`, `priority`,
`context`.

### 7.4 Walking history by hand

```dart
Pulse? current = evolved;
while (current != null) {
  final step = current.trace.isEmpty ? '<root>' : current.trace.last;
  print('$step: ${current.payload}');
  current = current is EvolvedPulse ? current.parent : null;
}
```

---

## 8. Collective Pulses

A **CollectivePulse** bundles independent pulses into one atomic wave:

```dart
final p1 = Pulse<int>(1);
final p2 = Pulse<String>('hello');
final collective = Pulse.batch([p1, p2]);

// or, ad-hoc pairing:
final combined = p1 + p2;
```

### Key properties

- The collective's `payload` is an `Iterable<Pulse>` of the bundled pulses.
- Each sub-pulse keeps its own identity, trace, parent chain, and observer.
- The collective is **flat** — batching does not create a causal
  relationship between members (`+` nests pairs; `Pulse.batch` flattens).
- A collective observer fires **once for the batch**, not per sub-pulse.

### Iterating

```dart
for (final p in collective.payload) {
  print(p.payload); // 1, hello
}
```

Iterating the collective itself yields the collective as a single item —
iterate `payload` for the members.

### Governed collectives

`CollectivePulse.governed` adds policy, context, metadata, an observer, and an
authorization challenge:

```dart
final batch = CollectivePulse<int>.governed(
  [p1, p2],
  type: 'bulk_operation',
  context: PulseContext.userAction(baseContext: Context.system, actor: 'admin', reason: 'Bulk edit'),
  priority: 80,
  onObservation: (p, o) {
    if (o is PulseComplete) print('batch settled');
  },
  // Optional authorization gate: return the pulse to admit the receptor,
  // null to neutralise the signal.
  scrutinize: (receptor, {serializedCompletion}) =>
      authorized(receptor) ? p1 : null,
);
```

### Depth-first settlement

Sub-pulses deliver their terminal observations **before** the collective's
observer sees the settled batch:

```dart
final order = <String>[];
final sub = Pulse<int>.governed(
  payload: 1,
  onObservation: (p, o) {
    if (o is PulseComplete) order.add('sub');
  },
);
final batch = Pulse.batch<int>(
  [sub],
  onObservation: (p, o) {
    if (o is PulseComplete) order.add('batch');
  },
);

Synapses().call(batch);
print(order); // ['sub', 'batch']
```

---

## 9. The Pulse Shell and the Reciprocal Handshake

A **PulseShell** is a defensive proxy that hides the payload until the
receiver authenticates:

```dart
final pulse = Pulse<String>.governed(
  payload: 'Secret',
  context: PulseContext.userAction(baseContext: Context.system, actor: 'admin', reason: 'review'),
);
final shell = pulse.shell;

// In the untrusted receiver:
final unlocked = shell.scrutinize(receptor, null);
if (unlocked != null) {
  print(unlocked.payload); // revealed only after the handshake passes
}
```

### Properties

- The shell is **terminal** — it cannot be evolved or combined.
- The shell hides the payload and most metadata.
- The shell forces the **reciprocal handshake**: the framework's integrity
  gate may reject a pulse, and a pulse carrying a `scrutinize` function may
  reject a receptor. Neither side has unilateral authority.

### When to shell

- Passing a pulse to untrusted code (plugins, external integrations).
- Cross-boundary propagation where zero-trust is required.
- Compliance scenarios where access must be authenticated at every hop.

For trusted internal propagation, use the pulse directly — the handshake has
a cost.

---

## 10. Comparing Pulses and Equality

### 10.1 Execution precedence

Pulses implement `Comparable<Pulse>`. The ordering tiers are:

1. **Chronological** — earlier `timestamp` first.
2. **Priority** — higher priority first.
3. **Trace depth** — shallower traces first.

```dart
final low = Pulse<int>(1, priority: 20);
final high = Pulse<int>(2, priority: 80);

print(high.compareTo(low)); // negative: high wins
```

**Non-obvious but load-bearing:** two distinct pulses with identical
metadata compare **equal** (`0`). The async receptor treats `0` as "keep
insertion order" — that is its FIFO guarantee. Do not add a hash tiebreaker
when ordering distinct pulses; use a comparator with a submission sequence
instead.

### 10.2 Equality

Pulse equality is **structural for the envelope record**, not payload-wise
semantic equality. Do not treat `==` as a deep value comparison, and do not
compare observations structurally:

```dart
final a = Pulse<int>(1);
final b = Pulse<int>(1);
print(a == b); // false for two freshly stamped pulses (different records)

final o1 = PulseComplete();
final o2 = PulseComplete();
print(o1 == o2); // false — PulseObservation uses identity equality
```

For `PulseObservation` subclasses, compare fields directly when you need
structural equality: `.cell`, `.message`, `.error`.

---

## 11. Serialising a Pulse

### 11.1 The two idioms

```dart
// Encode — extension on Pulse<P>.
final json = pulse.toJson();

// Decode — factory on the Pulse interface, with a resolver for source
// cells and optional overrides for every wire field.
final decoded = Pulse.fromJson(
  json,
  resolver: (id) => graph.cellById(id),
  onObservation: myObserver, // optional override
);
```

`toJson` is an extension (not an interface method) so the `Pulse` interface
stays implementable by third parties. The underlying codec is the top-level
pair `encodePulse` / `decodePulse`.

### 11.2 What round-trips

| Field | Round-trips? | Notes |
|---|---|---|
| `payload` | ✅ JSON-encodable values | `int`, `String`, `bool`, `List`, `Map`, `null`. |
| `type` | ✅ `String` types | non-`String` types throw in strict mode. |
| `timestamp` | ✅ millisecond precision, UTC | sub-millisecond precision is lost. |
| `source.id` | ✅ if the resolver returns the cell | the resolver is your contract. |
| `priority` | ✅ | |
| `context` | ✅ via the `PulseContext` codec | |
| `parent` / `trace` / `root` | ✅ recursive | the full causal chain. |
| collective `children` | ✅ | `isComposite: true` plus a `children` array. |
| `policy` | ❌ | throws `PulseNotSerializable('policy')`. |
| `onObservation` | ❌ | throws `PulseNotSerializable('onObservation')`. |
| `scrutinize` | ❌ | throws. |
| branch counter / terminal latch | ❌ | per-wave runtime state; fresh on decode. |

### 11.3 Fail loudly, don't fake it

Strict encoding throws `PulseNotSerializable(field, pulse)` on the first
offending field **anywhere in the causal chain**:

- `policy` — lifecycle governance carries closures.
- `onObservation` — an observer cannot be serialized; silently dropping it
  would change replay semantics.
- `scrutinize` — an authorization challenge function.
- `source` — a cell whose `Cell.id` is empty.
- `payload` / `context` / `user` — not JSON-encodable.
- `type` — not a `String`.

`PulseDecodeError(message, cause)` is the decode counterpart: missing or
unsupported `__pulse__` version, malformed structure, or an invalid override
for the JSON's shape.

### 11.4 The resolver contract

```dart
typedef PulseResolver = Cell? Function(String id);
```

The codec is graph-agnostic: the wire records the source's `Cell.id` and the
decoder asks **your resolver** for the live cell. A `null` resolution is not
an error — the decoded pulse simply has `source == null`.

### 11.5 Overrides

`Pulse.fromJson` accepts an override for every wire field:

| Field | Absent override | Override | Sentinel |
|---|---|---|---|
| `policy` | `null` | the given policy | `pulseNullPolicy` |
| `context` | the JSON's context | the given context | — (`null` = use JSON) |
| `payload` | the JSON's payload | the given payload | — |
| `type` | the JSON's type | the given type | — |
| `source` | the resolved source | the given source | `pulseNullSource` |
| `step` | the JSON's step | the given step | — |
| `priority` | the JSON's priority | the given priority | — |
| `onObservation` | `null` | the given observer | — |

The sentinels disambiguate "explicitly override to `null`": pass
`pulseNullSource` / `pulseNullPolicy` **by identity** — a value that merely
equals a sentinel is an ordinary override.

The factory preserves the decoded **parent chain by construction** — a manual
`Pulse(...)` reconstruction would silently drop the causal lineage.

```dart
final reattached = Pulse.fromJson(
  json,
  resolver: resolver,
  policy: PulseEphemeralPolicy(
    duration: const Duration(minutes: 5),
    onEvent: (cell, {required policy}) => (hops: 0),
    onInvalidate: (p) => true,
  ),
  onObservation: (p, o) => print(o),
);
```

### 11.6 Collective pulses

A JSON with `isComposite: true` cannot take a `payload` override
(`PulseDecodeError`); children cannot be overridden. Build a different
collective via `Pulse.batch`.

### 11.7 Re-encoding an overridden pulse

Overriding `onObservation` or `policy` produces a pulse that cannot be
re-encoded strictly — `toJson` throws the corresponding
`PulseNotSerializable`. That is the honest answer: the caller chose to attach
a non-serializable field. Pass `lenient: true` to substitute and record.

### 11.8 Lenient mode

Strict mode (the default) fails loudly — the right discipline for a replay
ledger. Lenient mode (`lenient: true` on `encodePulse`, `decodePulse`,
`Pulse.fromJson`, or `Pulse.toJson`) is an explicit opt-in for callers who
**know** a field is non-serializable and accept its loss: diagnostic exports
and best-effort migrations.

Every substitution is recorded in a sorted `__skipped__` array on the wire
and surfaced via the decode-side `onSkipped` callback:

```dart
final json = Pulse.governed(
  payload: 1,
  onObservation: (p, o) {},
).toJson(lenient: true);

print(json['__skipped__']); // ['onObservation']

final skipped = <String>[];
Pulse.fromJson(json, lenient: true, onSkipped: skipped.addAll);
print(skipped); // ['onObservation']
```

### 11.9 The substitution table

| Field | Strict | Lenient substitution | Consequence |
|---|---|---|---|
| `onObservation` | throw | `null` | The observer never fires on replay. |
| `scrutinize` | throw | `null` | Authorization gate lost. |
| `policy` | throw | `null` | The pulse becomes **immortal** (no TTL). |
| `source` (empty `id`) | throw | `null` | Origin cannot be rebuilt. |
| `context` (codec failure) | throw | `PulseContext.system` | Runs at system authority. |
| `payload` (non-JSON) | throw | `null` | Payload lost. |
| `user` (non-JSON) | throw | `null` | Custom metadata lost. |
| `type` (non-`String`) | throw | `null` | Discriminator lost. |

### 11.10 What lenient does NOT suppress

Lenient mode resolves reference gaps and non-serializable fields in a
well-formed document. Structural corruption still throws in both modes: a
missing or unsupported `__pulse__` version, a malformed `parent`, a malformed
`children` array, an unparseable timestamp.

### 11.11 Recovery paths

- Re-attach a policy or observer via `Pulse.fromJson`'s overrides — an
  override always wins and is never counted as skipped.
- Lenient mode is a **per-operation flag**, not a property of the decoded
  pulse: a pulse does not remember it was decoded leniently; the omission is
  re-detected on the next strict encode.

---

## 12. Common Patterns

### 12.1 Log completion of an audited operation

```dart
final auditPulse = Pulse<String>.governed(
  payload: 'Sensitive Operation',
  context: PulseContext.userAction(baseContext: Context.system, actor: 'admin', reason: 'Manual override'),
  onObservation: (p, o) {
    switch (o) {
      case PulseComplete():
        auditLog.add('${p.payload}: completed');
      case PulseError(:final error):
        auditLog.add('${p.payload}: failed — $error');
      case PulseProgress():
        break;
    }
  },
);
```

### 12.2 Wait for a batch to settle

```dart
final done = Completer<void>();
final batch = Pulse.batch(
  [addEvent, removeEvent, updateEvent],
  onObservation: (p, o) {
    if (o is PulseComplete && !done.isCompleted) done.complete();
    if (o is PulseError && !done.isCompleted) {
      done.completeError(o.error, o.stackTrace);
    }
  },
);
await receptor.async.call(batch);
await done.future;
```

### 12.3 Drive a progress bar

```dart
final pulse = Pulse<int>.governed(
  payload: job.id,
  onObservation: (p, o) {
    switch (o) {
      case PulseProgress(:final message):
        ui.update(message ?? 'processing…');
      case PulseComplete():
        ui.done();
      case PulseError(:final error):
        ui.failed(error);
    }
  },
);
```

### 12.4 Hop-limited broadcast

```dart
final bounded = Pulse<int>.governed(
  payload: 42,
  policy: PulseEphemeralPolicy(
    hopLimit: 3,
    onEvent: (cell, {required policy}) => (hops: policy.hops + 1),
    onInvalidate: (p) {
      logger.warn('broadcast stopped after 3 hops');
      return true;
    },
  ),
);
```

### 12.5 TTL token with lifecycle logging

```dart
final token = Pulse<String>.governed(
  payload: 'session_123',
  policy: PulseEphemeralPolicy(
    duration: const Duration(minutes: 5),
    onEvent: (cell, {required policy}) => (hops: 0),
    onInvalidate: (p) {
      sessions.remove(p.payload);
      return true;
    },
  ),
  onObservation: (p, o) {
    if (o is PulseComplete) metrics.tokenUsed(p.payload);
  },
);
```

### 12.6 Defensive propagation

```dart
final shell = pulse.shell;
sendToPlugin(shell); // the plugin must complete the handshake
```

### 12.7 Replay with a fresh observer

```dart
final wire = pulse.toJson(lenient: true);          // drop the observer
final replayed = Pulse.fromJson(
  wire,
  lenient: true,
  onObservation: (p, o) => replayLog.add(o),      // fresh observer
);
```

### 12.8 Forensic export

```dart
final record = {
  'trace': pulse.trace,
  'root_timestamp': pulse.root.timestamp.toIso8601String(),
  'source': pulse.source?.id,
  'type': pulse.type,
  'priority': pulse.priority,
  'timestamp': pulse.timestamp.toIso8601String(),
  'is_governed': pulse.isGoverned,
  'is_invalidated': pulse.isInvalidated,
};
await persist(record);
```

---

## 13. Anti-Patterns

❌ **Mutating a pulse directly.** Pulses are immutable. Use `evolve` or
`withStep` to derive a new pulse.

❌ **Using the removed legacy callbacks.** `onComplete` / `onError` /
`onProgress` no longer exist in `cell 3.0.0`. Use `onObservation`.

❌ **Adding a `default:` arm to a `PulseObservation` switch.** The hierarchy
is `sealed`; the whole point is compiler-checked exhaustiveness. A default
arm silently hides future phases.

❌ **Expecting a terminal observation after invalidation.** TTL / hop-limit
retirement is the lifecycle axis — only `onInvalidate` fires.

❌ **Expecting both `PulseError` and `PulseComplete` for one execution.**
Exactly one terminal event wins; the rest are dropped to the zone.

❌ **Swallowing a dropped-observation zone error in production.** Route
`Zone.current.handleUncaughtError` to a real handler so latches and observer
bugs surface.

❌ **Re-entering the same cell synchronously from an observer.** Observations
run inside the serialized wave; use `cell.async.apply` /
`synapses.async.call` for re-entry.

❌ **Iterating a collective expecting sub-pulses.** Iterate
`collective.payload` for the members.

❌ **Replacing a pulse's context with an unrelated one.** Contexts must
follow causal lineage.

❌ **Evolving a shell.** Shells are terminal — unlock first via `scrutinize`.

❌ **Assuming `payload` becomes `null` after invalidation.** The payload
stays readable; only propagation is blocked.

❌ **Serialising a pulse with an observer in strict mode.** It throws
`PulseNotSerializable('onObservation')` — that is the contract. Use lenient
mode deliberately, or strip the field.

❌ **Comparing distinct pulses with `==` for ordering decisions.** Use
`compareTo` (and remember `0` means FIFO for the async receptor).

---

# Part II — AI Coding Agent Decision Tree

## 14. How to Use This Section

This section is a procedural specification for AI prompt agents that generate
pulse-related code.

**Rules for AI agents:**

1. **Follow the decision tree first.** Do not skip to the procedures.
2. **Do not read Part I first.** Everything an agent needs is here.
3. **Follow the numbered steps in order.**
4. **✅ marks a post-condition.** Verify before proceeding.
5. **⚠️ marks a failure mode.** If observed, stop and report.
6. **❌ marks a prohibition.** Never violate.
7. **📋 marks a canonical template.** Adapt names and types; preserve
   structure.

When the requirement is ambiguous, ask a clarifying question **before**
choosing a procedure.

**Live signatures (pinned at `cell 3.0.0`):**

```dart
Pulse<P>(P? payload, {dynamic type, Cell? source, int? priority, String? step})

Pulse<P>.governed({
  PulseEphemeralPolicy? policy,
  PulseContext? context,
  P? payload,
  String? type,
  Cell? source,
  String? step,
  int? priority,
  void Function(Pulse pulse, PulseObservation observation)? onObservation,
})

Pulse<P>.fromJson(Map<String, dynamic> json, {
  PulseResolver? resolver,
  bool lenient = false,
  void Function(List<String> skipped)? onSkipped,
  Object? policy,
  PulseContext? context,
  P? payload,
  String? type,
  Cell? source,
  String? step,
  int? priority,
  void Function(Pulse pulse, PulseObservation observation)? onObservation,
})
```

**Observation phases (sealed — switch exhaustively):**

```dart
PulseProgress(Cell cell, {String? message})
PulseComplete()
PulseError(Object error, StackTrace stackTrace)
```

---

## 15. Decision Tree

Start at Step 1.

### Step 1 — Create a new pulse?

- **Yes, ungoverned** → **Procedure A** (§16).
- **Yes, governed** → **Procedure B** (§17).
- **No** → Step 2.

### Step 2 — Observe the pulse's execution?

Ask: "Does the code need to know when this pulse completes, fails, or
reports progress?"

- **Yes** → **Procedure C** (§18).
- **No** → Step 3.

### Step 3 — Attach a lifecycle?

Ask: "Does the pulse need a TTL, hop limit, or invalidation hook?"

- **Yes** → **Procedure D** (§19).
- **No** → Step 4.

### Step 4 — Derive a new pulse?

- **Yes, evolve the envelope** → **Procedure E** (§20).
- **Yes, add a trace step only** → **Procedure F** (§21).
- **No** → Step 5.

### Step 5 — Bundle multiple pulses?

- **Yes** → **Procedure G** (§22).
- **No** → Step 6.

### Step 6 — Defensively share a pulse?

- **Yes** → **Procedure H** (§23).
- **No** → Step 7.

### Step 7 — Process incoming pulses in a receptor?

- **Yes** → **Procedure I** (§24).
- **No** → Step 8.

### Step 8 — Serialise or deserialise?

- **Yes** → **Procedure J** (§25).
- **No** → verify with the checklist (§26).

---

## 16. Procedure A: Construct an Ungoverned Pulse

**Purpose.** Create a simple pulse with no explicit context or policy.

### Steps

1. Identify the payload type `P` and value.
2. Optionally identify `type`, `priority`, `source`, `step`.
3. Emit the call.

📋 Canonical template:

```dart
final pulse = Pulse<P>(
  payload,           // required
  type: 'some.tag',  // optional classifier
  priority: 60,      // optional, default 20
  source: cell,      // optional emitting cell
  step: 'origin',    // optional initial breadcrumb
);
```

✅ Post-condition: `pulse.isGoverned` is `false`.

❌ Prohibition: Do not pass `context` or `policy` — those are reserved for
`Pulse.governed`.

---

## 17. Procedure B: Construct a Governed Pulse

**Purpose.** Create a pulse with explicit context and/or policy.

### Steps

1. Decide whether a `PulseContext` is needed (security-sensitive or audited
   operations → yes).
2. Decide whether a `PulseEphemeralPolicy` is needed (TTL / hop limit → yes;
   see Procedure D).
3. Decide whether an `onObservation` observer is needed (see Procedure C).
4. Emit the call.

📋 Canonical template:

```dart
final pulse = Pulse<P>.governed(
  payload: value,
  context: pulseContext,               // optional; a governed pulse has
                                       // context and/or policy
  policy: pulsePolicy,                 // optional
  type: 'some.tag',                    // optional
  priority: 60,                        // optional
  source: cell,                        // optional
  onObservation: (pulse, observation) {
    // see Procedure C
  },
);
```

✅ Post-condition: `pulse.isGoverned` is `true` when `context` or `policy`
is non-null.

⚠️ Failure mode: If neither `context` nor `policy` is provided, the pulse is
not governed even with an observer. Warn the user and suggest Procedure A.

---

## 18. Procedure C: Observe a Pulse's Execution

**Purpose.** Attach the canonical `onObservation` channel.

### Steps

1. Identify which phases the caller needs: progress, completion, failure.
2. Write an exhaustive `switch` over `PulseObservation` — **no `default:`
   arm**.
3. Keep the observer passive: never mutate cells or pulses inside it.
4. Attach via `Pulse.governed`, `Pulse.batch`, `CollectivePulse.governed`,
   or `Pulse.fromJson`.

📋 Canonical template:

```dart
onObservation: (pulse, observation) {
  switch (observation) {
    case PulseProgress(:final cell, :final message):
      // zero-or-more, non-terminal
      updateProgress(cell, message);
    case PulseComplete():
      // terminal: success — exactly once per execution
      onSuccess(pulse);
    case PulseError(:final error, :final stackTrace):
      // terminal: failure — exactly once per execution
      onFailure(error, stackTrace);
  }
},
```

✅ Post-conditions:

- The switch has one arm per sealed phase and no `default:`.
- The observer returns `void` and does not throw; if it can throw, the
  caller accepts zone routing (`Zone.current.handleUncaughtError`).
- The code does not assume a terminal event fires after a
  `PulseEphemeralPolicy` invalidation.

⚠️ Failure modes:

- An observer that re-enters the same cell synchronously deadlocks the
  serialized wave — use `cell.async.apply` / `synapses.async.call`.
- A late progress or second terminal event is dropped and reported to the
  zone; do not build logic that depends on it.

❌ Prohibitions:

- Never use the removed `onComplete` / `onError` / `onProgress` parameters.
- Never fire an observation manually "to help the caller" — the framework
  owns the emission points and the latch.
- Never expect both a `PulseError` and a `PulseComplete` for one execution.

---

## 19. Procedure D: Attach a `PulseEphemeralPolicy`

**Purpose.** Give the pulse a TTL, hop limit, or invalidation hook.

### Steps

1. Choose the expiry mechanism: `duration` (inactivity TTL), `hopLimit`, or
   both.
2. Write `onEvent` — it receives the **cell**, returns `({int? hops})`.
3. Write `onInvalidate` — it receives the pulse and returns `bool`.
4. Attach the policy to a governed pulse.

📋 Canonical template:

```dart
final policy = PulseEphemeralPolicy(
  duration: const Duration(seconds: 30),   // optional
  hopLimit: 5,                             // optional
  onEvent: (cell, {required policy}) =>
      (hops: policy.hops + 1),             // required
  onInvalidate: (pulse) {                  // required
    // lifecycle signal only — no PulseObservation fires here
    log('expired');
    return true;                           // true retires the pulse
  },
);

final pulse = Pulse<int>.governed(payload: 42, policy: policy);
```

✅ Post-conditions:

- At least one of `duration` / `hopLimit` is set.
- `onEvent` updates `hops` when a hop limit is used.
- `onInvalidate` returns `true` for retirement.
- No terminal observation is attached to the invalidation path; lifecycle
  and execution are separate axes.

⚠️ Failure modes:

- Returning `false` from `onInvalidate` leaves the pulse alive.
- The TTL is an **inactivity window** — every cell visit restarts it; do not
  document it as a one-shot wall-clock deadline.

❌ Prohibition: Do not route invalidation into `onObservation` manually.
The framework deliberately does not.

---

## 20. Procedure E: Evolve a Pulse

**Purpose.** Derive a new pulse with a trace step, sub-pulse, or new context.

### Steps

1. Identify the base pulse.
2. Choose what is added: `step`, `pulse`, and/or `context`.
3. If a context is added, it must descend from the base pulse's context (or
   from `PulseContext.system`).

📋 Canonical template:

```dart
final evolved = basePulse.evolve(
  step: 'validation',                       // optional breadcrumb
  pulse: someSubPulse,                      // optional causal branch
  context: nextContext,                     // optional; must be a descendant
);
```

✅ Post-conditions:

- `evolved.parent == basePulse` (for `EvolvedPulse` results).
- `evolved.trace` contains the new step.
- The lineage root's observer (if any) remains attached.

⚠️ Failure modes:

- No `step`, `pulse`, or `context` → assertion error.
- Unrelated context → runtime `StateError` (causal integrity gate).

❌ Prohibition: Do not use `evolve` to mutate the payload in place — it
derives a new pulse; the original is unchanged.

---

## 21. Procedure F: Add a Trace Step

**Purpose.** Append a breadcrumb without creating a causal branch.

📋 Canonical template:

```dart
final stepped = basePulse.withStep('sanitized');
```

✅ Post-condition: `stepped.trace` ends with the new step.

⚠️ Failure mode: `withStep` does **not** create an `EvolvedPulse`. If the
caller needs a causal branch, use Procedure E with `pulse:`.

❌ Prohibition: Do not call `withStep` on a `PulseShell`.

---

## 22. Procedure G: Build a Collective Pulse

**Purpose.** Bundle independent pulses into one atomic wave.

### Steps

1. Identify the pulses to bundle.
2. Choose `Pulse.batch([…])` (flat) or `+` (pairing).
3. Attach metadata, a policy, an observer, and/or a `scrutinize` gate only
   when the collective itself needs them.

📋 Canonical template:

```dart
final collective = Pulse.batch([p1, p2, p3]);

final governed = CollectivePulse<P>.governed(
  [p1, p2],
  type: 'bulk',
  context: pulseContext,        // optional
  priority: 80,                 // optional
  onObservation: (p, o) {       // fires once for the batch
    if (o is PulseComplete) onBatchDone();
  },
  scrutinize: (receptor, {serializedCompletion}) =>
      authorize(receptor),      // optional gate
);
```

✅ Post-conditions:

- `collective.isComposite` is `true`.
- `collective.payload` is an `Iterable<Pulse>`.
- Sub-pulse terminal observations precede the collective's terminal
  observation (depth-first settlement).

⚠️ Failure modes:

- Iterating the collective yields the collective itself; iterate `payload`
  for members.
- A `payload` override on a collective JSON is rejected
  (`PulseDecodeError`).

❌ Prohibition: Do not assume the collective observer fires once per
sub-pulse.

---

## 23. Procedure H: Defensively Shell a Pulse

**Purpose.** Prepare a pulse for untrusted receivers.

📋 Canonical template:

```dart
final shell = pulse.shell;
untrustedReceiver.receive(shell);

// In the receiver:
final unlocked = shell.scrutinize(receptor, null);
if (unlocked == null) return; // handshake failed; the signal is neutralised
process(unlocked);
```

✅ Post-condition: `shell is PulseShell`.

⚠️ Failure mode: Shells are terminal — unlock before evolving.

❌ Prohibitions:

- Do not shell trusted internal paths.
- Do not catch a failed handshake and continue as if it passed.

---

## 24. Procedure I: Process a Pulse in a Receptor

**Purpose.** Implement receptor logic that inspects, filters, or transforms
incoming pulses.

### Steps

1. Identify the receptor contract: what it accepts, what it produces.
2. Choose pass-through, transform, or filter.
3. Remember the framework reports `PulseProgress` when the receptor picks
   the pulse up, and one terminal observation when the wave settles.

📋 Canonical template — pass-through:

```dart
Receptor((cell, pulse, {user}) => pulse);
```

📋 Canonical template — transform:

```dart
Receptor((cell, pulse, {user}) {
  final newPayload = transform(pulse.payload);
  return Pulse(newPayload, type: 'transformed');
});
```

📋 Canonical template — filter:

```dart
Receptor((cell, pulse, {user}) {
  if (shouldDrop(pulse)) return null; // terminal branch: pulse completes
  return pulse;
});
```

✅ Post-condition: The receptor returns `Pulse?`; `null` drops the pulse.

⚠️ Failure modes:

- A throwing receptor produces a `PulseError` observation (if the pulse is
  observed) and the pulse is dropped; no `PulseComplete` follows.
- A dropped pulse still settles — filter suppression delivers
  `PulseComplete`, not `PulseError`.

❌ Prohibition: Do not return a pulse of a different payload type with a
cast — build a fresh `Pulse` of the new type.

---

## 25. Procedure J: Serialise and Deserialise a Pulse

**Purpose.** Move a pulse across a wire or storage boundary.

### Steps

1. Choose strict mode unless the caller explicitly accepts field loss.
2. Provide a `PulseResolver` when the wire carries a `source`.
3. Apply overrides for local-only fields (`policy`, `onObservation`).
4. In lenient mode, surface `__skipped__` / `onSkipped` to the caller.

📋 Canonical template — strict round-trip:

```dart
final json = pulse.toJson();
final decoded = Pulse.fromJson(
  json,
  resolver: (id) => graph.cellById(id),
);
```

📋 Canonical template — reattach local-only fields:

```dart
final decoded = Pulse.fromJson(
  json,
  resolver: resolver,
  policy: myPolicy,
  onObservation: (p, o) => replayLog.add(o),
);
```

📋 Canonical template — lenient export:

```dart
final json = pulse.toJson(lenient: true);
final skipped = <String>[];
final decoded = Pulse.fromJson(json, lenient: true, onSkipped: skipped.addAll);
print(json['__skipped__']); // every substituted field, sorted
```

✅ Post-conditions:

- Strict encode throws `PulseNotSerializable` for `policy`,
  `onObservation`, `scrutinize`, an unresolvable source, or a
  non-JSON-encodable field.
- Lenient encode records every substitution in `__skipped__`.
- Overrides win over the JSON and are never counted as skipped.

⚠️ Failure modes:

- A pulse with an overridden `onObservation` / `policy` cannot be re-encoded
  strictly.
- Lenient mode does **not** suppress structural corruption.

❌ Prohibitions:

- Do not silently drop fields — use lenient mode and surface `__skipped__`.
- Do not override a collective pulse's payload.

---

## 26. Verification Checklist for AI Agents

Before returning generated pulse code, verify all of the following.

### Types

✅ The payload type matches the declared generic `P`.
✅ The `context` is a `PulseContext`, the `policy` a
`PulseEphemeralPolicy`.
✅ The observer signature is `(Pulse pulse, PulseObservation observation)`.

### Observation

✅ The `switch` over `PulseObservation` is exhaustive — no `default:` arm.
✅ Exactly one terminal event per execution is assumed (`PulseError` XOR
`PulseComplete`).
✅ The code does not expect a terminal observation after invalidation.
✅ A throwing observer is tolerated (zone routing), or deliberately
documented.
✅ No removed legacy callback (`onComplete` / `onError` / `onProgress`)
appears anywhere.

### Lifecycle

✅ `onEvent` receives the **cell** and returns `({int? hops})`.
✅ `onInvalidate` returns a `bool`.
✅ At least one of `duration` / `hopLimit` is set when a policy is used.

### Lineage

✅ Evolved pulses link to their parent.
✅ New contexts descend from current contexts.
✅ `withStep` is used for breadcrumbs, `evolve(pulse:)` for branches.

### Collectives

✅ `Pulse.batch` for flat bundling; `+` for pairing.
✅ Members are iterated via `payload`.
✅ Sub-pulse observations precede the collective's.

### Shelling

✅ Shells go only to untrusted receivers.
✅ A failed handshake stops processing.

### Serialisation

✅ Strict encode is used unless field loss is explicitly accepted.
✅ A resolver is provided when sources must survive the wire.
✅ `__skipped__` / `onSkipped` are surfaced in lenient mode.

### Correctness

✅ The generated code compiles under `dart analyze`.
✅ Any ambiguity was resolved with the user.
✅ The chosen procedure matches the decision tree's outcome.

If any check fails, correct the code before returning it. If a check cannot
be verified, ask the user for clarification.

---

## 27. References

| Document | Purpose |
|---|---|
| [`README.md`](README.md) | Package overview. |
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Design rationale for the substrate. |
| [`HowTo-Start.md`](HowTo-Start.md) | Getting started with `cell`. |
| [`HowTo-Context.md`](HowTo-Context.md) | Contexts, deputies, and pulse contexts. |
| [`HowTo-PulseEphemeralPolicy.md`](HowTo-PulseEphemeralPolicy.md) | The lifecycle policy in depth. |
| [`HowTo-Receptor.md`](HowTo-Receptor.md) | Processing pulses inside receptors. |
| [`HowTo-Synapses.md`](HowTo-Synapses.md) | Propagation and terminal branches. |
| [`HowTo-Causal-Replay.md`](HowTo-Causal-Replay.md) | Replay, ledger, and serialisation. |
| [`doc/migration/pulse-observation.md`](../doc/migration/pulse-observation.md) | Migration guide for the removed legacy callbacks. |
| [`packages/cell_organ/guide/HowTo-Relations.md`](../cell_organ/guide/HowTo-Relations.md) | Relations (which emit `RelatablePulse`). |
| [`packages/cell_organ/guide/Conactive_Model_Reference.md`](../cell_organ/guide/Conactive_Model_Reference.md) | The biological vocabulary explained. |

---

*If a guide and the source disagree, the source is current.*
