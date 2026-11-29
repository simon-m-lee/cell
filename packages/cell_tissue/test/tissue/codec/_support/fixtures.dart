// Fixture builder: turns axis combinations into an activated tissue plus the
// CURRENT-behavior expectations.
//
// EXPECTATION = CURRENT BEHAVIOR.
// Each fix flips the expectation and lands with a
// test delta. Rows pinned to known limitations are marked
// `// limitation` so the flips are one-line changes.

import 'package:cell_tissue/cell_tissue.dart';

import 'axes.dart';
import 'expectations.dart';
import 'world.dart';

/// A cell whose id is the empty string — exercises the `Cell.id.isEmpty`
/// serialisation gate.
class EmptyIdCell extends ValueCell<int> {
  EmptyIdCell() : super(initial: 1);

  @override
  String get id => '';
}

/// One matrix cell: the built fixture and its expected outcomes.
class Fixture {
  final String name;
  final KindAxis kind;
  final Tissue<dynamic> tissue;
  final ExpectedStrict strictEncode;
  final ExpectedLenient lenientEncode;
  final ExpectedDecode strictDecode;
  final ExpectedDecode lenientDecode;

  /// Whether `encode(decode(encode(t))) == encode(t)` holds. Positional-record
  /// users decode as `List`, so byte identity does not hold for them.
  final bool byteIdentityHolds;

  const Fixture(
    this.name,
    this.kind,
    this.tissue,
    this.strictEncode,
    this.lenientEncode,
    this.strictDecode,
    this.lenientDecode, {
    this.byteIdentityHolds = true,
  });
}

/// The `Container` for a [ContainerAxis] variant.
Container containerOf(ContainerAxis axis) => switch (axis) {
      ContainerAxis.growableTrue => Container.growableTrue,
      ContainerAxis.growableFalse => Container.growableFalse,
      ContainerAxis.set => Container.set,
      ContainerAxis.identitySet => Container.identitySet,
      ContainerAxis.map => Container.map,
      ContainerAxis.identityMap => Container.identityMap,
      ContainerAxis.queue => Container.queue,
      ContainerAxis.value => Container.value,
      ContainerAxis.finalValue => Container.finalValue,
    };

/// The `Context` for a [ContextAxis] variant.
Context contextOf(ContextAxis axis) => switch (axis) {
      ContextAxis.system => Context.system,
      ContextAxis.pulse => PulseContext(actor: 'matrix', reason: "matrix"),
      ContextAxis.customFull => Context(
          type: 'Matrix', identity: 'fixture', constraints: {'max': 10}),
      // A closure is not JSON-encodable: `_jsonEncodeValue` throws StateError.
      // A non-encodable dimension throws in strict mode (see expectations).
      ContextAxis.customNonEncodable =>
        Context(constraints: {'closure': (Object o) => true}),
    };

/// The `Synapses` for a [SynapsesAxis] variant.
Synapses synapsesOf(SynapsesAxis axis) => switch (axis) {
      SynapsesAxis.enabled => Synapses.enabled,
      SynapsesAxis.disabled => Synapses.disabled,
      // A third, non-singleton strategy. Baseline: `_synapsesTag` collapses it
      // to the enabled singleton at construction; the defensive strict-throw
      SynapsesAxis.custom => Synapses(),
    };

/// The `user` record for a [UserAxis] variant (`null` = absent).
Record? userOf(UserAxis axis) => switch (axis) {
      UserAxis.absent => null,
      UserAxis.primitive => (42,),
      UserAxis.list => ([1, 2],),
      UserAxis.map => ({
          'key': 'value',
        },),
      // Positional arity-2 record: encodes as a JSON array, decodes as List.
      UserAxis.positionalRecord => ('left', 2),
    };

