// Axis enumerations for the parameterized codec matrix.
//
// Each axis is a *nameable* variant of one serialization-relevant dimension.
// `ContainerAxis` is partitioned per kind via `containersForKind` in
// `matrix.dart` — a variant that is not valid for a kind is never combined
// with it.

/// The five nucleus shapes the codec dispatches on.
enum KindAxis { list, set, map, queue, value }

/// Storage-strategy variants, partitioned per kind.
enum ContainerAxis {
  growableTrue,
  growableFalse, // list
  set,
  identitySet, // set
  map,
  identityMap, // map
  queue, // queue
  value,
  finalValue, // value
}

/// Context variants fed through `_encodeContext`.
enum ContextAxis { system, pulse, customFull, customNonEncodable }

/// Governance rule variants.
enum TestRuleAxis { allowAll, readOnly, registeredResolved, registeredUnresolved }

/// Bind variants.
enum BindAxis { none, resolvable, unresolvableId }

/// User-value variants.
enum UserAxis { absent, primitive, list, map, positionalRecord }

/// Synapses variants.
enum SynapsesAxis { enabled, disabled, custom }

/// Element payload variants.
sealed class ElementsAxis {
  const ElementsAxis();
}

/// Plain JSON primitives.
class PrimitivesAxis extends ElementsAxis {
  const PrimitivesAxis();
}

/// A `Cell` with a deterministic, resolvable id.
class CellsWithIdAxis extends ElementsAxis {
  const CellsWithIdAxis();
}

/// A `Cell` whose id is the empty string (strict encode throws).
class CellWithEmptyIdAxis extends ElementsAxis {
  const CellWithEmptyIdAxis();
}

/// A wire `{"__cell__": id}` whose id is not in the resolver (decode-side).
class UnresolvableCellRefAxis extends ElementsAxis {
  const UnresolvableCellRefAxis();
}

/// An element that has no JSON representation (strict encode throws).
class NonEncodableElementAxis extends ElementsAxis {
  const NonEncodableElementAxis();
}
