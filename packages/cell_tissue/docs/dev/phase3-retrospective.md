# Phase 3 Retrospective

Input to Phase 4.

## Landed

- **S1** — resolver convention documented on the typedef; `bareKeyOf`
  helper on `TissueNucleusGovernanceRegistry`; `tagOf`/`lookup` docs aligned.
  P3.2 found zero callers expecting bare keys — documentation-only fix.
- **S6** — discovery overrode the plan: a custom `Synapses` never reaches
  the codec, and the framework itself stores a fresh `Synapses()`
  placeholder for enabled nuclei, so an identity-based strict tag is
  un-implementable. Resolution: closed-enum semantics documented on
  `_synapsesTag`, normalization + round-trips pinned.
- **S7** — `__decode_skipped__` emitted on re-encode of a leniently-decoded
  nucleus; decoder merges accumulated history; two-cycle byte identity
  holds; malformed key raises a field-scoped decode error.
- **M18 (bundled)** — `__nucleus_skip__` marker on the skip wrapper;
  marker-less shape still accepted when `wire`/`decode` is a List
  (one-version grace); `(1, {'wire': 1})` user values are no longer
  misidentified.
- **S8/S9 + M17 adjacency** — P3.1 found `.unmodifiable` views inherit the
  source rule (no local rule; documented flattening unchanged), while the
  public `UnmodifiableTissue(elements, nucleus: ...)` factory can carry a
  **local** non-readOnly rule. `_requireTaggedRule` now fails closed on the
  local-rule case (strict throw / lenient `'testRule'` trail) using the
  real record shape (`local.inheritable.testRule`).

## Test deltas

- New: `registry_test.dart` (5), `synapses_test.dart` (4),
  `skip_provenance_test.dart` (9), `unmodifiable_test.dart` (6).
- Flips: none in the matrix — S6's custom-synapses rows stay `StrictOk`
  with a normalization comment (the flip was un-implementable).
- Full package: **782 tests pass** (0 skipped).

## Deviations from the plan

1. **S6 strict throw not shipped** — see `phase3-discovery.md` P0.1.
   Shipping it would have rejected every enabled nucleus (the framework's
   own placeholder is a `Synapses()` instance). Documented limitation +
   pinned behavior instead, per the plan's fail-safe clause.
2. **S8/S9 scoped to owned local rules** — the plan's rewrite would have
   made `source.unmodifiable.toJson()` throw for every source with a
   non-readOnly rule (views inherit the rule; they do not own it). The
   local-rule check preserves the documented flattening for the inherited
   path and only fails closed where validation would actually be lost.
3. **M18 marker backward-compat tightened** — old marker-less wrappers are
   recognized only when `wire`/`decode` is a `List`; this keeps
   `(1, {'wire': 1})` user values from being unwrapped (the plan's pinned
   row), while still accepting every wrapper the previous codec produced.

## Coverage note

Gate floors unchanged; Phase 3 branches (`_decodeSkippedOf`,
`__decode_skipped__` parse, S8 local-rule path) are exercised by the new
test files. Ratchet decision stays with Phase 6.
