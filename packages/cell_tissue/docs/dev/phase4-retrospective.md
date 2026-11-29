# Phase 4 Retrospective

Input to Phase 5.

## Landed

- **S3** — `_jsonEncodeValue` now carries an `_EncodeContext` (identity
  `HashSet` for visited containers, `try/finally` cleanup so
  shared-but-acyclic references still encode). Cyclic `user`/`elements`/
  `context` values raise `TissueNucleusNotSerializable` (strict) / record
  `__skipped__` (lenient). Records are intentionally not tracked —
  immutable records can only cycle through a List/Map, which the guard
  covers.
- **S3b** — `encodeTissueNucleus` accepts
  `maxDepth` (default 1000). Each top-level entry gets a fresh context, so
  cycles are detected within one value and shared references across
  entries stay encodable.
- **S3c** — `decodeTissueNucleus` (and every `fromJson` factory) accepts
  `maxDepth`. `_jsonDecodeValue<E>`'s fast path now *traverses* containers
  without allocating, so the depth limit applies to typed and untyped
  decodes alike; caller-constructed cycles exhaust any finite depth.
  `_decodeContext` normalizes each context value through the depth-checked
  decoder (Option A).

## Test deltas

- New: `test/tissue/codec/traversal_safety_test.dart` (25 tests, tagged
  `phase4`) including the `Isolate.run`-based crash guard, boundary pins
  (`maxDepth: 1` permits one container), lenient-still-throws pins, and
  the 1001-level default-limit case.
- Benchmark: `tool/phase4_benchmark.dart` + `docs/dev/phase4-benchmark.md`
  (flat 10k ~2-13% relative across runs, typical ~1.3 us absolute, nested
  ~14-19%; no optimization needed).
- Full package: **807 tests pass** (0 skipped).

## Deviations from the plan

1. **`_jsonDecodeValue` fast path needed restructuring.** With `E =
   dynamic` the original fast path returned before any depth check, so
   S3c would have been a no-op for the most common decode. The fast path
   now traverses without normalizing — raw pass-through (S5) preserved,
   depth limit uniform.
2. **Benchmark targets re-interpreted.** Relative overhead on sub-10 us
   payloads is timer-noise-dominated; the guard is one HashSet allocation
   per top-level entry plus O(1) per container. Recorded numbers and the
   two deferred mitigations live in `phase4-benchmark.md`.
3. **Boundary semantics documented as "containers along a path"**:
   `maxDepth: n` permits exactly n nested containers (the top-level is the
   first), pinned by tests.

## Coverage note

Codec coverage stays above the gate floor; the new traversal branches are
exercised by `traversal_safety_test.dart` (cycle, depth, fast-path
traverse, context wrap). Ratchet decision remains with Phase 6.
