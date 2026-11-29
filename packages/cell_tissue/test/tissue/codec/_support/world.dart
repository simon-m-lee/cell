// Shared test world: live cells, registered rules, resolvers, and registry
// isolation for the codec matrix.

import 'package:cell_tissue/cell_tissue.dart';

/// A world of deterministic, resolvable graph objects.
///
/// * [cell] allocates one live cell per id (stable per world instance).
/// * The shape-specific `xxxRule` accessors allocate one rule per shape and
///   register it in [TissueNucleusGovernanceRegistry] under `'matrixRule'`
///   (mirroring the framework convention). Each matrix test uses a single
///   fixture, so one registration per world lifecycle is sufficient.
/// * [resolver] is the [TissueResolver] handed to the decoder.
/// * [reset] clears everything — call it in `setUp`/`tearDown`.
class CodecWorld {
  final Map<String, Cell> _cells = {};
  final Map<String, Cell> _byId = {};

  TestTissue<dynamic, TissueList<dynamic>>? _listRule;
  TestTissue<dynamic, TissueSet<dynamic>>? _setRule;
  TestTissue<Object, TissueMap<Object, Object>>? _mapRule;
  TestTissue<dynamic, TissueQueue<dynamic>>? _queueRule;
  TestTissue<dynamic, TissueValue<dynamic>>? _valueRule;

  /// The registry tag prefix used by matrix fixtures.
  static const ruleTag = 'registered:matrixRule';

  /// The bind id used by matrix fixtures.
  static const bindId = 'bind-cell-matrix';

  /// The element cell id used by matrix fixtures.
  static const elementId = 'element-cell-matrix';

  /// Returns (or creates) the live cell for the fixture key [id]. The cell's
  /// *actual* `Cell.id` (an identity-hash string) is what the wire carries,
  /// so the resolver indexes by it.
  Cell cell(String id) => _cells.putIfAbsent(id, () {
        final cell = ValueCell<int>(initial: 1);
        _byId[cell.id] = cell;
        return cell;
      });

  /// The registered list-shape rule.
  TestTissue<dynamic, TissueList<dynamic>> listRule() =>
      _listRule ??= _register(TestTissue<dynamic, TissueList<dynamic>>(
          (v, {host, arguments, user}) => true));

  /// The registered set-shape rule.
  TestTissue<dynamic, TissueSet<dynamic>> setRule() =>
      _setRule ??= _register(TestTissue<dynamic, TissueSet<dynamic>>(
          (v, {host, arguments, user}) => true));

  /// The registered map-shape rule.
  TestTissue<Object, TissueMap<Object, Object>> mapRule() =>
      _mapRule ??= _register(TestTissue<Object, TissueMap<Object, Object>>(
          (v, {host, arguments, user}) => true));

  /// The registered queue-shape rule.
  TestTissue<dynamic, TissueQueue<dynamic>> queueRule() =>
      _queueRule ??= _register(TestTissue<dynamic, TissueQueue<dynamic>>(
          (v, {host, arguments, user}) => true));

  /// The registered value-shape rule.
  TestTissue<dynamic, TissueValue<dynamic>> valueRule() =>
      _valueRule ??= _register(TestTissue<dynamic, TissueValue<dynamic>>(
          (v, {host, arguments, user}) => true));

  T _register<T extends TestTissue<dynamic, Tissue<dynamic>>>(T rule) {
    TissueNucleusGovernanceRegistry.register('matrixRule', rule);
    return rule;
  }

  /// The cell resolver for this world.
  TissueResolver get resolver => TissueResolver((id) => _byId[id]);

  /// A resolver that resolves nothing (for the unresolvable axes).
  static TissueResolver get noResolver => TissueResolver((_) => null);

  /// The governance resolver for this world.
  TissueNucleusGovernanceResolver get governance => (tag) =>
      tag == ruleTag ? TissueNucleusGovernanceRegistry.lookup(tag) : null;

  /// Clears cells, rules, and the process-global governance registry.
  void reset() {
    _cells.clear();
    _byId.clear();
    _listRule = null;
    _setRule = null;
    _mapRule = null;
    _queueRule = null;
    _valueRule = null;
    TissueNucleusGovernanceRegistry.forceReset();
  }
}
