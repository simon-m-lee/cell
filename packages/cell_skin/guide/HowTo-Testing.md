# HowTo-Testing

**The contract-first suite — fixtures, receipts, REST, replay.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

The suite is contract-first: wire round-trips, the two code-review
regression suites, cursor semantics, egress receipt pairing, REST
conformance over real sockets, SSE cleanup, idempotent retry, and one
in-process acceptance test that replays membrane-driven applies into a
fresh graph with zero divergences.

- **Part I — Human Guide.** The fixture, what each suite locks in,
  testing egress receipts, REST over real sockets, the replay
  acceptance test, keeping generated files fresh.
- **Part II — AI Coding Agent Decision Tree.** Procedures and a
  checklist for AI agents writing new skin tests.

---

# Part I — Human Guide

## The fixture

`test/skin_fixture.dart` builds the whole stack — graph, ledger,
binding table, membrane, client — in one call:

```dart
final f = await SkinFixture.build(
  whitelist: SkinWhitelist({
    'home.living.thermostat': {'setTarget'},
  }),
  extraBindings: (targets) => [
    SkinBinding(
      cellId: 'home.living.thermostat',
      functionName: 'countOnce',
      target: targets.thermostat.cell,
      function: () { calls++; return true; },
    ),
  ],
  onPolicyWarning: warnings.add,
);

final cell = SkinClient.open(membrane: f.membrane);
final outcome = await f.run(() =>
    cell.invoke('home.living.thermostat', 'setTarget', positional: [21]));
await f.settle(); // let the router and ledger tail drain
```

`f.client` is a `SkinClient` over `f.membrane` (the fixture builds it
with `SkinClient.open`).

