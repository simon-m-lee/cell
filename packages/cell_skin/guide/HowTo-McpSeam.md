# HowTo-McpSeam

**The honest MCP seam — tool specs, naming, and the adapter contract.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

cell_skin deliberately does **not** speak the MCP transport. It ships
an honest seam: `mcpToolSpecs(manifest)` translates the tool catalogue
into neutral, transport-agnostic specs, and `McpAdapter` is the
lifecycle contract your SDK adapter implements.

- **Part I — Human Guide.** Tool specs, naming, unknown-tool handling,
  the adapter lifecycle.
- **Part II — AI Coding Agent Decision Tree.** Live signatures,
  procedures, checklist.

---

# Part I — Human Guide

## When to use

- Wiring the skin's tools into an MCP SDK (`dart_mcp`, `mcp_dart`, or
  a custom host).
- Keeping `tools/list` output in sync with the binding table for free.

## When not to use

- Expecting `cell_skin` to serve MCP over stdio/SSE itself — it does
  not; that is the SDK adapter's job.

## Tool specs

```dart
import 'package:cell_skin/cell_skin.dart';

final specs = mcpToolSpecs(membrane.manifest);
for (final spec in specs) {
  print('${spec.name}  (${spec.dottedName}): ${spec.description}');
}
```

Each `McpToolSpec` maps 1:1 onto an SDK's tool descriptor:

```dart
final tool = Tool(
  name: spec.name,                 // the escaped MCP name — register this
  description: spec.description,   // function.description ?? cell description
  inputSchema: spec.inputSchema.toJson(), // explicit hint → observed → {}
);
```

Register `spec.name` **once**. `spec.dottedName` travels as metadata
(`toJson()` includes it) — do not register it as a second tool, or the
model sees two tools for one binding.

## Naming

`spec.name` is the escaped wire name: every character outside
`[A-Za-z0-9_-]` becomes `_`. `home.living.thermostat` + `setTarget`
becomes `home_living_thermostat_setTarget`; `home/living room` +
`set target` becomes `home_living_room_set_target`. Underscores are
never collapsed, nothing is prefixed or truncated.

`spec.dottedName` is the raw binding name
(`home.living.thermostat.setTarget`). `resolveMcpToolCall(manifest,
toolName)` accepts **both** forms and returns the `cellId` +
`functionName` pair; any other string — including `''` — returns
`null`, and an unknown name never throws. A hidden binding is not a
spec and resolves to `null`.

The name table is collision-checked: two bindings whose `name` or
`dottedName` aliases collide (`a.b` + `c` vs `a` + `b.c`; `set.target`
vs `set target`) throw `StateError` at catalogue build, naming both
bindings. A name longer than 64 characters also throws — strict MCP
hosts drop longer names, and truncating would hide a collision.

## Unknown tool calls

When `resolveMcpToolCall` returns `null`, the SDK adapter returns a
**tool result** — not a JSON-RPC error — and does not call
`membrane.request`:

```dart
final call = resolveMcpToolCall(membrane.manifest, toolName);
if (call == null) {
  return mcpUnknownToolResult();
  // {isError: true, content: [{type: 'text', text: 'unknown_tool'}]}
}
```

The text is the code only; the caller's string is never echoed.

## The adapter lifecycle

```dart
final class MyMcpServer implements McpAdapter {
  final SkinMembrane membrane;
  MyMcpServer(this.membrane);

  @override
  Future<void> start() async {
    // 1. Register tools from mcpToolSpecs(membrane.manifest).
    final specs = mcpToolSpecs(membrane.manifest);
    for (final spec in specs) {
      sdk.registerTool(Tool(
        name: spec.name,
        description: spec.description,
        inputSchema: spec.inputSchema.toJson(),
      ));
    }

    // 2. Subscribe outbound traffic as notifications.
    _sub = membrane.responses.listen((pulse) {
      switch (pulse.payload) {
        case WireStateChange change:
          sdk.notify('state_changed', {'cellId': change.cellId});
        case WireLedgerEntry entry:
          sdk.notify('ledger_entry', {'seq': entry.entry.seq});
        default:
          break;
      }
    });

    // 3. Start the SDK transport (stdio/SSE).
    await sdk.start();
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    await sdk.close();
  }

  StreamSubscription<Pulse<WireMessage>>? _sub;
}
```

Inbound MCP tool calls become `WireRequest`s (one per resolved
`<cellId>.<functionName>`); outbound state changes and ledger entries
become MCP notifications. Egress `WireStateChange` pulses are the
natural notification payload — observations, never replies. Resource
URIs stay `cell://graph/<cellId>` with the raw id, dots included —
those are not tool names.

## A real-life call dispatch

