# Phase 3 Discovery

Recorded before / during implementation; each fix's path is annotated with
the outcome.

## P0.1 — can a custom `Synapses` reach the codec? (S6)

**Answer: no — and the identity test the plan sketched is not even valid.**

1. `Synapses()` is publicly constructible (`cell`'s `Synapses` has a public
   constructor).
2. The nucleus factories (`_TissueNucleus` mask, line ~290) **normalize**
   `synapses != Synapses.disabled ? Synapses.enabled : Synapses.disabled`
   at construction, so a custom instance never enters the nucleus record.
3. The mask then **replaces** `Synapses.enabled` with a fresh
   `Synapses()` placeholder (line 290-292) — the framework itself stores a
   non-singleton instance for enabled nuclei. The live `nucleus.synapses`
   getter additionally materializes a fresh `_Synapses` registry at
   activation.
4. Therefore identity against the `enabled` singleton can never be a valid
   tag test, and a "custom synapses" state is indistinguishable from
   enabled semantics at the codec.

**S6 resolution:** documented limitation + pinned behavior. `_synapsesTag`
stays semantic (`disabled` → `'disabled'`, everything else → `'enabled'`)
with an explicit closed-enum doc. `test/tissue/codec/synapses_test.dart`
pins the normalization fact and both round-trips. The strict-throw and
fail-closed-lenient rows from the Phase-3 plan table are **not
implementable** without rejecting every enabled nucleus.

## P3.1 — composed rules on unmodifiable views (S8/S9)

1. `_UnmodifiableTissue.view(bind)` builds
   `TissueNucleus.create(bind: bind, context: ..., principal: source)` —
   **no local `testRule`**. The view inherits the source's rule through the
   principal chain; the framework neither replaces nor composes it.
2. `.unmodifiable` therefore never carries a local composed rule; encoding
   it as `readOnly` is the documented flattening (the wire fact is about the
   *tissue*, not the inherited rule).
3. **But** the public `UnmodifiableTissue(elements, nucleus: ...)` factory
   accepts a hand-built nucleus, and `TissueListNucleus.create(testRule: ...)`
   stores the rule **locally** (record shape
   `local.inheritable.testRule`). That is the reachable case where a local
   non-readOnly rule would be silently dropped on the wire.

**S8/S9 resolution:** fail closed on the owned-rule case only.
`_requireTaggedRule` reads `local.inheritable.testRule` (absence-safe via
`get`); a local rule other than `readOnly` throws
`TissueNucleusNotSerializable('testRule')` in strict mode and records
`'testRule'` in `__skipped__` (lenient collapse to `readOnly`). Inherited
rules keep the documented flattening — no behavior change for
`.unmodifiable` views. `test/tissue/codec/unmodifiable_test.dart` pins both
paths.

## P3.2 — governance resolver call sites (S1)

`grep` over `lib/`, `example/`, `test/` finds **no resolver implementations
expecting bare keys** — the only resolver call sites are the codec's own
`_decodeRule` and the tests. The typedef was already consistent with the
code (full `registered:<key>` tag); the fix is documentation + the
`bareKeyOf` helper, pinned by `test/tissue/codec/registry_test.dart`
(spy asserts the full tag; delegation end-to-end).
