// Case generators: baseline, OFAT, and pairwise matrices.
//
// Generators yield *specs*, not fixtures: the registry and cell caches must
// be per-test state, so each spec is built against a fresh [CodecWorld]
// inside the test body.

import 'axes.dart';
import 'fixtures.dart' as fixtures;
import 'world.dart';

/// One matrix case: a name plus the parameter tuple. Call [build] with a
/// fresh world inside the test body.
class MatrixCase {
  final String name;
  final KindAxis kind;
  final ContainerAxis? container;
  final ContextAxis context;
  final TestRuleAxis rule;
  final BindAxis bind;
  final UserAxis user;
  final SynapsesAxis synapses;
  final ElementsAxis elements;

  MatrixCase({
    required this.kind,
    this.container,
    this.context = ContextAxis.system,
    this.rule = TestRuleAxis.allowAll,
    this.bind = BindAxis.none,
    this.user = UserAxis.absent,
    this.synapses = SynapsesAxis.enabled,
    this.elements = const PrimitivesAxis(),
  }) : name = [
          kind.name,
          container?.name ?? 'default',
          'ctx=${context.name}',
          'rule=${rule.name}',
          'bind=${bind.name}',
          'user=${user.name}',
          'syn=${synapses.name}',
          'elems=${elements.runtimeType}',
        ].join('×');

  fixtures.Fixture build(CodecWorld world) => fixtures.build(
      world: world,
      kind: kind,
      container: container,
      context: context,
      rule: rule,
      bind: bind,
      user: user,
      synapses: synapses,
      elements: elements);
}

/// The container variants valid for [kind] — the partition that keeps the
/// matrix honest (`growableTrue` only ever combines with `list`, etc.).
Iterable<ContainerAxis> containersForKind(KindAxis kind) => switch (kind) {
      KindAxis.list => [
          ContainerAxis.growableTrue,
          ContainerAxis.growableFalse,
        ],
      KindAxis.set => [ContainerAxis.set, ContainerAxis.identitySet],
      KindAxis.map => [ContainerAxis.map, ContainerAxis.identityMap],
      KindAxis.queue => [ContainerAxis.queue],
      KindAxis.value => [ContainerAxis.value, ContainerAxis.finalValue],
    };

/// The element axes that apply to [kind]. All five apply to every kind;
/// the fixture builder adapts the payload per shape.
Iterable<ElementsAxis> elementAxesForKind(KindAxis kind) => const [
      PrimitivesAxis(),
      CellsWithIdAxis(),
      CellWithEmptyIdAxis(),
      UnresolvableCellRefAxis(),
      NonEncodableElementAxis(),
    ];

/// The 5 kinds × 2 containers baseline (10 cases), everything else at
/// defaults. All cells must pass with `StrictOk` / `LenientOk({})`.
Iterable<MatrixCase> baselineCases() sync* {
  for (final kind in KindAxis.values) {
    for (final container in containersForKind(kind)) {
      yield MatrixCase(kind: kind, container: container);
    }
  }
}

/// One-axis-at-a-time perturbations of the baseline. Every perturbation
/// of every baseline cell is emitted as its own case. The baseline element
/// axis ([PrimitivesAxis]) is skipped — it is the baseline itself.
///
/// Decode-side axes (`registeredUnresolved`, `unresolvableId`,
/// `unresolvableCellRef`) are *not* generated here: they perturb the wire,
/// not the tissue. They are covered by dedicated tests in `ofat_test.dart`
/// (see the `decode-side perturbations` group), keeping the generic runner
/// encode+decode symmetric.
Iterable<MatrixCase> ofatCases() sync* {
  for (final baseline in baselineCases()) {
    for (final context in ContextAxis.values) {
      if (context == ContextAxis.system) continue;
      yield MatrixCase(kind: baseline.kind, context: context);
    }
    for (final rule in TestRuleAxis.values) {
      if (rule == TestRuleAxis.allowAll || rule == TestRuleAxis.registeredUnresolved) {
        continue;
      }
      yield MatrixCase(kind: baseline.kind, rule: rule);
    }
    for (final bind in BindAxis.values) {
      if (bind == BindAxis.none || bind == BindAxis.unresolvableId) continue;
      yield MatrixCase(kind: baseline.kind, bind: bind);
    }
    for (final user in UserAxis.values) {
      if (user == UserAxis.absent) continue;
      yield MatrixCase(kind: baseline.kind, user: user);
    }
    for (final synapses in SynapsesAxis.values) {
      if (synapses == SynapsesAxis.enabled) continue;
      yield MatrixCase(kind: baseline.kind, synapses: synapses);
    }
    for (final elements in elementAxesForKind(baseline.kind)) {
      if (elements is PrimitivesAxis) continue;
      if (elements is UnresolvableCellRefAxis) continue; // decode-side
      yield MatrixCase(kind: baseline.kind, elements: elements);
    }
  }
}

/// A small curated pairwise cover across (kind, context, rule, bind).
///
/// Full all-pairs is deferred; these ~24 cases target the interaction risk
/// identified in the review (governance resolution with an unusual context /
/// bind) while keeping the suite fast.
Iterable<MatrixCase> pairwiseCases() sync* {
  for (final kind in KindAxis.values) {
    for (final rule in [TestRuleAxis.readOnly, TestRuleAxis.registeredResolved]) {
      yield MatrixCase(
          kind: kind,
          context: ContextAxis.customFull,
          rule: rule,
          bind: BindAxis.resolvable);
      yield MatrixCase(
          kind: kind, context: ContextAxis.pulse, rule: rule);
    }
    yield MatrixCase(
        kind: kind,
        context: ContextAxis.customNonEncodable,
        rule: TestRuleAxis.registeredResolved,
        bind: BindAxis.resolvable);
    yield MatrixCase(
        kind: kind,
        context: ContextAxis.customFull,
        bind: BindAxis.resolvable);
    yield MatrixCase(
        kind: kind,
        context: ContextAxis.pulse,
        rule: TestRuleAxis.readOnly);
  }
}