/// Builds one matrix fixture.
///
/// The tissue is *activated* (built via `fromNucleus`), which is what the
/// codec requires: a bare nucleus has no storage committed yet.
Fixture build({
  required CodecWorld world,
  required KindAxis kind,
  ContainerAxis? container,
  ContextAxis context = ContextAxis.system,
  TestRuleAxis rule = TestRuleAxis.allowAll,
  BindAxis bind = BindAxis.none,
  UserAxis user = UserAxis.absent,
  SynapsesAxis synapses = SynapsesAxis.enabled,
  ElementsAxis elements = const PrimitivesAxis(),
}) {
  final resolvedContainer = container == null
      ? defaultContainerFor(kind)
      : containerOf(container);
  if (rule == TestRuleAxis.registeredUnresolved) {
    throw ArgumentError('registeredUnresolved is a decode-side axis');
  }
  final Tissue<dynamic> tissue = switch (kind) {
    KindAxis.list => _buildList(world, resolvedContainer, rule, context, bind,
        user, synapses, elements),
    KindAxis.set => _buildSet(world, resolvedContainer, rule, context, bind,
        user, synapses, elements),
    KindAxis.map => _buildMap(world, resolvedContainer, rule, context, bind,
        user, synapses, elements),
    KindAxis.queue => _buildQueue(world, resolvedContainer, rule, context, bind,
        user, synapses, elements),
    KindAxis.value => _buildValue(world, resolvedContainer, rule, context, bind,
        user, synapses, elements),
  };

  final strictEncode = switch (elements) {
    CellWithEmptyIdAxis() => const StrictThrows('elements'),
    NonEncodableElementAxis() => const StrictThrows('elements'),
    // A non-encodable context dimension now throws in
    // strict mode instead of being silently dropped.
    _ => context == ContextAxis.customNonEncodable
        ? const StrictThrows('context')
        // The nucleus factories NORMALIZE a custom Synapses to the
        // enabled singleton at construction, so the custom branch never
        // reaches the codec through this matrix. The defensive throw is
        // exercised by synapses_test.dart via a test-only nucleus subclass.
        : const StrictOk(),
  };

  final lenientEncodeSkipped = <String>{
    if (elements is CellWithEmptyIdAxis ||
        elements is NonEncodableElementAxis)
      'elements',
    // The substitution is now recorded on the wire.
    if (context == ContextAxis.customNonEncodable) 'context',
  };
  final lenientEncode = LenientOk(expectedSkipped: lenientEncodeSkipped);
  // A lenient decode surfaces the wire's `__skipped__` entries again, so the
  // same set is expected on the decode side.
  final lenientDecode = DecodeOk(expectedSkipped: lenientEncodeSkipped);

  final name = [
    kind.name,
    container?.name ?? 'default',
    'ctx=${context.name}',
    'rule=${rule.name}',
    'bind=${bind.name}',
    'user=${user.name}',
    'syn=${synapses.name}',
    'elems=${elements.runtimeType}',
  ].join('×');

  return Fixture(
    name,
    kind,
    tissue,
    strictEncode,
    lenientEncode,
    const DecodeOk(),
    lenientDecode,
    // Limitation: positional records decode as List<dynamic>; byte
    // identity therefore does not hold for that one axis value.
    byteIdentityHolds: user != UserAxis.positionalRecord,
  );
}

/// The framework default container for [kind].
Container defaultContainerFor(KindAxis kind) => switch (kind) {
      KindAxis.list => Container.growableTrue,
      KindAxis.set => Container.set,
      KindAxis.map => Container.map,
      KindAxis.queue => Container.queue,
      KindAxis.value => Container.value,
    };

/// The wire container tag for [container] (mirrors the codec's tag table).
String? tagOfContainer(Container container) {
  if (identical(container, Container.growableTrue) ||
      identical(container, Container.list)) {
    return 'growableTrue';
  }
  if (identical(container, Container.growableFalse)) return 'growableFalse';
  if (identical(container, Container.set)) return 'set';
  if (identical(container, Container.identitySet)) return 'identitySet';
  if (identical(container, Container.map)) return 'map';
  if (identical(container, Container.identityMap)) return 'identityMap';
  if (identical(container, Container.queue)) return 'queue';
  if (identical(container, Container.value)) return 'value';
  if (identical(container, Container.finalValue)) return 'finalValue';
  return null;
}

Tissue<dynamic> _buildList(
    CodecWorld world,
    Container container,
    TestRuleAxis rule,
    ContextAxis context,
    BindAxis bind,
    UserAxis user,
    SynapsesAxis synapses,
    ElementsAxis elements) {
  final resolvedRule = switch (rule) {
    TestRuleAxis.allowAll => TestTissue.allowAll,
    TestRuleAxis.readOnly => TestTissue.readOnly,
    TestRuleAxis.registeredResolved => world.listRule(),
    TestRuleAxis.registeredUnresolved =>
      throw ArgumentError('registeredUnresolved is a decode-side axis'),
  };
  final nucleus = TissueListNucleus.create<dynamic, TissueList<dynamic>>(
      container: container,
      context: contextOf(context),
      testRule: resolvedRule,
      synapses: synapsesOf(synapses),
      bind: bind == BindAxis.none ? null : world.cell(CodecWorld.bindId),
      user: userOf(user));
  return TissueList.fromNucleus(nucleus,
      elements: elementsOfList(world, elements));
}

Tissue<dynamic> _buildSet(
    CodecWorld world,
    Container container,
    TestRuleAxis rule,
    ContextAxis context,
    BindAxis bind,
    UserAxis user,
    SynapsesAxis synapses,
    ElementsAxis elements) {
  final resolvedRule = switch (rule) {
    TestRuleAxis.allowAll => TestTissue.allowAll,
    TestRuleAxis.readOnly => TestTissue.readOnly,
    TestRuleAxis.registeredResolved => world.setRule(),
    TestRuleAxis.registeredUnresolved =>
      throw ArgumentError('registeredUnresolved is a decode-side axis'),
  };
  final nucleus = TissueSetNucleus.create<dynamic, TissueSet<dynamic>>(
      container: container,
      context: contextOf(context),
      testRule: resolvedRule,
      synapses: synapsesOf(synapses),
      bind: bind == BindAxis.none ? null : world.cell(CodecWorld.bindId),
      user: userOf(user));
  return TissueSet.fromNucleus(nucleus,
      elements: elementsOfList(world, elements));
}

