// wire-document mutators with structural classification.

import 'package:cell_tissue/cell_tissue.dart';

/// A wire mutation. [structural] mutations must raise
/// `TissueNucleusDecodeError` in both modes; non-structural ones may still
/// decode successfully.
class Mutation {
  const Mutation(this.name, this.structural, this.apply);

  final String name;
  final bool structural;
  final void Function(Map<String, dynamic> wire) apply;
}

/// The mutation catalog (names are logged on failure). Mutations that touch
/// `config`/`governance` recreate the section when an earlier mutation
/// removed it — the dropConfig mutation alone already guarantees structural
/// failure.
final List<Mutation> mutations = [
  Mutation('dropVersion', true,
      (w) => w.remove('__nucleus__')),
  Mutation('replaceVersion-1.9.9', true, (w) => w['__nucleus__'] = '1.9.9'),
  Mutation('replaceVersion-2.0.0', true, (w) => w['__nucleus__'] = '2.0.0'),
  Mutation('replaceKind-unknown', true, (w) => w['kind'] = 'unknown'),
  Mutation('dropKind', true, (w) => w.remove('kind')),
  Mutation('dropConfig', true, (w) => w.remove('config')),
  Mutation('replaceElements-string', true, (w) => w['elements'] = 'not-a-list'),
  Mutation('replaceElements-num', true, (w) => w['elements'] = 7),
  Mutation('replaceCapacity-string', true,
      (w) => _withConfig(w)['capacity'] = 'many'),
  Mutation('replaceCapacity-minus5', true,
      (w) => _withConfig(w)['capacity'] = -5),
  Mutation('replaceSynapses-custom', true,
      (w) => _withConfig(w)['synapses'] = 'custom'),
  Mutation('replaceCellId-num', true,
      (w) => _replaceCellId(w, 42)),
  Mutation('deepNest', true, (w) => w['elements'] = _deepList(1001)),
  Mutation('addRandomKey', false, (w) => w['__future_key__'] = true),
  Mutation('replaceRuleTag-missing', false,
      (w) => _withGovernance(w)['testRule'] = {'tag': 'registered:missing'}),
];

Map<dynamic, dynamic> _withConfig(Map<String, dynamic> wire) {
  final config = wire['config'];
  if (config is! Map) {
    wire['config'] = <dynamic, dynamic>{};
  }
  return wire['config'] as Map<dynamic, dynamic>;
}

Map<dynamic, dynamic> _withGovernance(Map<String, dynamic> wire) {
  final governance = wire['governance'];
  if (governance is! Map) {
    wire['governance'] = <dynamic, dynamic>{};
  }
  return wire['governance'] as Map<dynamic, dynamic>;
}

void _replaceCellId(Map<String, dynamic> wire, Object value) {
  final elements = wire['elements'];
  if (elements is List && elements.isNotEmpty) {
    for (final element in elements) {
      if (element is Map && element.containsKey('__cell__')) {
        element['__cell__'] = value;
        return;
      }
    }
  }
}

Object? _deepList(int depth) {
  Object? value = 1;
  for (var i = 0; i < depth; i++) {
    value = [value];
  }
  return value;
}

/// A valid wire whose first cell element (if any) is a resolvable cell id.
Map<String, dynamic> validWireWithCell() {
  final cell = ValueCell<int>(initial: 1);
  final tissue = TissueList<Cell>.of([cell]);
  return tissue.toJson();
}
