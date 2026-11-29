# Phase 0 Retrospective

Input to Phase 1's kickoff. Short by design.

## What the probes changed

| Probe | Result | Plan impact |
|---|---|---|
| P0.1 Synapses | Third value constructible via `Synapses()` | `SynapsesAxis.custom` in the OFAT matrix; S6 testable in Phase 3 |
| P0.2 Ontology | `Context(constraints: {closure})` reaches `_jsonEncodeValue` | C1 fully testable through `Context`; no PulseContext reroute needed |
| P0.3 Cell | `Cell.id` is identity-hash based; empty id via test subclass | `CodecWorld` indexes cells by their real id; no axis dropped |

No axis value was dropped. Three decode-side perturbations
(`registeredUnresolved`, `unresolvableId`, `unresolvableCellRef`) cannot be
expressed as tissue fixtures and are covered by dedicated tests in
`ofat_test.dart`'s "decode-side perturbations" group — rationale recorded in
`_support/matrix.dart`.

## Coverage snapshot (codec matrix only, `--tags codec`)

| File | Phase 0 |
|---|---|
| `lib/src/tissue_codec/tissue_codec.dart` | 71.0% (gate floor 70%) |
| `lib/src/tissue_codec/tissue_resolvers.dart` | 84.6% (gate floor 84%) |
| `lib/src/tissue_codec/tissue_sentinels.dart` | 25.0% (gate floor 25%) |

Ratcheting policy: +5% per phase; 1.00 on the codec file by Phase 6.

## Deviations from the plan (with rationale)

1. **Housekeeping before the net.** The working tree carried an in-flight
   `Tissue → TissueNucleus` rename that did not compile. Phase 0 therefore
   began with mechanical rename completion (both in `cell_tissue` and, for
   the shared helpers it depends on, in `cell`). Full record:
   `phase0-probes.md` §"Housekeeping recorded". Net effect: 491 cell_tissue
   tests + 1467 cell tests green before the new matrix landed.
2. **Fixtures encode through activated tissues.** A bare nucleus has no
   committed storage (and the pass-through receptor's `cell` getter throws),
   so `encodeTissueNucleus(f.nucleus)` cannot work on a fresh blueprint. The
   matrix builds the nucleus, activates it via `fromNucleus`, and encodes the
   tissue. A `TissueJson.toJson` extension now covers custom `Tissue.create`
   tissues as well.
3. **M3/M4 landed in Phase 0.** The eager `_defaultKindFor(tissue)` fallback
   read `nucleus.receptor.cell`, which throws for the pass-through singleton
   — the codec could not encode default tissues at all. The lazy fallback
   supplier (M4) and `_defaultKindFor` removal (M3) were therefore
   unavoidable baseline repairs, not Phase 5 polish.
4. **S10 stays deferred but visible.** `decodeTissueNucleus<E>` keeps the
   generic signature with a `TODO(S10)` unchecked cast; `_instantiate` now
   returns the nucleus with committed storage, which is the shape Phase 2's
   Option A will thread `E` through.
5. **Source guard skip + self-check.** The C1 guard test ships `skip:ed`
   with a companion self-check that proves the detector sees the current
   vulnerability (regex-first; analyzer AST migration is the fallback if the
   codec refactors).
6. **Compatibility fixtures use the renamed `__nucleus__` envelope.** The
   1.0.0 fixtures pin the current (renamed) wire; the plan's `1.0.0` name
   refers to the wire version, which is unchanged at `1.0.0`.

## What Phase 1 inherits

- A green baseline: 200 matrix/guard/compatibility tests (1 skipped by
  design) + the migrated legacy suite + the fitness suite.
- Flippable expectation rows: `ContextAxis.customNonEncodable` (C1) and
  `SynapsesAxis.custom` (S6) are pinned to the buggy behavior with named
  comments.
- A `@Skip`ped source-pattern guard ready to be un-skipped by the C1 PR.
- A coverage gate that blocks regressions below the snapshot floors.