Tissue<dynamic> _buildMap(
    CodecWorld world,
    Container container,
    TestRuleAxis rule,
    ContextAxis context,
    BindAxis bind,
    UserAxis user,
    SynapsesAxis synapses,
    ElementsAxis elements) {
  final resolvedRule = switch (rule) {
    TestRuleAxis.allowAll => TestTissue.allowAll,
    TestRuleAxis.readOnly => TestTissue.readOnly,
    TestRuleAxis.registeredResolved => world.mapRule(),
    TestRuleAxis.registeredUnresolved =>
      throw ArgumentError('registeredUnresolved is a decode-side axis'),
  };
  final nucleus = TissueMapNucleus.create<Object, Object,
      TissueMap<Object, Object>>(
      container: container,
      context: contextOf(context),
      testRule: resolvedRule,
      synapses: synapsesOf(synapses),
      bind: bind == BindAxis.none ? null : world.cell(CodecWorld.bindId),
      user: userOf(user));
  return TissueMap.fromNucleus(nucleus,
      entries: elementsOfMap(world, elements));
}

Tissue<dynamic> _buildQueue(
    CodecWorld world,
    Container container,
    TestRuleAxis rule,
    ContextAxis context,
    BindAxis bind,
    UserAxis user,
    SynapsesAxis synapses,
    ElementsAxis elements) {
  final resolvedRule = switch (rule) {
    TestRuleAxis.allowAll => TestTissue.allowAll,
    TestRuleAxis.readOnly => TestTissue.readOnly,
    TestRuleAxis.registeredResolved => world.queueRule(),
    TestRuleAxis.registeredUnresolved =>
      throw ArgumentError('registeredUnresolved is a decode-side axis'),
  };
  final nucleus = TissueQueueNucleus.create<dynamic, TissueQueue<dynamic>>(
      capacity: 3,
      container: container,
      context: contextOf(context),
      testRule: resolvedRule,
      synapses: synapsesOf(synapses),
      bind: bind == BindAxis.none ? null : world.cell(CodecWorld.bindId),
      user: userOf(user));
  return TissueQueue.fromNucleus(nucleus,
      elements: elementsOfList(world, elements));
}

Tissue<dynamic> _buildValue(
    CodecWorld world,
    Container container,
    TestRuleAxis rule,
    ContextAxis context,
    BindAxis bind,
    UserAxis user,
    SynapsesAxis synapses,
    ElementsAxis elements) {
  final resolvedRule = switch (rule) {
    TestRuleAxis.allowAll => TestTissue.allowAll,
    TestRuleAxis.readOnly => TestTissue.readOnly,
    TestRuleAxis.registeredResolved => world.valueRule(),
    TestRuleAxis.registeredUnresolved =>
      throw ArgumentError('registeredUnresolved is a decode-side axis'),
  };
  final nucleus = TissueValueNucleus.create<dynamic, TissueValue<dynamic>>(
      container: container,
      context: contextOf(context),
      testRule: resolvedRule,
      synapses: synapsesOf(synapses),
      bind: bind == BindAxis.none ? null : world.cell(CodecWorld.bindId),
      user: userOf(user));
  return TissueValue.fromNucleus(nucleus,
      value: elementsOfValue(world, elements));
}

List<dynamic> elementsOfList(CodecWorld world, ElementsAxis axis) =>
    switch (axis) {
      PrimitivesAxis() => [1, 'two', 3.5, true, null],
      CellsWithIdAxis() => [world.cell(CodecWorld.elementId)],
      CellWithEmptyIdAxis() => [EmptyIdCell()],
      NonEncodableElementAxis() => [Object()],
      UnresolvableCellRefAxis() => throw ArgumentError(
          'UnresolvableCellRefAxis is a decode-side axis — see ofat_test.dart'),
    };

List<MapEntry<Object, Object>> elementsOfMap(
        CodecWorld world, ElementsAxis axis) =>
    switch (axis) {
      PrimitivesAxis() => [MapEntry('a', 1), MapEntry('b', 2)],
      CellsWithIdAxis() => [
          MapEntry('cell', world.cell(CodecWorld.elementId)),
        ],
      CellWithEmptyIdAxis() => [
          MapEntry('cell', EmptyIdCell()),
        ],
      NonEncodableElementAxis() => [
          MapEntry('bad', Object()),
        ],
      UnresolvableCellRefAxis() => throw ArgumentError(
          'UnresolvableCellRefAxis is a decode-side axis — see ofat_test.dart'),
    };

dynamic elementsOfValue(CodecWorld world, ElementsAxis axis) =>
    switch (axis) {
      PrimitivesAxis() => 42,
      CellsWithIdAxis() => world.cell(CodecWorld.elementId),
      CellWithEmptyIdAxis() => EmptyIdCell(),
      NonEncodableElementAxis() => Object(),
      UnresolvableCellRefAxis() => throw ArgumentError(
          'UnresolvableCellRefAxis is a decode-side axis — see ofat_test.dart'),
    };
