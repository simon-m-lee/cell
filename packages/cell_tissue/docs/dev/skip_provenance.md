# Skip Provenance (`__skipped__` / `__decode_skipped__`)

Durable record of the skip-provenance wire convention (Phase 3, S7 + M18).

## Three surfaces

1. **`__skipped__`** — emitted by a lenient *encode*. Sorted array of field
   names whose values were substituted with a fail-closed default.
2. **`__decode_skipped__`** — emitted by an *encode* of a nucleus that was
   itself produced by a prior lenient decode. Array of
   `{'field': <String>, 'reason': 'unresolved_reference'}` entries. This key
   makes decode-side provenance survive `decode → encode → decode` cycles.
3. **`TissueNucleusSkippedReport.skippedReport`** — on the decoded nucleus:
   `{'wire': [...], 'decode': [...]}`. `decode` is the accumulated history
   (pre-existing `__decode_skipped__` entries first, this decode's gaps
   last).

## Wrapper shape (M18 marker)

A decoded nucleus's `user` is a positional record

```dart
(value, {
  '__nucleus_skip__': true,   // M18 marker — authoritative
  'wire': <String>[...],
  'decode': <{'field','reason'}>[...],
})
```

- The marked shape is authoritative; `_encodeUserValue`,
  `_wireSkippedOf`, `_decodeSkippedOf`, `_unwrapDecodedUser`, and
  `skippedReport` all check the marker.
- **Backward compatibility:** the pre-M18 marker-less shape is still
  recognized when its `wire` or `decode` value is a `List`. A user value
  like `(1, {'wire': 1})` is NOT mistaken for a wrapper. Acceptance of the
  marker-less shape is deprecated in the wire-1.1.0 RFC follow-up (one
  minor version grace).

## Interop

- Wire version stays `1.0.0`. `__decode_skipped__` is optional and
  wire-additive; old 1.0.0 documents decode with an empty accumulated
  history, old decoders ignore the unknown key (JSON tolerance).
- If a downstream consumer validates the top-level key set strictly, add
  `__decode_skipped__` (array of `{field, reason}` objects) to the accepted
  set. The key is emitted only when a nucleus carries decode-side skip
  provenance.

## Pinned behavior

`test/tissue/codec/skip_provenance_test.dart`:

- fresh `encode → decode → encode`: byte-identical, no `__decode_skipped__`;
- lenient-encode `__skipped__` re-emitted, no `__decode_skipped__`;
- decode-side skip re-emitted as `__decode_skipped__`;
- two-cycle byte identity;
- malformed `__decode_skipped__` (non-array) → `TissueNucleusDecodeError`
  with `field: '__decode_skipped__'`;
- entries without `field` are ignored (forward-compat);
- M18 marker: marked wrapper unwrapped; `(1, {'wire': 1})` encoded as-is.
