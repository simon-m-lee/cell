# Upgrading cell_tissue (Serialization Hardening)

Migration guide for the Phase 0–6 serialization work, grouped by kind of
change. Entries reference the wire version `1.0.0` throughout — no wire
version bump happened in this cycle.

## Breaking

### Strict-mode context throw (C1)
`encodeTissueNucleus` now throws
`TissueNucleusNotSerializable('context', ...)` when a context dimension is
not JSON-encodable. **Before:** the dimension was silently dropped.
**Action:** pass `lenient: true` to substitute `Context.system` (the
field is recorded in `__skipped__`), or make the dimension encodable.

### Sentinel semantics (C3)
`nucleusNullContainer` now resets to the framework default container for
the wire kind (previously it behaved like `null`). `nucleusNullElements`
is honored by List/Set/Queue `fromJson` factories.
**Action:** audit override sites that relied on the old `null` behavior.

### Type errors → `TissueNucleusDecodeError` (S4/S10)
Every decoder failure — malformed shapes, mismatched `E`, non-string map
keys — now raises `TissueNucleusDecodeError`; `TypeError` is never
leaked. `decodeTissueNucleus<E>` honors `E`.
**Action:** replace `on TypeError` handling with
`on TissueNucleusDecodeError`; typed decode callers get honest types.

### Owned local rule on an Unmodifiable view (S8/S9)
Encoding an `UnmodifiableTissue` whose nucleus **owns** a local test rule
other than `readOnly` now throws (strict) or records `'testRule'` in
`__skipped__` (lenient). `.unmodifiable` views inherit the source rule
and keep the documented `readOnly` flattening.
**Action:** encode the source tissue and apply `.unmodifiable` on the
decoded nucleus at the receiver.

### Capacity below -1 (M5)
Queue `capacity` values below `-1` now raise
`TissueNucleusDecodeError(field: 'capacity')` in both modes.
**Action:** fix any producer that emitted such values (they were bugs).

### Version set (M7)
Only wire version `1.0.0` is accepted; `1.0.1`/`1.5.0` now raise
`TissueNucleusDecodeError(field: '__nucleus__')`.

## Behavioral

### Chain parent/user preservation (C2)
`TestTissue.chain` now preserves `parent` and `user` when `strategy` is
omitted. **Before:** both were silently discarded.

### Synapses is a closed enum (S6)
Custom `Synapses` instances are normalized to enabled semantics by the
nucleus factories; the codec documents and pins this. No action.

### `maxDepth` (S3b/S3c)
`encodeTissueNucleus`/`decodeTissueNucleus` and the five `TissueXxx.fromJson`
factories accept `maxDepth` (default 1000). Cyclic values (S3) and
nesting beyond the limit now fail cleanly instead of overflowing the
stack. **Action:** if you legitimately serialize deeper structures,
increase `maxDepth` — the parameter is additive.

### Skip provenance (S7)
Re-encoding a leniently-decoded nucleus re-emits both `__skipped__` and
`__decode_skipped__`. **Interop:** downstream consumers that strictly
validate the top-level key set must accept `__decode_skipped__` (array of
`{field, reason}`). Wire version unchanged.

## Documentation

### Records decode as lists (S2)
Positional records (arity 1–3) encode as JSON arrays and decode as
`List<dynamic>`; the record shape is not preserved. Encode records as
explicit-keyed maps when shape matters.

### Governance resolver convention (S1)
Resolvers receive the **full** `registered:<key>` tag.
`TissueNucleusGovernanceRegistry.bareKeyOf(tag)` strips the prefix for
bare-key maps.

### Registry lifecycle (M12)
The registry retains rules until `unregister` or process exit; use
`unregister` in `finally` for per-request rules; `size` reports the
count. A `WeakReference`-backed redesign is an open RFC.

### `ValueContainer.value` (M10)
Direct field assignment bypasses validation, pulses, and graph
synchronization — the field is public for codec reconstruction only. Use
the `TissueValue.value` setter.

### Composition wart (M8)
`a + b` composes rules, not parents; a chain's `parent` stays on the
inner chain. Use `TestTissue.chain([a, b], parent: p)` for a shared
parent.

## Version map

| From | To | Notable changes |
|---|---|---|
| pre-1.3.0 | 1.3.0 | C1–C3, S2, S4, S5, S10 |
| pre-1.4.0 | 1.4.0 | S1, S6, S7, S8/S9 |
| pre-1.5.0 | 1.5.0 | S3, S3b, S3c (`maxDepth`) |
| pre-1.6.0 | 1.6.0 | M5, M6, M7, M-series polish |
| pre-1.7.0 | 1.7.0 | Verification milestone (properties, fuzz, coverage, compatibility) |
