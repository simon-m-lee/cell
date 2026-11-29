# Wire Format v1.0.0 (Normative)

Version-pinned specification of the `TissueNucleus` JSON wire produced by
`encodeTissueNucleus` / `TissueXxxJson.toJson` and accepted by
`decodeTissueNucleus` / `TissueXxx.fromJson`. A future wire version gets a
new document (`wire_format_v1.1.0.md`); this file is never modified.

## Top-level structure

| Key | Type | Optional | Notes |
|---|---|---|---|
| `__nucleus__` | String | no | Exactly `"1.0.0"` (M7: the only accepted version) |
| `kind` | String | no | One of the enum tags below |
| `config` | Object | no | `container`, `capacity`, `synapses` |
| `elements` | any | yes | Shape-specific; missing means empty for List/Set/Map/Queue and `null` for Value |
| `governance` | Object | no | `testRule`, `context`, `bind` |
| `user` | any | yes | JSON-shaped user value |
| `__skipped__` | Array<String> | yes | Sorted field names substituted by a lenient encode |
| `__decode_skipped__` | Array<Object> | yes | `{field: String, reason: "unresolved_reference"}` — provenance from a prior lenient decode (S7); wire-additive |

Unknown top-level keys are ignored by the decoder (forward tolerance).

## Enum tags

- `kind` ∈ `{list, set, map, queue, value}`
- `config.container` ∈ `{growableTrue, growableFalse, set, identitySet,
  map, identityMap, queue, value, finalValue}`
- `config.capacity` ∈ `null` (non-queue kinds) or `int ≥ -1` (queue;
  `-1` = unlimited, M5 rejects anything smaller)
- `config.synapses` ∈ `{enabled, disabled}` (S6: closed enum)
- `governance.testRule.tag` ∈ `{allowAll, readOnly, registered:<key>}`

## `elements` per kind

- `list`/`set`/`queue`: array of element encodings; cells encode as
  `{"__cell__": "<Cell.id>"}`.
- `map`: object with string keys (each value element-encoded), **or** an
  array of `[key, value]` pairs when any key is non-string.
- `value`: a single element encoding.

## `governance`

- `testRule`: `{"tag": <String>}` — a `registered:` tag resolves through
  the caller's resolver or the in-process registry (full-tag convention,
  S1).
- `context`: `{"__system__": true}` for `Context.system`, a
  `PulseContextCodec` payload (carries `lineage`) for `PulseContext`, or
  `{"__context__": {<dimension name>: <JSON value>}}` for custom
  contexts.
- `bind`: a `Cell.id` string, or `null`.

## `user` and records

The nucleus `user` slot is a positional record on the live object; it is
encoded with the same scalar encoder as elements and contexts:

- Positional records (arity 1–3) encode as JSON arrays and decode as
  `List<dynamic>` — the record shape is **not** preserved (S2 documented
  limitation). Use explicit-keyed maps when shape matters.
- A decoded nucleus's `user` is wrapped as
  `(value, {"__nucleus_skip__": true, "wire": [...], "decode": [...]})`
  (M18 marker; the marker-less shape with List-valued `wire`/`decode` is
  still accepted for one minor version).

## Error surface

- Encode failures: `TissueNucleusNotSerializable(field, nucleus)` — fields
  `{receptor, testRule, policy, elements, container, context, bind,
  user}`; lenient mode substitutes a fail-closed default and records the
  field in `__skipped__`.
- Decode failures: `TissueNucleusDecodeError(message, {cause, field})` —
  the **only** exception type the decoder raises (S4/S10); structural
  corruption throws in both strict and lenient modes.
- Traversal: cycles (S3) and nesting beyond `maxDepth` (default 1000,
  S3b/S3c) fail cleanly; shared-but-acyclic references are allowed.
