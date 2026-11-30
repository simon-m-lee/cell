# HowTo-WireStability

**The frozen wire contract — what may change, and what never does.**
*A guide for human developers and AI prompt agents*

> Verified against `cell_skin 1.1.0` on `cell 3.0.0`.

---

## Abstract

This page is the wire contract. `test/goldens/wire/` is its machine
twin: the golden test fails when an encoded body gains or loses a key,
and the error directory and `skinErrorStatus` must name the same codes
and statuses. Read this page before extending any wire shape.

- **Part I — Human Guide.** The frozen surfaces, the error table, and
  what a real-life migration may and may not do.
- **Part II — AI Coding Agent Decision Tree.** Rules for AI agents that
  must add wire fields, codes, or schemas without breaking peers.

---

# Part I — Human Guide

## Frozen at 1.0

| Surface | Rule |
|---|---|
| Wire version | Every encoded body carries `wire: "1"`. Any other value is `bad_json`. A missing field decodes as version 1, so a 0.2 peer still parses. 1.0 servers always send the field. |
| Error table | Code, HTTP status, and whether a receipt exists. New codes may be added. Old codes do not move. |
| Idempotency fingerprint | Canonical JSON of `cellId`, `function`, `positional`, `named`, `lastSeenSeq`. A 1.x server replays a 1.0 record. |
| MCP escape | `[^A-Za-z0-9_-]` becomes `_`, no collapsing, length at most 64. |
| SSE | `id` is the decimal seq. Query `since` is inclusive. `Last-Event-ID` is exclusive and used only when `since` is absent. Chunked framing stays on. |
| Required constructor parameters | New parameters are optional and default to v0.2 behavior. |

## The error table

| Code | HTTP | Receipt |
|---|---|---|
| `unknown_tool` | 404 | no |
| `bad_arguments` | 422 | no |
| `cursor_required` | 428 | no |
| `conflict` | 409 | no |
| `idempotency_conflict` | 409 | no |
| `forbidden` | 403 | no |
| `queue_timeout` | 504 | no |
| `outcome_unknown` | 504 | no |
| `queue_full` | 429 | no |
| `verify_failed` | 500 | no |
| `host_not_allowed` | 403 | no |
| `origin_not_allowed` | 403 | no |
| `transport_error` | 500 | no |

Every row means "no receipt exists": these are pre-apply or
adapter-local codes, never `WireResponse`s.

Unknown JSON fields are ignored. An unknown `kind` is
`transport_error`.

The adapter-local parser codes are deliberately **not** in the table —
they are REST projection errors, not wire errors: `bad_json`,
`content_type_required`, `body_too_large`, `missing_body`,
`bad_correlation_id`, `missing_cellId`, `missing_function`,
`invalid_positional`, `invalid_lastSeenSeq`, `missing_cell`,
`unexpected_response`, `no_ledger`.

REST command envelopes (`POST /skin/apply` bodies and REST error
bodies) are projections, not wire messages: they do not gain `wire`.
SSE `data` lines are wire messages and do.

## What "frozen" means in practice

A real-life contract decision, worked through:

```dart
// ✓ ALLOWED — additive, optional, defaults to v0.2 behaviour:
const WireRequest(/* ..., */ DateTime? deadline); // new optional field

// ✓ ALLOWED — a brand-new error code joins the table:
WireError(correlationId: 'srv-1', code: 'new_code', message: '...');

// ✗ FORBIDDEN — old codes never move:
//   'conflict' must stay 409, 'bad_arguments' must stay 422.

// ✗ FORBIDDEN — a required parameter on an existing constructor:
//   WireRequest(/* ..., */ required String newField);
```

The rule of thumb: **peers you cannot redeploy must keep decoding you.**
Anything that would make an old decoder misbehave is a break; anything
an old decoder can ignore is an addition.

## The golden test

```dart
// test/goldens/wire/* — every encoded body is pinned key-for-key.
final body = request.toJson();
expect(body, goldenFor('wire_request.json')); // key drift fails here
```

When a commit changes `test/goldens/wire/`, it must also change this
guide in the same commit — and after an rc tag, such a commit means the
release is not 1.0.

## Common patterns

- **Read the table before naming an error.** The code list is the
  contract; pick the existing code that matches the failure.
- **Add fields optionally, never required.** `deadline` on
  `WireRequest` is the model: absent on old peers, meaningful on new.
- **Keep SSE `id:` decimal and monotonic** — EventSource reconnect logic
  depends on the cursor semantics (`since` inclusive, `Last-Event-ID`
  exclusive).

## Anti-patterns

❌ **Renumbering an error code's HTTP status.** Clients branch on it.
❌ **Removing or renaming a JSON key.** The goldens fail, and so do old
peers.
❌ **Adding `wire` to REST envelope bodies.** Envelopes are projections;
only SSE `data` lines are wire messages.
❌ **Silently changing the fingerprint canonical form.** Idempotency
replay across server versions depends on it.

---

# Part II — AI Coding Agent Decision Tree

## How to use this section

Rules for AI prompt agents that change wire shapes. ✅ =
post-condition, ⚠️ = failure mode, ❌ = prohibition.

**Live signatures (pinned at `cell_skin: 1.1.1`):**

```dart
const String skinWireVersion = '1';
const WireRequest({required String cellId, required String function,
  Map<String, Object?>? positional, Map<String, Object?>? named,
  required String correlationId, String? clientCorrelationId,
  int? lastSeenSeq, DateTime? deadline}); // new params: optional only
```

## Decision tree

1. **Adding a wire field?** Make it optional with a v0.2-compatible
   default; update goldens **and this guide** in the same commit.
2. **Adding an error code?** Append to the table; never move an
   existing code or status.
3. **Changing the fingerprint?** Stop — the canonical JSON of
   `cellId/function/positional/named/lastSeenSeq` is frozen.
4. **Changing SSE cursors?** Stop — `since` inclusive,
   `Last-Event-ID` exclusive, `id` decimal.
5. **Changing MCP escaping?** Stop — the escape function and the 64
   character bound are frozen.

## Procedure A: Add a wire field safely

1. Add the field as optional with the v0.2 default.
2. Extend `toJson` (old peers ignore unknown keys) and `fromJson`
   (missing field → default).
3. Regenerate the golden fixtures; update this guide in the same commit.

✅ Post-condition: an old decoder still parses the new body; the golden
suite passes; this guide and `test/goldens/wire/` changed together.

⚠️ Failure mode: a required field breaks old `fromJson` call sites;
a renamed key is a silent data break, not a compile break.

❌ Prohibitions: no required constructor parameters on existing
messages; no status renumbering; no fingerprint edits.

## Verification checklist

✅ New fields are optional and default to v0.2 behaviour.
✅ The error table's existing rows are byte-identical.
✅ Golden tests regenerated and green.
✅ This guide updated in the same commit as any golden change.
✅ `dart analyze` clean; `dart test test/goldens` green.
✅ No REST envelope body gained a `wire` field.

## See also

- `HowTo-WireMessages.md` — the vocabulary this contract pins.
- `HowTo-Migrate-0.2.md` — the historical break list.
- `test/goldens/wire/` — the machine twin of this page.
