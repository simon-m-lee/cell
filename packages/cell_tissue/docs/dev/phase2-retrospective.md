# Phase 2 Retrospective

Input to Phase 3.

## Landed

- **S4** — one cast gate (`_castOrDecodeError`) for every decoder cast;
  `TissueNucleusDecodeError` is now the single decoder exception. A new
  source-pattern guard (decoder section, safe-cast allowlist) enforces the
  contract on every future change.
- **S10** — Option A shipped after all four discovery probes cleared.
  `decodeTissueNucleus<E>` threads `E` through `_decodeElements` and
  `_instantiate<E>`; typed decodes produce honestly-typed nuclei and
  mismatches raise `TissueNucleusDecodeError(field: 'elements')`.
- **S5** — `_jsonDecodeValue<E>`'s `is E` fast path documented and pinned
  (dynamic E round-trips nested maps; concrete `Map` E raises a clean decode
  error rather than silently coercing).
- **S2** — record→list limitation documented on `encodeTissueNucleus`,
  `decodeTissueNucleus`, `_jsonEncodeValue`, and `TissueNucleusSkippedReport`;
  `record_round_trip_test.dart` pins all arities plus the no-heuristics row.

## Test deltas

- New: `decode_error_test.dart` (6), `typed_decode_test.dart` (10 incl. S5
  pins), `record_round_trip_test.dart` (7), decoder-cast guard (+1).
- Full package: **758 tests pass** (0 skipped).

## Deviations from the plan

1. **Non-string wire keys are unconstructible through the public API.**
   `decodeTissueNucleus` takes `Map<String, dynamic>`; Dart maps enforce key
   types even under dynamic insertion and `jsonDecode` stringifies keys. The
   two S4 test rows for non-string keys were therefore replaced by defensive
   `_castOrDecodeError<String>` gates plus a documented note (the gates stay
   as defense-in-depth).
2. **Map keys in the `[k, v]` array form decode as `dynamic`, not `E`.**
   The E-threading only applies to element *values*; keys were previously
   E-typed by accident of the shared helper.
3. **`_decodeElement<E>` now returns `E`** — the unresolved-cell null path
   goes through the cast gate, so typed decodes of cell lists must use
   `E = Cell?` (documented in the helper doc).
4. **S5 concrete-`Map` pin**: the pinned behavior is a clean
   `TissueNucleusDecodeError` (JSON maps are `Map<String, Object?>` at
   runtime and never satisfy `is Map<String, int>`).

## Coverage note

Coverage floors unchanged; the codec matrix tag run now covers 262 tests.
Ratchet decision deferred to Phase 6 per the original threshold policy.
