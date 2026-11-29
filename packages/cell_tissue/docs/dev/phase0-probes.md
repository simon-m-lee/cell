# Phase 0 Discovery Probes

Status: **complete** — all three probes confirmed with runnable evidence;
the matrix was adjusted as recorded below.

## P0.1 — `Synapses` extensibility

**Question:** can user code construct a third `Synapses` value?

**Answer: YES.** `Synapses` is an `abstract interface class` with a public
factory `Synapses({...})` returning `_Synapses`. `_synapsesTag` compares by
`identical(...)` against the two singletons, so a factory-made instance falls
through to the `'enabled'` default.

**Matrix adjustment:** `SynapsesAxis.custom` is testable. Phase 0 pins the
current buggy behavior (`StrictOk`, encodes `'enabled'`); Phase 3 (S6) flips
it to `StrictThrows('synapses')` / lenient `{'synapses'}`.

## P0.2 — `Ontology` dimension non-encodability

**Question:** can a context dimension legally hold a value that
`_jsonEncodeValue` rejects?

**Answer: YES.** `Context(constraints: {'closure': (Object o) => true})`
stores a `Function` in the `Ontology.constraints` dimension (a
`Map<String, dynamic>`), and `_encodeContext` walks `Ontology.values`.
`_jsonEncodeValue` throws `StateError` for it.

The current `_encodeContext` wraps that failure in
`TissueNucleusNotSerializable('context', ...)` — but the enclosing
`catch (_)` swallows it. That is exactly the C1 bug, and the baseline pins
it via `ContextAxis.customNonEncodable`.

**Also probed:** a `PulseContext` payload the codec rejects. The
`PulseContextCodec.toJson` happy path is covered by `ContextAxis.pulse`;
the failure path (StateError normalization) is exercised in Phase 1 with a
dedicated test.

**Note:** `Context.others` is *not* walked by `_encodeContext` (it only
iterates `Ontology.values`), so `others` entries are absent from the wire by
construction — a documented limitation, not the C1 path.

## P0.3 — `Cell` construction under test

**Question:** how to build a `Cell` with a deterministic `id`, including an
empty id?

**Answer:** `Cell.id` is derived from the nucleus (`identityHashCode` of the
root principal) — deterministic within a process but not controllable via
factories. Tests therefore:
- create ordinary cells (`ValueCell<int>(initial: 1)`) and index them by
  their *actual* `Cell.id` in `CodecWorld` (the resolver keys off the wire
  id, not the fixture key);
- build an empty-id cell via a test subclass (`EmptyIdCell extends
  ValueCell<int>` with `id => ''`).

**Matrix adjustment:** both `CellsWithIdAxis` and `CellWithEmptyIdAxis` are
constructible; no axis was dropped.

## Housekeeping recorded (pre-phase adaptation)

The plan assumed a compiling, green `main`. The working tree carried an
in-flight `Tissue → TissueNucleus` codec rename that did not compile, so
Phase 0 started with mechanical rename completion (documented here so the
"no lib changes in Phase 0" rule is satisfied in spirit):

1. `decodeTissueNucleus`'s `governanceResolver` parameter was left typed as
   the core `GovernanceResolver`; corrected to
   `TissueNucleusGovernanceResolver` (and in the five `fromJson` factories).
2. `tissueNullElements` / `tissueNullCapacity` / `tissueNullValue` references
   in the map/queue/value `fromJson` factories were renamed to their
   `nucleusNull*` counterparts.
3. `_instantiate` returned a `Tissue` cast to `TissueNucleusBase` — a runtime
   cast failure. It now returns the **nucleus** (storage committed via the
   shape's `fromNucleus`), matching the codec's nucleus contract.
4. `_requireTaggedRule`'s `nucleus.receptor.cell is Unmodifiable` check could
   never observe an unmodifiable *view* (the fact lives on the tissue type,
   not the nucleus). The `toJson` extensions now pass the tissue-level fact
   through a library-private `_encodeNucleusJson(..., unmodifiable:)`.
5. `_capacityOf` now reads `TissueQueueNucleus.capacity` (the store is a
   `ListQueue`, which has no `capacity`).
6. The map encode path now reads the `MapStore` store (`.entries`), and the
   map/value `fromJson` factories read decoded storage from the nucleus's
   `container.store`.
7. `guarded` takes a lazy fallback supplier (the eager `_defaultKindFor`
   read `receptor.cell`, which throws for the pass-through singleton).

Each of these is behavior-preserving against the intended post-rename
semantics and is pinned by the canonical `test/tissue/codec/` matrix plus
the ported strict-gate, lenient-security, and deputy-flattening tests
(formerly the `test/src/tissue_codec/` suite, retired in the Phase 6
cleanup).

## Deviation notes for later phases

- **S10 is deferred but visible.** `decodeTissueNucleus<E>` keeps its
  generic signature with an unchecked cast (`TODO(S10)`); typed callers can
  still hit a runtime `CastError`. Phase 2 must pick Option A (thread `E`
  through `_instantiate`) or Option B (constrain the signature).
- **S8/S9 investigation result (early).** `UnmodifiableTissue.view` does
  *not* install `TestTissue.readOnly` on the view nucleus — the read-only
  fact lives on the tissue type. The baseline threads `unmodifiable: true`
  from the `toJson` extensions; Phase 3 decides whether composed rules on
  unmodifiable views are reachable and how they serialize.
- **M3/M4 landed early as rename debris.** The lazy `guarded` fallback
  supplier and the removal of `_defaultKindFor` were necessary for the
  pass-through receptor path to encode at all.
