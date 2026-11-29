// seeded generators for valid nuclei and user values.

import 'package:cell_tissue/cell_tissue.dart';

import '../_support/world.dart';
import '_harness.dart';

/// Builds a deterministic, encodable user value with bounded depth.
Object? genUser(Rng rng, {int depth = 0}) {
  const maxDepth = 5;
  if (depth >= maxDepth) return rng.pick([1, 'leaf', true]);
  return rng.pick<Object?>([
    42,
    'label-${rng.next(1000)}',
    true,
    null,
    rng.next(100) / 10,
    <Object?>[
      for (var i = 0; i < rng.next(3) + 1; i++) genUser(rng, depth: depth + 1),
    ],
    <String, Object?>{
      'k${rng.next(100)}': genUser(rng, depth: depth + 1),
      'n': rng.next(20),
    },
  ]);
}

/// Builds a deterministic, strictly-encodable nucleus of a random kind.
/// The user slot is a positional record wrapper, so any JSON-shaped value
/// is encodable.
TissueNucleus<dynamic> genValidNucleus(int seed, CodecWorld world) {
  final rng = Rng(seed * 31 + 7);
  final kind = rng.pick(['list', 'set', 'map', 'queue', 'value']);
  final rule = rng.pick<TestTissue<dynamic, Tissue<dynamic>>>([
    TestTissue.allowAll,
    TestTissue.readOnly,
  ]);
  final userValue = rng.pick([null, genUser(rng)]);
  final Record? user = userValue == null ? null : (userValue,);
  final cell = world.cell(CodecWorld.elementId);

  switch (kind) {
    case 'list':
      final nucleus = TissueListNucleus.create<dynamic, TissueList<dynamic>>(
          testRule: rule as dynamic, user: user);
      TissueList.fromNucleus(nucleus,
          elements: [
            for (var i = 0; i < rng.next(4); i++) rng.next(10),
            cell,
          ]);
      return nucleus;
    case 'set':
      final nucleus = TissueSetNucleus.create<dynamic, TissueSet<dynamic>>(
          testRule: rule as dynamic, user: user);
      TissueSet.fromNucleus(nucleus,
          elements: [rng.next(5), rng.next(5) + 5, cell]);
      return nucleus;
    case 'queue':
      final nucleus =
          TissueQueueNucleus.create<dynamic, TissueQueue<dynamic>>(
              capacity: rng.pick([-1, 0, 3]),
              testRule: rule as dynamic,
              user: user);
      TissueQueue.fromNucleus(nucleus, elements: [rng.next(4), rng.next(9)]);
      return nucleus;
    case 'value':
      final nucleus =
          TissueValueNucleus.create<dynamic, TissueValue<dynamic>>(
              testRule: rule as dynamic, user: user);
      TissueValue.fromNucleus(nucleus, value: rng.next(7));
      return nucleus;
    default: // map
      final nucleus = TissueMapNucleus.create<dynamic, dynamic,
          TissueMap<dynamic, dynamic>>(testRule: rule as dynamic, user: user);
      TissueMap.fromNucleus(nucleus, entries: [
        MapEntry('a', rng.next(3)),
        MapEntry('b', cell),
      ]);
      return nucleus;
  }
}

/// A nucleus whose [field] is invalid for strict encode. Storage is
/// committed so the codec reaches the targeted field before failing.
TissueNucleus<dynamic> genBrokenNucleus(
    int seed, CodecWorld world, String field) {
  final valid = genValidNucleus(seed, world);
  final nucleus = switch (field) {
    'testRule' =>
      // Not registered anywhere: no tag can be produced. Typed for the list
      // shape so the factory accepts it.
      TissueListNucleus.create<dynamic, TissueList<dynamic>>(
          testRule: TestTissue<dynamic, TissueList<dynamic>>(
              (v, {host, arguments, user}) => true)),
    'user' => TissueListNucleus.create<dynamic, TissueList<dynamic>>(
        user: (() => () {},)), // closure: not JSON-encodable
    'bind' => TissueListNucleus.create<dynamic, TissueList<dynamic>>(
        bind: CellIdEmpty()), // empty id: no honest wire reference
    'elements' => TissueListNucleus.create<dynamic, TissueList<dynamic>>(),
    _ => null,
  };
  if (nucleus == null) return valid;
  TissueList.fromNucleus(
      nucleus as TissueListNucleus<dynamic>,
      elements: field == 'elements' ? [CellIdEmpty()] : [1]);
  return nucleus;
}

/// Mutates a valid wire into a structurally broken one.
Map<String, dynamic> genMalformedWire(int seed) {
  final rng = Rng(seed * 17 + 3);
  final wire = TissueList<int>.of([1, 2]).toJson();
  switch (rng.pick([0, 1, 2, 3, 4, 5])) {
    case 0:
      wire.remove('__nucleus__');
    case 1:
      wire['__nucleus__'] = '1.9.9';
    case 2:
      wire['kind'] = 'unknown';
    case 3:
      wire['elements'] = 'not-a-list';
    case 4:
      (wire['config'] as Map)['capacity'] = 'many';
    case 5:
      (wire['config'] as Map)['synapses'] = 'custom';
  }
  return wire;
}

/// A cell whose id is empty — the strict encode gate.
class CellIdEmpty extends ValueCell<int> {
  CellIdEmpty() : super(initial: 1);

  @override
  String get id => '';
}
