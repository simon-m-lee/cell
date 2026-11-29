# Phase 2 Discovery (S10 prerequisite)

Recorded before implementation; every probe cleared, so Option A shipped.

## P2.1 — `TissueListNucleus.create<E, I>` signature

`TissueListNucleus.create<E, C extends TissueList<E>>({...})` returns
`TissueListNucleusBase<E, C>` whose runtime type is `_TissueListNucleus<E, C>`
(`extends TissueNucleusBase<E, List<E>, C>`). The element type `E` is real at
runtime — confirmed by `decodeTissueNucleus<int>` producing a store of
`List<int>`.

## P2.2 — `TissueList.fromNucleus` signature

`TissueList.fromNucleus(TissueListNucleus<E> properties, {Iterable<E>? elements})`
is pre-bound to the nucleus's `E`; it returns `TissueList<E>` and commits the
provided elements into the nucleus's storage. The codec discards the tissue
and returns the (storage-bearing) nucleus — the same pattern the Phase 0
baseline used, now with `E` threaded.

## P2.3 — element-type variance

`TissueListNucleusBase<E, C extends TissueList<E>>` is a subtype of
`TissueNucleusBase<E, Iterable<E>, Tissue<E>>` (Dart generics are covariant;
`List<E> <: Iterable<E>` and `TissueList<E> <: Tissue<E>`). The `_instantiate<E>`
return statement therefore needs no cast. Same for set/queue/value; for maps,
`TissueMapNucleusBase<dynamic, E, TissueMap<dynamic, E>>` satisfies
`TissueNucleusBase<E, Iterable<E>, Tissue<E>>` because `TissueMap<K, V>`
implements `Tissue<V>`.

## P2.4 — `TissueNucleusBase.create` threading

The concrete `.create` factories mask and store the typed values; the decoded
`testRule` is handed over `as dynamic` (the wire does not carry the rule's
type parameters — recorded in the `_instantiate` doc).

## Consequences observed during implementation

- `_decodeElement<E>` now returns `E`; an unresolved cell reference for
  List/Set/Queue/Value goes through the cast gate (`null` must satisfy `E` —
  use `E = Cell?` when cells can be missing). This keeps the documented
  null-element behavior for `dynamic`/nullable `E` and turns it into a clean
  `TissueNucleusDecodeError` for non-nullable `E`.
- Map keys in the `[k, v]` array form decode as `dynamic` (keys are not
  `E`-typed); only values are decoded as `E`.
- The `Map<String, dynamic> json` signature makes runtime-non-string wire
  keys unconstructible through the public API (`jsonDecode` stringifies, and
  typed maps enforce key types even under dynamic insertion) — the
  string-key casts in the decoder are defensive.
