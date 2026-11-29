# HowTo-Instruction.md

**Encapsulating Business Logic in Instructions and Receptors**
*A guide for human developers and AI prompt agents*

> Verified against `cell 3.0.0` (the PulseObservation release). `cell_flow`
> is the Instruction-heavy package in this workspace — the operators you find
> there are assembled from exactly the factories described here.

---

## Abstract

An `Instruction` is a **discrete, stateless, composable unit of logic** that
defines how a `Receptor` reacts to a `Pulse`. In the framework's biological
vocabulary, instructions are the DNA of the nucleus: small blueprints that
can be chained, branched, and reused across cells.

This guide covers the four factory constructors — `Instruction`,
`Instruction.future`, `Instruction.chain` (with the `strategy` parameter),
and the `+` operator — and shows how to mix them to **customize a Receptor**
so that a Cell's functionality can be **expanded** (more steps) or
**reduced** (skipped steps) without rewriting the cell.

It is written in two parts:

- **Part I — Human Guide.** Prose, tables, and a complete real-life worked
  example: an **Order Processing Cell** assembled from basic, future, chained,
  and strategy-driven instructions.
- **Part II — AI Coding Agent Decision Tree.** Procedural rules and canonical
  templates for AI prompt agents. AI agents should jump directly to Part II.

---

## Table of Contents

**Part I — Human Guide**

