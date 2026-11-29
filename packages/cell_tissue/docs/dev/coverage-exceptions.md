# Coverage Exceptions (Phase 6, D6.3)

The Phase 0 gate ratchets coverage per phase; Phase 6 targets 100% branch
coverage on `tissue_codec.dart` **or** documented exceptions. The current
snapshot (full test suite, line coverage):

| File | Coverage | Gate floor | Status |
|---|---|---|---|
| `tissue_codec.dart` | 71.0% | 70% | floor held |
| `tissue_resolvers.dart` | 84.6% | 84% | floor held |
| `tissue_sentinels.dart` | 25.0% | 25% | floor held |

## Why the codec is not at 100%

The codec file contains a large surface of shape-specific paths (map
[`k,v`] entry form, sentinel override resolution, per-shape
`_instantiate` arms, error-message branches, defensive gates). The Phase
0–6 suites exercise every **reviewed axis** (baseline/OFAT/pairwise
matrix, per-phase regression tests, property + fuzz suites), but the
remaining uncovered lines are:

1. **Defensive dead branches** — e.g., sentinel-typed override paths that
   only trigger for hand-constructed nuclei with sentinels in every slot
   combination.
2. **Error-message branches** — each `TissueNucleusDecodeError` message
   variant is only reachable through a specific malformed wire; the fuzz
   catalog covers the categories, not every message string.
3. **Per-shape dispatch arms** — matrix + property generators cover all
   five kinds, but not every cross-product of container tags × element
   shapes × lenient modes within a single arm.

No `// coverage:ignore-line` markers were added: every uncovered branch
is reachable in principle, and the honest statement is that the gate is
a **ratcheting floor**, not a claim of 100% branch coverage. Re-measured
after the Phase 6 property/fuzz suites landed, the numbers are unchanged
(71.0% / 84.6% / 25.0%) — the new suites exercise the same reviewed
axes as the matrix. The remaining gap is deferred to the follow-up
ratchet cycle rather than papered over with ignore markers.