```dart
Future<ToolResult> handleToolCall(String toolName,
    Map<String, Object?> arguments) async {
  final call = resolveMcpToolCall(membrane.manifest, toolName);
  if (call == null) return mcpUnknownToolResult();

  final message = await membrane.request(
    WireRequest(
      cellId: call.cellId,
      function: call.functionName,
      named: arguments, // or positional for index-keyed tools
      correlationId: sdk.nextCorrelationId(),
    ),
    type: SkinPulseTypes.mcpToolsCall,
    timeout: const Duration(seconds: 30),
  );

  return switch (message) {
    WireResponse response => ToolResult(content: [
        ToolText(jsonEncode(response.outcomeJson?.toJson())),
      ]),
    WireError error => ToolResult(
        isError: true,
        content: [ToolText('${error.code}: ${error.message}')],
      ),
    _ => ToolResult(isError: true, content: const [ToolText('transport_error')]),
  };
}
```

## Common patterns

- **Generate the tool list from `mcpToolSpecs` at every start.** The
  manifest is sealed, so the catalogue cannot drift from the binding
  table.
- **Map `WireError` to an errored tool result** — the model sees a
  stable code, not a JSON-RPC failure.
- **Notify on egress, reply on requests.** The same split as the wire:
  notifications for observations, responses for commands.

## Anti-patterns

❌ **Registering `dottedName` as a second tool.**
❌ **Echoing the caller's unknown tool string** — the result text is
`unknown_tool`, full stop.
❌ **Serving MCP from `RestAdapter`** — different transport, different
  seam.
❌ **Renaming tools locally** — the escaped name is the contract (see
  `HowTo-WireStability.md`).

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Follow the decision tree first. ✅ = post-condition, ⚠️ = failure mode,
❌ = prohibition, 📋 = canonical template.

**Live signatures (pinned at `cell_skin: 1.1.1`):**

```dart
List<McpToolSpec> mcpToolSpecs(SkinManifest manifest);
List<McpResourceSpec> mcpResourceSpecs(SkinManifest manifest);
McpToolCall? resolveMcpToolCall(SkinManifest manifest, String toolName);
mcpUnknownToolResult() → the canonical unknown-tool result;

final class McpToolCall {
  final String cellId;
  final String functionName;
  final String name;
  final String dottedName;
}

final class McpToolSpec {
  final String name;       // escaped, ≤ 64 chars
  final String dottedName; // raw <cellId>.<functionName>
  final String cellId;
  final String functionName;
  final String? description;
  final JsonSchema inputSchema;
  Map<String, Object?> toJson();
}

abstract interface class McpAdapter {
  Future<void> start();
  Future<void> close();
}
```

## Decision tree

1. **Host needs the tool list?** → `mcpToolSpecs(membrane.manifest)`.
2. **A tool call arrived?** → `resolveMcpToolCall(...)`; `null` →
   `mcpUnknownToolResult()`.
3. **Resource catalogue?** → `mcpResourceSpecs(...)`; URIs are
   `cell://graph/<cellId>`.
4. **Adapter class?** → implement `McpAdapter` with start/close.

## Procedure A: Register tools

📋 Template:

```dart
for (final spec in mcpToolSpecs(membrane.manifest)) {
  sdk.registerTool(Tool(
    name: spec.name,
    description: spec.description,
    inputSchema: spec.inputSchema.toJson(),
  ));
}
```

✅ Post-condition: the registered set is the sealed manifest, escaped
per the frozen rule, collision-checked.

⚠️ Failure modes: alias collisions throw `StateError` at catalogue
build (the message names both bindings); names over 64 characters
throw.

## Procedure B: Dispatch a call

📋 Template:

```dart
final call = resolveMcpToolCall(membrane.manifest, toolName);
if (call == null) return mcpUnknownToolResult();
final message = await membrane.request(
  WireRequest(
    cellId: call.cellId,
    function: call.functionName,
    named: arguments,
    correlationId: sdk.nextCorrelationId(),
  ),
  type: SkinPulseTypes.mcpToolsCall,
);
```

✅ Post-condition: a resolved call maps to exactly one binding; the
membrane routes it through the shared pipeline.

❌ Prohibitions: no JSON-RPC errors for unknown tools; no echoing the
caller's string.

## Verification checklist

✅ Tool list regenerated from the manifest at start.
✅ `spec.name` registered once; `dottedName` kept as metadata.
✅ Unknown tools return the canonical tool result.
✅ Egress and ledger lanes are notifications, not replies.
✅ The adapter implements `start()` / `close()` and releases
subscriptions.
✅ Code compiles under `dart analyze`.

## See also

- `HowTo-Bindings.md` — descriptions and schemas that feed the specs.
- `HowTo-WireMessages.md` — the messages an SDK adapter maps.
- `FEATURES-Skin.md` §11.