1. [What an Instruction Is](#1-what-an-instruction-is)
2. [The Basic `Instruction` Factory](#2-the-basic-instruction-factory)
3. [`Instruction.future` — Asynchronous Continuation](#3-instructionfuture--asynchronous-continuation)
4. [`Instruction.chain` and the `+` Operator](#4-instructionchain-and-the--operator)
5. [The `strategy` Parameter — Custom Orchestration](#5-the-strategy-parameter--custom-orchestration)
6. [Instructions Inside a Receptor](#6-instructions-inside-a-receptor)
7. [Errors and `PulseObservation`](#7-errors-and-pulseobservation)
8. [Worked Example — The Order Processing Cell](#8-worked-example--the-order-processing-cell)
9. [Expanding and Reducing a Cell's Functionality](#9-expanding-and-reducing-a-cells-functionality)
10. [Common Patterns](#10-common-patterns)
11. [Anti-Patterns](#11-anti-patterns)

**Part II — AI Coding Agent Decision Tree**

12. [How to Use This Section](#12-how-to-use-this-section)
13. [Decision Tree](#13-decision-tree)
14. [Procedure A: Write a Basic Instruction](#14-procedure-a-write-a-basic-instruction)
15. [Procedure B: Write a Future Instruction](#15-procedure-b-write-a-future-instruction)
16. [Procedure C: Compose a Chain](#16-procedure-c-compose-a-chain)
17. [Procedure D: Orchestrate with a Strategy](#17-procedure-d-orchestrate-with-a-strategy)
18. [Procedure E: Wire Instructions into a Receptor](#18-procedure-e-wire-instructions-into-a-receptor)
19. [Procedure F: Subclass `InstructionBase`](#19-procedure-f-subclass-instructionbase)
20. [Verification Checklist for AI Agents](#20-verification-checklist-for-ai-agents)
21. [References](#21-references)

---

# Part I — Human Guide

## 1. What an Instruction Is

An `Instruction<C, I, O>` is a callable object with three type parameters:

| Parameter | Bound | Meaning |
|---|---|---|
| `C` | `Cell` | The host cell that executes the instruction. |
| `I` | `Pulse` | The input pulse type. |
| `O` | `Pulse` | The output pulse type. |

Its whole contract is one method:

```dart
O? call(I pulse, {
  C? cell,
  void Function({required Pulse? result, required dynamic token})? future,
  dynamic token,
});
```

- Return a `Pulse` — the signal continues (transformed).
- Return `null` — the signal is dropped at this stage.
- Throw — the instruction's safety boundary catches it, routes it to the
  pulse's `PulseError` observation, and drops the pulse (see §7).

Instructions are **stateless by convention**: configuration travels in the
`user` metadata slot, never in mutable instance fields.

### Instruction vs. closure vs. cell_flow operator

| Choice | When |
|---|---|
| A bare closure passed to `Receptor(...)` | One-off logic that will never be reused or composed. |
| `Instruction` / `Instruction.future` / `Instruction.chain` | Reusable, testable, composable logic; the standard building block. |
| A `cell_flow` operator (`Flow.map`, `Flow.debounce`, …) | Declarative stream-style wiring over a source cell. Those operators are themselves built from these factories — when you need a custom operator, this is the layer you extend. |

### The three-stage mental model

A receptor pipeline has three slots — `preProcess` → `instruction` →
`postProcess` — and every one of them is just an `Instruction`. All the
machinery in this guide composes into those slots.

---

## 2. The Basic `Instruction` Factory

```dart
const factory Instruction(
  O? Function(I pulse, {C? cell, dynamic user}) instruction, {
  dynamic user,
});
```

### 2.1 A transformation

```dart
final doubleValue = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final value = pulse.payload as int;
  return Pulse<int>(value * 2);
});
```

`pulse.payload` is `dynamic`, so payload casts are part of the contract —
keep them near the top of the function.

### 2.2 A filter (return `null` to drop)

```dart
final positiveOnly = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final value = pulse.payload as int;
  return value > 0 ? pulse : null; // null drops the pulse
});
```

### 2.3 Using the host cell

```dart
final withCellInfo = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final host = cell;
  if (host == null) return pulse;
  print('processing on ${host.runtimeType}');
  return pulse;
});
```

The `cell` is nullable — the framework supplies it during receptor execution,
but unit tests may call the instruction standalone.

### 2.4 Configuration through `user`

`user` is the instruction's configuration slot. Use it instead of closures
over mutable state:

```dart
final scaleBy = Instruction<Cell, Pulse, Pulse>(
  (pulse, {cell, user}) {
    final scale = user as int? ?? 1;
    return Pulse<int>((pulse.payload as int) * scale);
  },
  user: 3,
);

final result = scaleBy.call(Pulse<int>(10));
print((result as Pulse).payload); // 30
```

### 2.5 Using the pulse extensions

`Pulse` ships fluent helpers — `.tap`, `.attach`, `.cast` — that keep
instructions terse and preserve lineage. Note that `pulse.map` is shadowed
by the `Iterable` view on `Pulse`; build the transformed pulse explicitly
and keep the causal link with `evolve(pulse:)`. `evolve` preserves the
payload type — when the payload **type changes**, emit a fresh `Pulse`
instead (a new root; see §8.1's `confirmOrder`):

```dart
final increment = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final value = pulse.payload as int;
  return pulse.evolve(pulse: Pulse<int>(value + 1));
});

final logged = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  return pulse.tap((v) => auditLog.add(v));
});
```

### 2.6 Testing an instruction in isolation

Instructions are plain callables — no graph needed:

```dart
final result = doubleValue.call(Pulse<int>(21));
print(result?.payload); // 42
```

---

## 3. `Instruction.future` — Asynchronous Continuation

```dart
const factory Instruction.future(
  O? Function(
    I pulse, {
    C? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) instruction, {
  dynamic user,
});
```

### 3.1 The contract

1. The instruction is invoked synchronously and **returns `null`
   immediately** — the signal suspends.
2. Later — after a timer, network call, or database write — call
   `future(result: …, token: token)` to resume propagation.
3. Pass the `token` you received back through. In the current framework the
   built-in factory stages receive `token: null`; the receiver of the resume
   treats `null` as "propagate this result to the cell's downstream graph."

### 3.2 A delay stage

```dart
final delayOneSecond = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    Timer(const Duration(seconds: 1), () {
      future?.call(result: pulse, token: token);
    });
    return null; // nothing propagates until the timer fires
  },
);
```

### 3.3 Resuming with a transformed result

You may transform before resuming — do the work *inside* the async block:

```dart
final fetchStock = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    api.lookup((pulse.payload as String)).then((quantity) {
      final enriched = Pulse<int>(quantity, step: 'stock');
      future?.call(result: enriched, token: token);
    });
    return null;
  },
);
```

### 3.4 Non-obvious: future stages and chain tails

When a future stage is in the **middle** of a chain, the resumed result is
forwarded to the outer continuation — the receptor's downstream broadcast —
and any *synchronous stages after it in the same chain do not run again on
resume*. Two clean recipes:

1. **Put the future stage last in the chain.**
2. **Put post-async work in `postProcess`** — the receptor runs `postProcess`
   on the resumed result before broadcasting (verified in §8.5).

If neither fits, fold the remaining work into the resume callback itself.

### 3.5 Never call `future` twice

The resume callback is one-shot by contract. Guard against double completion:

```dart
var resumed = false;
final once = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    void resume(Pulse? result) {
      if (resumed) return;
      resumed = true;
      future?.call(result: result, token: token);
    }

    onTimeout(() => resume(null)); // null drops the pulse
    onSuccess((value) => resume(Pulse<int>(value)));
    return null;
  },
);
```

---

## 4. `Instruction.chain` and the `+` Operator

```dart
const factory Instruction.chain(
  Iterable<Instruction> instructions, {
  dynamic user,
  O? Function(I pulse, {C? cell, dynamic user})? strategy,
});
```

### 4.1 Sequential composition with `+`

```dart
final trim = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final value = pulse.payload as String;
  return pulse.evolve(pulse: Pulse<String>(value.trim()));
});
final upper = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final value = pulse.payload as String;
  return pulse.evolve(pulse: Pulse<String>(value.toUpperCase()));
});
final log = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  return pulse.tap((v) => print(v));
});

final pipeline = trim + upper + log;
```

The output of each stage is the input of the next.

### 4.2 Short-circuit on `null`

If any stage returns `null`, the chain stops there and the pulse is dropped:

```dart
final dropSmall = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  return (pulse.payload as int) >= 5 ? pulse : null;
});

final pipeline = dropSmall + increment;
print(pipeline.call(Pulse<int>(1))); // null — increment never ran
print(pipeline.call(Pulse<int>(9))?.payload); // 10
```

### 4.3 Errors are contained per stage

A throwing stage fails the pulse (PulseError) and the chain stops — the
remaining stages are **not** run:

```dart
final boom = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  throw StateError('boom');
});
final after = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  calls.add('after'); // never reached when boom throws
  return pulse;
});

final chain = boom + after;
// The throw is contained; the pulse fails and the chain drops it.
```

### 4.4 `Instruction.chain` vs. `+`

`Instruction.chain` is the explicit form — and the only form that accepts a
`strategy`. `+` is sugar for a two-stage chain:

```dart
final explicit = Instruction<Cell, Pulse, Pulse>.chain([trim, upper, log]);
final fluent = trim + upper + log; // equivalent sequential behavior
```

---

## 5. The `strategy` Parameter — Custom Orchestration

The `strategy` replaces the default sequential loop with **your**
orchestration function. This is where business rules live: skip steps, add
steps, reorder steps, or branch on the pulse.

```dart
O? Function(I pulse, {C? cell, dynamic user})? strategy
```

### 5.1 Skipping a step conditionally

```dart
final skipValidationForAdmin = Instruction<Cell, Pulse, Pulse>.chain(
  [trim, validate, log],
  strategy: (pulse, {cell, user}) {
    final actor = user as String?;
    var current = trim.call(pulse, cell: cell);
    if (actor != 'admin') {
      current = validate.call(current!, cell: cell);
    }
    return current == null ? null : log.call(current, cell: cell);
  },
);
```

### 5.2 Adding a step conditionally

```dart
final withOptionalAudit = Instruction<Cell, Pulse, Pulse>.chain(
  [normalize, validate, log],
  strategy: (pulse, {cell, user}) {
    var current = normalize.call(pulse, cell: cell);
    if (current == null) return null;
    current = validate.call(current, cell: cell);
    if (current == null) return null;

    final audit = auditOnly; // another Instruction
    current = audit.call(current, cell: cell);

    return log.call(current, cell: cell);
  },
);
```

### 5.3 Encapsulating business policy in `user`

Pass a typed policy object as the chain's `user` and read it in the
strategy — this is the canonical way to encapsulate business logic:

```dart
class OrderPolicy {
  final bool express;
  final bool premium;
  const OrderPolicy({this.express = false, this.premium = false});
}

final orchestrated = Instruction<Cell, Pulse, Pulse>.chain(
  [normalize, validate, tax, audit],
  user: const OrderPolicy(express: true),
  strategy: (pulse, {cell, user}) {
    final policy = user as OrderPolicy? ?? const OrderPolicy();
    var current = normalize.call(pulse, cell: cell);
    if (current == null) return null;
    current = validate.call(current, cell: cell);
    if (current == null) return null;
    current = tax.call(current, cell: cell);
    if (current == null) return null;
    if (!policy.express) {
      current = audit.call(current, cell: cell); // express skips the audit
    }
    return current;
  },
);
```

### 5.4 Strategy rules (non-obvious, load-bearing)

- **The strategy has no `future` parameter.** It is a synchronous
  orchestrator. Keep async work inside the individual stages it calls.
- **The strategy runs exactly once per pulse.** The framework contains a
  throwing strategy (pulse fails, chain returns `null`) and never re-runs it
  — side effects must not depend on retries.
- **`null` discipline is yours.** The default chain short-circuits for you;
  a custom strategy must check each stage's result itself.
- **You can skip the default loop entirely.** A strategy may ignore the
  `instructions` list and run completely different logic — the list is only
  passed so the strategy can address its members.

---

## 6. Instructions Inside a Receptor

### 6.1 `Receptor.instruction` — a single core stage

```dart
final receptor = Receptor.instruction(trim + validate);
final host = Cell(receptor: receptor);
```

### 6.2 `Receptor.pipeline` — the three-stage shape

```dart
final receptor = Receptor.pipeline(
  preProcess: normalize,   // runs first
  instruction: validate,   // the core stage
  postProcess: audit,      // runs last
);
```

Execution order is always **preProcess → instruction → postProcess**. The
pipeline also accepts a raw `reaction` closure, an `init` hook, and a lazy
`user` provider — use instructions for the stages, and keep `reaction` for
legacy one-off receivers.

### 6.3 A governed cell customised by its receptor

The same cell construction takes different receptors — this is how you
expand or reduce a cell's functionality without touching the cell:

```dart
Cell buildOrderCell({required bool express}) {
  final pipeline = express ? expressPipeline : standardPipeline;
  return Cell(
    receptor: Receptor.pipeline(
      preProcess: deserialize,
      instruction: pipeline,
      postProcess: persist,
    ),
  );
}
```

### 6.4 Post-processing the resumed async result

When the **core** instruction is a future instruction, the receptor runs
`postProcess` on the resumed result before broadcasting downstream (see the
worked example §8.5). This is the intended home for post-async steps.

---

## 7. Errors and `PulseObservation`

Instructions live inside the pulse-execution contract of `cell 3.0.0`.

### 7.1 A throwing instruction → exactly one `PulseError`

```dart
final boom = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  throw StateError('boom');
});

final observations = <PulseObservation>[];
final pulse = Pulse<int>.governed(
  payload: 1,
  onObservation: (p, o) => observations.add(o),
);

final host = Cell(receptor: Receptor.instruction(boom));
Cell.observe(source: host, effect: (Pulse p) {});

await host.async.apply<dynamic>((
  function: (Pulse p) => p,
  arguments: (
    positionalArguments: [pulse],
    namedArguments: <Symbol, Object?>{},
  ),
  compensation: null,
));

for (final o in observations) {
  // PulseProgress (the host cell picked the pulse up),
  // then PulseError — exactly one terminal, never a second.
  print(o.runtimeType);
}
```

The stage error is routed to the pulse's `PulseError`; the pulse is dropped.
Because the settlement that follows races the error, the terminal latch drops
the late `PulseComplete` to the ambient zone — exactly the
PulseObservation contract from `HowTo-Pulse.md`.

### 7.2 Returning `null` is not an error

A stage that returns `null` is a **filter**: the pulse is dropped and still
settles normally (`PulseComplete` for an observed pulse). Use `null` for
business rules, throw for unexpected failures.

| Outcome | Mechanism | Observation |
|---|---|---|
| Transform | return a `Pulse` | `PulseComplete` at settlement |
| Drop (business rule) | return `null` | `PulseComplete` (a normal drop) |
| Failure | throw | `PulseError`, pulse dropped |
| Async suspend | return `null` + later `future(...)` | terminal event after the resume |

---

## 8. Worked Example — The Order Processing Cell

A realistic end-to-end example: one domain, four instruction kinds, and
three receptors that expand or reduce the same Cell.

### 8.1 The domain and the stages

```dart
class Order {
  final String id;
  final String country;
  final int quantity;
  final double unitPrice;
  final String channel; // 'standard' | 'express'
  final bool premium;

  const Order(
    this.id, {
    required this.country,
    required this.quantity,
    required this.unitPrice,
    this.channel = 'standard',
    this.premium = false,
  });
}

// 1. BASIC — normalise the input.
final normalizeOrder = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final order = pulse.payload as Order;
  final cleaned = Order(
    order.id,
    country: order.country.toUpperCase(),
    quantity: order.quantity < 0 ? 0 : order.quantity,
    unitPrice: order.unitPrice,
    channel: order.channel,
    premium: order.premium,
  );
  return pulse.evolve(pulse: Pulse<Order>(cleaned));
});

// 2. BASIC — business rule as a filter (null drops the order).
final validateOrder = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final order = pulse.payload as Order;
  return order.quantity > 0 ? pulse : null;
});

// 3. BASIC — configurable via user: a tax-rate table.
final applyTax = Instruction<Cell, Pulse, Pulse>(
  (pulse, {cell, user}) {
    final order = pulse.payload as Order;
    final rates = user as Map<String, double>;
    final rate = rates[order.country] ?? 0.0;
    final taxed = Order(
      order.id,
      country: order.country,
      quantity: order.quantity,
      unitPrice: order.unitPrice * (1 + rate),
      channel: order.channel,
      premium: order.premium,
    );
    return pulse.evolve(pulse: Pulse<Order>(taxed));
  },
  user: <String, double>{'DE': 0.19, 'US': 0.0},
);

// 4. BASIC — an audit side effect (a step the express lane skips).
final auditOrder = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final order = pulse.payload as Order;
  auditLog.add('audit:${order.id}');
  return pulse;
});

// 5. BASIC — an extra step only the premium lane runs.
final fraudScore = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final order = pulse.payload as Order;
  final score = (order.unitPrice * order.quantity) > 1000 ? 0.8 : 0.1;
  print('fraud score for ${order.id}: $score');
  return pulse;
});

// 6. FUTURE — async inventory reservation, resumed with the token.
final reserveInventory = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    final order = pulse.payload as Order;
    inventoryApi.reserve(order.id, order.quantity).then((_) {
      future?.call(result: pulse, token: token); // resume downstream
    }).catchError((Object _) {
      future?.call(result: null, token: token); // out of stock: drop
    });
    return null;
  },
);

// 7. BASIC — the terminal receipt (runs as postProcess).
// The payload type changes (Order -> String), so this emits a FRESH pulse
// (a new root) instead of evolving the Order lineage.
final confirmOrder = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final order = pulse.payload as Order;
  final total = order.unitPrice * order.quantity;
  final receipt = 'confirmed:${order.id}:$total';
  return Pulse<String>(receipt, step: 'confirmed');
});
```

### 8.2 The standard lane — a default sequential chain

```dart
final standardPipeline = Instruction<Cell, Pulse, Pulse>.chain(
  [normalizeOrder, validateOrder, applyTax, auditOrder],
);

final standardCell = Cell(
  receptor: Receptor.pipeline(
    preProcess: Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) => pulse),
    instruction: standardPipeline,
    postProcess: confirmOrder,
  ),
);
```

### 8.3 The express lane — a strategy that skips steps

The express lane drops the audit stage for speed:

```dart
final expressPipeline = Instruction<Cell, Pulse, Pulse>.chain(
  [normalizeOrder, validateOrder, applyTax, auditOrder],
  user: const OrderPolicy(express: true),
  strategy: (pulse, {cell, user}) {
    final policy = user as OrderPolicy? ?? const OrderPolicy();
    var current = normalizeOrder.call(pulse, cell: cell);
    if (current == null) return null;
    current = validateOrder.call(current, cell: cell);
    if (current == null) return null;
    current = applyTax.call(current, cell: cell);
    if (current == null) return null;
    if (!policy.express) {
      current = auditOrder.call(current, cell: cell); // skipped for express
    }
    return current;
  },
);

final expressCell = Cell(
  receptor: Receptor.pipeline(
    instruction: expressPipeline,
    postProcess: confirmOrder,
  ),
);
```

### 8.4 The premium lane — a strategy that adds steps

Premium orders run an extra fraud-scoring stage before tax:

```dart
final premiumPipeline = Instruction<Cell, Pulse, Pulse>.chain(
  [normalizeOrder, validateOrder, fraudScore, applyTax, auditOrder],
  user: const OrderPolicy(premium: true),
  strategy: (pulse, {cell, user}) {
    final policy = user as OrderPolicy? ?? const OrderPolicy();
    var current = normalizeOrder.call(pulse, cell: cell);
    if (current == null) return null;
    current = validateOrder.call(current, cell: cell);
    if (current == null) return null;
    if (policy.premium) {
      current = fraudScore.call(current, cell: cell); // added for premium
      if (current == null) return null;
    }
    current = applyTax.call(current, cell: cell);
    if (current == null) return null;
    return auditOrder.call(current, cell: cell);
  },
);
```

### 8.5 The async lane — `Instruction.future` + `postProcess`

The reservation is asynchronous. The future stage is the last core stage;
`postProcess` turns the resumed pulse into the receipt **after** the
reservation completes:

```dart
final asyncPipeline = Instruction<Cell, Pulse, Pulse>.chain(
  [normalizeOrder, validateOrder, applyTax, reserveInventory],
);

final asyncCell = Cell(
  receptor: Receptor.pipeline(
    instruction: asyncPipeline,   // suspends at reserveInventory
    postProcess: confirmOrder,    // runs on the resumed result
  ),
);
```

### 8.6 One factory, three cells — expanding and reducing

All lanes come from one constructor — swapping the pipeline is the whole
customisation:

```dart
Cell buildOrderCell({
  required OrderPolicy policy,
  bool asyncReserve = false,
}) {
  final pipeline = policy.premium
      ? premiumPipeline
      : policy.express
          ? expressPipeline
          : standardPipeline;

  return Cell(
    receptor: Receptor.pipeline(
      preProcess: deserializeOrder,
      instruction: asyncReserve ? asyncPipeline : pipeline,
      postProcess: confirmOrder,
    ),
  );
}

final light = buildOrderCell(policy: const OrderPolicy(express: true));
final full = buildOrderCell(policy: const OrderPolicy(premium: true));
```

### 8.7 Driving the cells and observing execution

```dart
final cell = buildOrderCell(policy: const OrderPolicy(express: true));

final receipts = <Object?>[];
final sub = Cell.observe(source: cell, effect: (Pulse p) {
  receipts.add(p.payload);
});

final observations = <PulseObservation>[];
final order = Pulse<Order>.governed(
  payload: Order('o-1', country: 'de', quantity: 2, unitPrice: 25,
      channel: 'express'),
  onObservation: (p, o) => observations.add(o),
);

await cell.async.apply<dynamic>((
  function: (Pulse p) => p,
  arguments: (
    positionalArguments: [order],
    namedArguments: <Symbol, Object?>{},
  ),
  compensation: null,
));

print(receipts);      // ['confirmed:o-1:59.5']  (2 × 25, taxed 1.19 = 59.5 total)
print(observations.last is PulseComplete); // true

sub.stop();
```

---

## 9. Expanding and Reducing a Cell's Functionality

The recipes from the worked example, generalised:

| Goal | Recipe |
|---|---|
| Reduce: skip a step for a lane | Chain + `strategy` that conditionally omits the stage (§8.3). |
| Expand: add a step for a lane | Chain + `strategy` that conditionally inserts the stage (§8.4). |
| Reduce: drop a whole post-stage | Swap `postProcess` for `null` on the receptor. |
| Expand: add an async step | Append an `Instruction.future` stage (§8.5) or resume into `postProcess`. |
| Reorder a pipeline | A `strategy` invoking the stages in any order you choose. |
| Branch on payload | A `strategy` that routes to different stage subsets by `pulse.type` or payload. |
| Configure without code changes | Carry a policy object (or map) in the chain's `user` slot and read it in the strategy (§5.3). |
| Reuse one stage everywhere | Extract it once as an `Instruction` and reference it from multiple chains. |

The Cell itself never changes. **Receptors are pluggable; instructions are
the plugs.**

---

## 10. Common Patterns

### 10.1 Validation gate (filter)

```dart
final nonEmpty = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  final text = pulse.payload as String;
  return text.trim().isEmpty ? null : pulse;
});
```

### 10.2 Enrichment with lineage

```dart
final enrich = Instruction<Cell, Pulse, Pulse>((pulse, {cell, user}) {
  return pulse.evolve(step: 'enriched');
});
```

### 10.3 Rate-limited async fetch

```dart
final fetch = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    scheduleFetch(() {
      future?.call(result: pulse, token: token);
    });
    return null;
  },
);
```

### 10.4 Middleware chain with `+`

```dart
final middleware = authenticate + authorize + measure + persist;
```

### 10.5 Unit-testing a strategy

```dart
final result = expressPipeline.call(
  Pulse<Order>(Order('o-2', country: 'US', quantity: 1, unitPrice: 10)),
);
print(result?.payload); // Order without the audit side effect
```

### 10.6 Debugging a chain

Add a `tap` stage between any two stages:

```dart
final debug = Instruction<Cell, Pulse, Pulse>((p, {cell, user}) {
  print('after step: ${p.payload}');
  return p;
});
final traced = stageA + debug + stageB;
```

---

## 11. Anti-Patterns

❌ **Mutating captured state inside an instruction.** Instructions are
stateless by convention; carry configuration in `user`, write side effects
through pulses.

❌ **Awaiting inside a basic instruction.** A basic instruction must return
synchronously. Use `Instruction.future`.

❌ **Calling `future(...)` more than once.** The resume is one-shot; guard it.

❌ **Assuming sync stages after a future stage re-run on resume.** Put the
future stage last, or move post-async work to `postProcess` / the resume
callback.

❌ **Giving a `strategy` a `future:` parameter.** Strategies are synchronous
orchestrators — the signature has no continuation.

❌ **Re-running a throwing stage from a strategy's catch.** The framework
already contains the failure; re-running would double side effects.

❌ **Forgetting the `null` checks inside a custom strategy.** The default
chain short-circuits for you; a strategy must check every stage result.

❌ **Casting `pulse.payload` blindly.** `payload` is `dynamic`; a wrong cast
fails the pulse. Narrow early and deliberately.

❌ **Passing a raw closure where reuse matters.** If the logic appears in
two receptors, it belongs in an `Instruction`.

❌ **Expecting `PulseError` for a `null`-returning filter.** A dropped pulse
is a normal settlement; only a throw produces `PulseError`.

---

# Part II — AI Coding Agent Decision Tree

## 12. How to Use This Section

Procedural specification for AI prompt agents generating instruction code.

**Rules:** follow the decision tree first; do not read Part I first; follow
numbered steps in order. ✅ = post-condition, ⚠️ = failure mode, ❌ =
prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell 3.0.0`):**

```dart
Instruction<C, I, O>(
  O? Function(I pulse, {C? cell, dynamic user}) instruction, {
  dynamic user,
});

Instruction<C, I, O>.future(
  O? Function(
    I pulse, {
    C? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) instruction, {
  dynamic user,
});

Instruction<C, I, O>.chain(
  Iterable<Instruction> instructions, {
  dynamic user,
  O? Function(I pulse, {C? cell, dynamic user})? strategy,
});

// Composition and invocation
Instruction<C, I, O> operator +(covariant Instruction other);
O? call(I pulse, {C? cell, future, dynamic token});

// Receptor integration
Receptor.instruction(Instruction<C, Pulse, Pulse> instruction, {dynamic user});
Receptor.pipeline({
  Instruction? instruction,
  Instruction? preProcess,
  Instruction? postProcess,
  Pulse? Function(Pulse pulse, C host, {dynamic user})? reaction,
  void Function()? init,
  dynamic Function()? user,
});
```

---

## 13. Decision Tree

### Step 1 — Is the logic synchronous?

- **Yes** → **Procedure A** (§14).
- **No — needs a timer/network/database continuation** → **Procedure B**
  (§15).

### Step 2 — Is there more than one step?

- **Yes, fixed order** → **Procedure C** (§16).
- **Yes, and steps must be skipped/added/reordered by business rules** →
  **Procedure D** (§17).

### Step 3 — Where does the logic live?

- **Inside a Cell's receptor** → **Procedure E** (§18).
- **As a reusable custom instruction class** → **Procedure F** (§19).

### Step 4 — Verify

Run the checklist (§20) before returning code.

---

## 14. Procedure A: Write a Basic Instruction

**Purpose.** Encapsulate one synchronous transformation or filter.

### Steps

1. Choose the host cell type `C` (usually `Cell`).
2. Choose the input pulse type `I` and output pulse type `O` (usually
   `Pulse`; narrow them when payload types are fixed).
3. Extract the payload with an explicit cast; keep casts at the top.
4. Return a new `Pulse` (continue), the same `pulse` (pass-through), or
   `null` (drop).
5. Put configuration in `user:` — never in captured mutable state.

📋 Canonical template:

```dart
final myStep = Instruction<Cell, Pulse, Pulse>(
  (pulse, {cell, user}) {
    final config = user as MyConfig? ?? MyConfig.defaults;
    final value = pulse.payload as int;
    if (!config.enabled) return null; // filter
    return pulse.evolve(pulse: Pulse<int>(value * config.factor));
  },
  user: MyConfig.defaults,
);
```

✅ Post-conditions: returns `Pulse?`; reads configuration from `user`;
contains no `await`.

⚠️ Failure mode: an `async` closure does not fit this factory — the analyzer
rejects it; use Procedure B.

❌ Prohibitions: no awaiting, no calling `future(...)`, no mutable captured
state.

---

## 15. Procedure B: Write a Future Instruction

**Purpose.** Encapsulate one asynchronous step with explicit resumption.

### Steps

1. Return `null` synchronously from the instruction body.
2. When the async work completes, call
   `future?.call(result: …, token: token)` exactly once.
3. Pass the `token` you received through unchanged.
4. Resume with `null` to drop the pulse (timeout, out-of-stock).
5. Put any post-async transformation either inside the resume callback, in
   the pipeline's `postProcess`, or in a future stage placed **last**.

📋 Canonical template:

```dart
final myAsyncStep = Instruction<Cell, Pulse, Pulse>.future(
  (pulse, {cell, future, token, user}) {
    service.call(pulse.payload).then((value) {
      future?.call(result: Pulse<int>(value), token: token);
    }).catchError((Object error) {
      future?.call(result: null, token: token); // drop on failure
    });
    return null; // the signal suspends here
  },
);
```

✅ Post-conditions: exactly one `future(...)` call per execution; the
received `token` is passed back; the body returns `null`.

⚠️ Failure modes: double-resume corrupts the latch; a resume that never
fires strands the pulse; sync tail stages in the same chain do not re-run on
resume.

❌ Prohibitions: no synchronous return of a pulse from a future stage; no
fire-and-forget resume without error handling.

---

## 16. Procedure C: Compose a Chain

**Purpose.** Run several instructions in a fixed order.

### Steps

1. Build each stage with Procedure A/B.
2. Compose with `+` or `Instruction.chain([…])`.
3. Remember: `null` short-circuits; a throw fails the pulse and stops the
   chain.

📋 Canonical templates:

```dart
final fluent = stageA + stageB + stageC;

final explicit = Instruction<Cell, Pulse, Pulse>.chain([stageA, stageB, stageC]);
```

✅ Post-conditions: output of stage N is the input of stage N+1; a `null`
from any stage ends the chain.

⚠️ Failure mode: future stages in the middle of a chain resume to the outer
continuation — sync tails won't re-run; place future stages last or use
`postProcess`.

❌ Prohibitions: do not assume the chain catches your cast errors for
business logic — a throw is a pulse failure, not a filter.

---

## 17. Procedure D: Orchestrate with a Strategy

**Purpose.** Encapsulate business rules that skip, add, reorder, or branch
stages.

### Steps

1. List every stage the chain may run.
2. Define a policy type (or reuse `user`) carrying the business knobs.
3. Write the strategy with the signature
   `O? Function(I pulse, {C? cell, dynamic user})`.
4. Invoke stages explicitly with `stage.call(current, cell: cell)` and
   check every result for `null`.
5. Never declare a `future:` parameter on the strategy.

📋 Canonical template:

```dart
final pipeline = Instruction<Cell, Pulse, Pulse>.chain(
  [stepA, stepB, stepC],
  user: policy,
  strategy: (pulse, {cell, user}) {
    final config = user as MyPolicy;
    var current = stepA.call(pulse, cell: cell);
    if (current == null) return null;
    if (config.runB) {
      current = stepB.call(current, cell: cell); // added by policy
      if (current == null) return null;
    }
    return stepC.call(current, cell: cell);
  },
);
```

✅ Post-conditions: every invoked stage's result is null-checked; the
strategy is synchronous; it runs exactly once per pulse.

⚠️ Failure modes: a throwing strategy is contained and never re-run; a
strategy that ignores `user` cannot be configured; async orchestration does
not belong here.

❌ Prohibitions: no `future` parameter, no double-invoking a stage, no
swallowing `null` from a stage you meant to run.

---

## 18. Procedure E: Wire Instructions into a Receptor

**Purpose.** Install instruction logic as a Cell's reaction surface.

### Steps

1. Choose `Receptor.instruction(pipeline)` for a single core stage, or
   `Receptor.pipeline(preProcess:, instruction:, postProcess:)` for the
   three-stage shape.
2. Order the stages: normalise → decide → react.
3. Use `postProcess` for steps that must also run on the **resumed** result
   of an async core instruction.
4. Construct the `Cell(receptor: …)` and observe it with `Cell.observe`.

📋 Canonical template:

```dart
final receptor = Receptor.pipeline(
  preProcess: deserialize,
  instruction: businessPipeline,
  postProcess: confirm,
);
final cell = Cell(receptor: receptor);
```

✅ Post-conditions: execution order is preProcess → instruction →
postProcess; the receptor returns `Pulse?`.

⚠️ Failure mode: `preProcess` runs even when the core drops the pulse — keep
it side-effect-light.

❌ Prohibitions: do not mix a `reaction` closure with instruction stages
unless the reaction is the explicit fallback contract.

---

## 19. Procedure F: Subclass `InstructionBase`

**Purpose.** Ship a reusable, named instruction class (framework extension
style).

### Steps

1. Extend `InstructionBase<C, I, O>`.
2. Pass your function (and optional `user`) to the super constructor.
3. For async classes, use the `InstructionBase.future` constructor.
4. Implement `operator +` by delegating to `Instruction.chain`.

📋 Canonical template:

```dart
final class MultiplyBy extends InstructionBase<Cell, Pulse, Pulse> {
  MultiplyBy(int factor)
      : super(
          (pulse, {cell, user}) {
            final value = pulse.payload as int;
            return pulse.evolve(pulse: Pulse<int>(value * factor));
          },
          user: factor,
        );
}
```

*Simpler and preferred:* a typed factory function returning
`Instruction.chain([...], strategy: …)` — reserve `InstructionBase` for
classes that must override internal behaviour.

✅ Post-condition: `is Instruction<C, I, O>` is `true`; the class is usable
in chains and receptors.

⚠️ Failure mode: overriding `call` without the safety boundary loses error
containment — the base implementation routes throws to `PulseError`.

❌ Prohibition: do not subclass just to hold mutable state — use `user`.

---

## 20. Verification Checklist for AI Agents

### Factories

✅ The correct factory is used: basic for sync, `future` for async, `chain`
for sequences, `chain(strategy:)` for orchestration.
✅ `user:` carries configuration; no captured mutable state.

### Futures

✅ The stage returns `null` synchronously.
✅ Exactly one `future(...)` call per execution, with the received `token`
passed back.
✅ Failure paths resume with `null` (drop) rather than never resuming.
✅ Future stages sit at the end of chains, or post-async work lives in
`postProcess` / the resume callback.

### Chains and strategies

✅ `null` short-circuits; every custom strategy null-checks each stage.
✅ A strategy has no `future:` parameter and runs once per pulse.
✅ Throws are left to the framework's containment — no manual re-runs.

### Receptors

✅ Stage order is preProcess → instruction → postProcess.
✅ The cell is observed via `Cell.observe`, and pulse execution is observed
via `onObservation` when terminal events matter.
✅ A `null`-returning filter is not confused with a failure (PulseError).

### Correctness

✅ The generated code compiles under `dart analyze`.
✅ Snippets were validated against the live signatures above.
✅ Any ambiguity was resolved with the user.

---

## 21. References

| Document | Purpose |
|---|---|
| [`README.md`](README.md) | Package overview. |
| [`HowTo-Receptor.md`](HowTo-Receptor.md) | The receptor side of the pipeline. |
| [`HowTo-Pulse.md`](HowTo-Pulse.md) | The signal instructions transform, including `PulseObservation`. |
| [`HowTo-Synapses.md`](HowTo-Synapses.md) | The egress half — what happens to instruction output. |
| [`HowTo-Cell.apply.md`](HowTo-Cell.apply.md) | Driving cells with commands. |
| [`lib/src/instruction.dart`](../lib/src/instruction.dart) | The `Instruction` interface and `InstructionChain`. |
| [`lib/src/internal/instruction.dart`](../lib/src/internal/instruction.dart) | `InstructionBase` and the execution engine. |
| [`example/instruction_pipeline_walkthrough.dart`](../example/instruction_pipeline_walkthrough.dart) | Executable pipeline walkthrough. |
| [`packages/cell_flow/guide`](../../cell_flow/guide) | The operator package built on these factories. |

---

*If a guide and the source disagree, the source is current.*
