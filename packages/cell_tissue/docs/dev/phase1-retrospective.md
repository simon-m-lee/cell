# Phase 1 Retrospective

Short by design; input to Phase 2.

## Landed

- **C1** (`_encodeContext`): strict mode now throws
  `TissueNucleusNotSerializable('context', ...)` for non-encodable dimension
  values; the documented read-failure swallow is preserved. During testing,
  `PulseContextCodec.toJson` turned out to throw `ArgumentError` (not
  `StateError`) for non-encodable values — the normalization wraps both (the
  Phase 1 risk table anticipated exactly this). The source-pattern guard is
  un-skipped with a synthetic-snippet self-check.
- **C2** (`TestTissue.chain`): full eight-branch forwarding; 11 new tests.
  Null-strategy `user` is a storage guarantee (the framework does not forward
  a chain-level user to child-rule closures) — recorded in the test header.
- **C3** (`nucleusNullContainer` + audit): kind threaded through
  `_resolveContainerOverride` and all five call sites; `nucleusNullElements`
  was additionally found only wired in the Map factory and is now wired in
  List/Set/Queue. `docs/dev/sentinel_audit.md` is the durable record.

## Test deltas

- Flipped OFAT rows: `ctx=customNonEncodable` now `StrictThrows('context')` /
  lenient `{'context'}` (previously silent-drop).
- New files: `phase1_c1_context_test.dart` (7), `test_tissue_chain_test.dart`
  (11), `sentinels_test.dart` (11).
- Guard: un-skipped; detector rewritten (indent-based try/catch state
  machine, two shapes) after the first regex iteration false-positived on
  the fixed code.

## Deviations

1. `PulseContextCodec` throws `ArgumentError` for non-encodable values →
  wrapped (documented classification: encode failure, not a codec gap).
2. `TissueList/Set/Queue.fromJson` override params widened to `Object?`
  (`testRule`/`bind`/`container`/`elements`) so the `const Object` sentinels
  are passable — the factories still enforce the effective values.
3. Empty-override inference: with `Object? elements`, an `elements: []`
  literal infers `List<dynamic>`, so the factories convert via
  `.cast<E>()` instead of `is List<E>` promotion.

## Coverage snapshot (unchanged floors; suite grew)

- Codec matrix tag run: 226 tests pass. Full package: **733 tests pass**
  (0 skipped — the C1 guard now runs live).
- Coverage floors unchanged from Phase 0 (ratchet happens in Phase 2+).
