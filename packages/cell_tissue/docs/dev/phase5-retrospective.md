# Phase 5 Retrospective

Input to Phase 6. Disposition table for the M-series.

## Dispositions

| ID | Issue | Disposition |
|---|---|---|
| M1 | `TestTissueNucleus` doc refs | **Fixed (doc)** — Outcome B: no such type; replaced with `TestTissue` (6 refs) |
| M2 | `Tissue.empty` doc header | **Fixed (doc)** — `TissueEvent.none` → `Tissue.empty` (and `TissueNucleus.none` where the nucleus factory was meant) |
| M3 | `_defaultKindFor` unused parameter | **Already fixed (earlier phase)** — helper removed |
| M4 | `guarded` eager fallback | **Already fixed (earlier phase)** — lazy supplier |
| M5 | `_decodeCapacity` accepts any int | **Fixed (code + tests)** — `<-1` rejected, `0` pinned valid; lenient still throws (structural) |
| M6 | missing-tag error without value | **Fixed (code + test)** — message includes the offending value |
| M7 | version `startsWith('1.')` | **Fixed (code + tests)** — `_kTissueNucleusWireVersions = {'1.0.0'}`; 1.0.1/1.5.0 flips |
| M8 | `chain` parent × `+` | **Documented (Option B)** — `+` and `chain` docs |
| M9 | `element` no-rules silent | **Documented + pinned** — `element` doc; empty-chain returns true |
| M10 | `ValueContainer.value` public mutable | **Documented + pinned** — doc; bypass test |
| M11 | `TissueContainer.store` typed `dynamic` | **Documented (path C)** — deputy erasure makes `late final I` unsound at runtime; M11b/M11c deferred |
| M12 | registry unbounded growth | **Documented + `size` getter + RFC** — `docs/dev/registry-lifecycle.md` |
| M13 | `_encodeElements` returns `dynamic` | **Fixed (code)** — `Object?` |
| M14 | `_decodeElements` key cast | **Already fixed (Phase 2 S4)** |
| M15 | `init` try/catch uncommented | **Fixed (comment)** |
| M16 | `_requireNoPolicy` dead else | **Fixed (code)** — P5.2 proved dead |
| M17 | `_requireTaggedRule` null-cell | **Already fixed (Phase 3 S8/S9)** |
| M18 | wrapper shape heuristic | **Already fixed (Phase 3 S7)** |
| M19 | eager `receptor.cell` | **Already fixed (earlier phase)** — no eager read exists |

## Test deltas

- New: `test/tissue/value_container_test.dart` (1, M10 bypass pin);
  M9 empty-chain-element pin in `test_tissue_chain_test.dart` (+1); M12
  `size` pin in `registry_test.dart` (+1); M5/M6/M7 group in
  `decode_error_test.dart` (+8).
- Flips: M5 capacity `-2` (strict + lenient) and M7 versions
  `1.0.1`/`1.5.0`.
- Full package: **817 tests pass** (0 skipped).

## Deviations from the plan

1. **M11 went to path C after an A/B experiment.** The statically sound
   `late final I store` failed at runtime on deputy map paths
   (`MapStore<Object?, Object>` vs `MapStore<Object, Object>`) — deputy
   records hold the principal's container under its original generic
   type. Reverted; the doc comment now explains why `store` stays
   `dynamic`. M11b/M11c (full hierarchy refactor) deferred.
2. **M10's pulse pin became a gate pin.** There is no simple public
   pulse-stream surface on `Tissue`; the test instead pins the doc's
   core claim — direct assignment bypasses the `TestTissue` gate, the
   formal setter does not (rejects without committing).
3. **No new RFC documents were created for M8** beyond the doc notes
   (the `chain` redesign remains a follow-up; noted here).

## Coverage note

Gate floors hold after the phase (`tissue_codec` 71.0%, `resolvers`
84.6%, `sentinels` 25.0%). Ratchet decision remains with Phase 6.
