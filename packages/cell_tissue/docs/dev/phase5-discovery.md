# Phase 5 Discovery

Outcomes of the Phase 5 prerequisites; each M-item's disposition is
annotated.

## P5.1 — does `TestTissueNucleus` exist? (M1)

`grep -rn "TestTissueNucleus" lib/ test/ example/` finds **six doc
references and zero type definitions** — no typedef, no class, in
`cell_tissue` or `cell`. **Outcome B:** every reference is a doc bug.
Replaced with `TestTissue` in `tissue_resolvers.dart` and
`tissue_sentinels.dart` (no test delta).

## P5.2 — concrete `TissueNucleus` subclasses (M16)

`grep "extends TissueNucleus|implements TissueNucleus"` over `lib/`:
every concrete nucleus (`_TissueNucleus`, `_TissueListNucleus`,
`_TissueSetNucleus`, `_TissueMapNucleus`, `_TissueQueueNucleus`) extends
`TissueNucleusBase`; `TissueNucleusNever` implements the base. **The
`_requireNoPolicy` else-branch was provably dead** — collapsed into the
type check (M16 fixed).

## P5.3 / M11 — `TissueContainer.store` usage and typing

- All `.store` accesses: `tissue_container.dart` internals (init,
  iterator, add/remove, equality/hash), and the codec's `as MapStore` /
  `as ValueContainer` casts (plus `_encodeElements`'s value branch).
- Static soundness check: `MapStore<K, V> extends IterableBase<V>` and
  `ValueContainer<V> extends IterableBase<V>` — so every `I` satisfies
  `Iterable<E>` statically (answer A2).
- **Runtime counter-evidence:** changing `late final dynamic store` to
  `late final I store` made the deputy map path fail with
  `MapStore<Object?, Object>` not being `MapStore<Object, Object>` — a
  deputy record holds the principal's container under its *original*
  generic type, so the assignment cast is unsound at runtime.
- **Disposition: path C** — `store` stays `dynamic` with a doc comment
  explaining the deputy-erasure reason; cast-at-use-site is the pattern.
  A full hierarchy refactor (M11b/M11c) is deferred.

## P5.5 — `TissueContainer.init` callers (M15)

No subclass overrides `init`; the comment-only change is safe.

## P5.6 — M16 dead-else verification

Covered by P5.2 (dead; removed).

## P5.4 (implicit) — M3/M4/M19

Already landed in earlier phases: `_defaultKindFor` removed (M3),
`guarded` takes a lazy fallback supplier (M4), and the eager
`nucleus.receptor.cell` read no longer exists (M19).
