# Sentinel Audit (Phase 1, C3)

Per-sentinel record: documented semantics vs. current implementation, and the
test that pins the behavior.

| Sentinel | Documented semantics | Resolution site | Status | Pinning test |
|---|---|---|---|---|
| `nucleusNullTestRule` | `TestTissue.allowAll` (explicit widening) | `_resolveRuleOverride` | ✅ audit — already correct | `sentinels_test.dart` "widens to allowAll; null keeps the wire rule" |
| `nucleusNullBind` | strips the upstream bind (`null`) | `_resolveBindOverride` | ✅ audit — already correct | "strips the bind; null keeps the wire bind" |
| `nucleusNullContainer` | framework default container for the wire kind | `_resolveContainerOverride(container, fromJson, kind)` | ❌→✅ **C3 fixed** — previously behaved like `null` (keep-from-wire); now resets to `_containerOfDefaultTag(kind)` with the wire kind threaded through all five `fromJson` factories | "resets growableFalse list to growableTrue", "resets identitySet set to set", "resets identityMap map to map", "queue and value is an idempotent default" |
| `nucleusNullUser` | strips custom metadata (`null`) | `_resolveUserOverride` | ✅ audit — already correct | "strips metadata; null keeps the wire user" |
| `nucleusNullElements` | empty collection (`[]`/`{}`) | inline in each `fromJson` factory | ❌→✅ **wired** — previously only the Map factory honored it; List/Set/Queue now detect it and reconstruct empty storage | "reconstructs empty collections" |
| `nucleusNullCapacity` | unlimited queue (`-1`) | inline in `TissueQueue.fromJson` | ✅ audit — already correct | "reconstructs an unlimited queue" |
| `nucleusNullValue` | `null` value | inline in `TissueValue.fromJson` | ✅ audit — already correct | "reconstructs a null value" |

Every sentinel also has a "distinguishable from null" assertion
(`sentinels_test.dart`, final test) so the C3 collapse-to-null pattern cannot
return without failing a test.

## Public-API note

`TissueList.fromJson` / `TissueSet.fromJson` / `TissueQueue.fromJson` now
accept `Object?` for `testRule`, `bind`, `container`, and `elements` (Map and
Value already did) — the sentinels are `const Object` and must be passable.
The factories still validate the effective values at construction time.