`f.run` (the graph's `graph.run`) is the right wrapper for **in-process
multi-apply tests**: several applies share one ledger scope, and the
router will not open a second one. **REST ledger tests must not wrap the
HTTP handler in `f.run`** — that would pass for the wrong reason. With a
bound ledger the router opens the scope around each target apply itself,
which is exactly what those tests assert (`test/ledger_scope_test.dart`).

Remember: the binding table **seals at open** — custom bindings must
be registered through `extraBindings`, never after `build()` returns.

## What each suite locks in

| File | Contract |
| :--- | :--- |
| `wire_message_test.dart` | Wire taxonomy, JSON round-trips, `FormatException` on malformed input. |
| `wire_schema_test.dart` | Widening schema rules (type-only, required intersection, number union, all-element arrays). |
| `binding_table_test.dart` | Duplicate rejection, sealing. |
| `egress_cell_test.dart` | **The receipt contract**: ledgered changes pair with their own receipt; unledgered ones are `pendingReceipt`. |
| `cursor_test.dart` | missing / ahead / stale / fresh cursors. |
| `code_review_test.dart`, `code_review_grok_test.dart` | The findings of both external reviews, as regressions. |
| `rest_conformance_test.dart` | Real-socket REST: auth, methods, content-type, origin, bodies, error statuses. |
| `replay_integration_test.dart` | Membrane-driven applies replay into a fresh graph — zero divergences. |
| `api_chooser_up_to_date_test.dart` | The generated AI decision matrix cannot drift. |
| `skin_client_cell/*.dart` | The cell-shaped client: construction and identity, the nucleus walk, dispatcher broadcast discipline, the apply gateway, deputies, the read-only view, transactions, lifecycle, `RemoteClient`, the compositions, and the cross-layer audit. |

## Testing egress receipts

The H1 pattern — never borrow an earlier receipt:

```dart
final changes = <WireStateChange>[];
final subscription = f.membrane.responses.listen((pulse) {
  if (pulse.payload is WireStateChange) {
    changes.add(pulse.payload as WireStateChange);
  }
});
final cell = SkinClient.open(membrane: f.membrane);
await f.run(() => cell.invoke(
    'home.living.thermostat', 'setTarget', positional: [20]));
await f.settle();
await f.run(() => cell.invoke(
    'home.living.thermostat', 'setTarget', positional: [21]));
await f.settle();

expect(changes.last.receipt!.id,
    isNot(changes[changes.length - 2].receipt!.id));
```

## Testing REST over real sockets

```dart
final adapter = await RestAdapter.bind(
  membrane: f.membrane,
  auth: const AllowAllSkinAuth(),
  keepAliveInterval: const Duration(milliseconds: 50), // fast SSE cleanup
);
final http = HttpClient();
final request = await http.postUrl(
    Uri.parse('http://127.0.0.1:${adapter.port}/skin/apply'));
request.headers.contentType = ContentType.json;
request.write(jsonEncode({...}));
final response = await request.close();
// assert status codes and bodies; http.close(force: true) to drop SSE
```

The SSE test asserts a live frame arrives and
`adapter.activeSubscriptions` returns to 0 after the client drops.

## The replay acceptance test

The strongest test in the suite: run commands through the membrane,
then replay the ledger into a fresh graph and assert **zero
divergences**. That is the whole point of the framework — the skin
must not break it.

## A new test in six lines

```dart
test('setTarget pairs its receipt with its own row', () async {
  final f = await SkinFixture.build();
  final changes = <WireStateChange>[];
  final sub = f.membrane.responses.listen((pulse) {
    if (pulse.payload is WireStateChange) {
      changes.add(pulse.payload as WireStateChange);
    }
  });
  await f.run(() => f.client
      .invoke('home.living.thermostat', 'setTarget', positional: [21]));
  await f.settle();
  await sub.cancel();
  expect(changes.single.receipt, isNotNull);
  expect(changes.single.pendingReceipt, isFalse);
});
```

## Keeping the generated files fresh

```bash
python tool/generate_test_verification.py --run-tests  # TEST_VERIFICATION.md
dart run tool/generate_api_chooser.dart                # lib/doc/api_chooser.dart + skill matrix
```

## Common patterns

- **Start from `SkinFixture.build`.** It encodes the sealing order and
  the ledger scope rules the tests exist to verify.
- **Always `f.settle()` after an apply.** The router and ledger tail
  are async; assertions before the drain are racy.
- **Real sockets for REST.** The conformance suite never mocks the HTTP
  layer — host, origin, content-type, and CORS behave differently on
  real sockets.

## Anti-patterns

❌ **Registering custom bindings after `build()`.** The table is sealed.
❌ **Wrapping the REST handler in `f.run`.** That passes for the wrong
reason.
❌ **Borrowing the previous change's receipt.** Each change pairs with
its own entry.
❌ **Asserting on the responses stream without `settle()`.**

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

## Decision tree

1. **New unit test for a wire/binding/egress contract?** →
   Procedure A (fixture-based).
2. **New REST behaviour?** → Procedure B (real sockets, no `f.run`).
3. **New acceptance test?** → Procedure C (replay with zero
   divergences).
4. **Changed a doc-comment or binding?** → regenerate the generated
   files and run the pin tests.

## Procedure A: Fixture-based unit test

1. Build the fixture; add custom bindings via `extraBindings` only.
2. Open the client from `f.membrane`.
3. Wrap applies in `f.run`, drain with `f.settle()`.
4. Assert on the exact contract (receipt pairing, cursor codes, egress
   payloads).

📋 Template:

```dart
test('<contract>', () async {
  final f = await SkinFixture.build();
  final outcome = await f.run(() => f.client.invoke(
      'home.living.thermostat', 'setTarget', positional: [21]));
  await f.settle();
  expect(outcome, isA<ApplyAccepted>());
});
```

✅ Post-condition: the assertion pins one contract row from the table
above.

⚠️ Failure modes: binding registered post-build throws; missing
`settle()` races the ledger tail.

## Procedure B: REST conformance

1. `RestAdapter.bind` with the auth under test.
2. Drive `dart:io` `HttpClient` against `adapter.port`.
3. Never wrap the handler in `f.run` — the router opens the ledger
   scope itself; that is the assertion.

📋 Template:

```dart
final adapter = await RestAdapter.bind(membrane: f.membrane, auth: auth);
final http = HttpClient();
final req = await http.postUrl(
    Uri.parse('http://127.0.0.1:${adapter.port}/skin/apply'));
req.headers.contentType = ContentType.json;
req.write(jsonEncode(body));
final res = await req.close();
expect(res.statusCode, <expected>);
http.close(force: true);
```

✅ Post-conditions: real socket; status and body asserted; SSE cleanup
verified via `adapter.activeSubscriptions`.

## Procedure C: Replay acceptance

1. Apply a scripted sequence through the membrane (or the fixture's
   scripted client).
2. Replay the ledger into a fresh graph.
3. Assert zero divergences.

✅ Post-condition: the replay result records `0` divergences — the
skin must not break the framework's core promise.

## Verification checklist

✅ The fixture is the only place that assembles the stack in tests.
✅ Every async apply is followed by `f.settle()`.
✅ REST tests use real sockets and never `f.run` around the handler.
✅ Egress assertions check the receipt is the entry's own.
✅ Generated files regenerated after doc edits
  (`TEST_VERIFICATION.md`, `api_chooser.dart`, skill matrix).
✅ Full suite green under `dart test`.

## See also

- `TEST_VERIFICATION.md` — the generated inventory.
- `HowTo-Start.md` — the five-minute path the fixture reproduces.
- `DEMO_GUIDE.md` — the living demo's own widget tests
  (`example/test/`).
