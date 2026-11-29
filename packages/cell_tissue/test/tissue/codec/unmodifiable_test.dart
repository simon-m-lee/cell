// unmodifiable views and test-rule honesty.
//
// Implementation note:
// - `.unmodifiable` views build a nucleus with `principal: source` and NO
//   local testRule — they inherit the source's rule. Encoding such a view as
//   `readOnly` is the documented flattening (the rule was never the view's
//   own fact).
// - A user CAN pass a hand-built nucleus with a LOCAL rule to the public
//   `UnmodifiableTissue` factory. Encoding that view as `readOnly` would
//   silently drop the local validation — so the encoder now fails closed:
//   strict throws `TissueNucleusNotSerializable('testRule')`, lenient
//   records `'testRule'` in `__skipped__` and collapses to `readOnly`.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group("unmodifiable rule semantics", () {
    test('.unmodifiable view of an allowAll source encodes as readOnly', () {
      final wire = TissueList<int>.of([1, 2]).unmodifiable.toJson();
      expect(wire['governance']['testRule'], {'tag': 'readOnly'});
      expect(wire.containsKey('__skipped__'), isFalse);
    });

    test('.unmodifiable view flattens an inherited registered rule '
        '(documented flattening, no throw)', () {
      final rule = TestTissue<int, TissueList<int>>(
          (v, {host, arguments, user}) => true);
      TissueNucleusGovernanceRegistry.register('ok', rule as dynamic);
      addTearDown(TissueNucleusGovernanceRegistry.forceReset);
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          testRule: rule as dynamic);
      final source = TissueList.fromNucleus(nucleus, elements: [1]);
      final wire = source.unmodifiable.toJson();
      expect(wire['governance']['testRule'], {'tag': 'readOnly'});
      expect(wire.containsKey('__skipped__'), isFalse);
    });

    test('a local rule on an unmodifiable nucleus throws in strict mode', () {
      final rule = TestTissue<int, TissueList<int>>(
          (v, {host, arguments, user}) => v > 0);
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          testRule: rule as dynamic);
      final view = UnmodifiableTissue<int>([1],
          nucleus: nucleus, unmodifiableElement: true);
      expect(
          () => view.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'testRule')));
    });

    test('a local rule on an unmodifiable nucleus collapses with a trail '
        'in lenient mode', () {
      final rule = TestTissue<int, TissueList<int>>(
          (v, {host, arguments, user}) => v > 0);
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          testRule: rule as dynamic);
      final view = UnmodifiableTissue<int>([1],
          nucleus: nucleus, unmodifiableElement: true);
      final wire = view.toJson(lenient: true);
      expect(wire['governance']['testRule'], {'tag': 'readOnly'});
      expect(wire['__skipped__'], ['testRule']);
    });

    test('a local readOnly rule encodes as readOnly without a trail', () {
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          testRule: TestTissue.readOnly as dynamic);
      final view = UnmodifiableTissue<int>([1],
          nucleus: nucleus, unmodifiableElement: true);
      final wire = view.toJson();
      expect(wire['governance']['testRule'], {'tag': 'readOnly'});
      expect(wire.containsKey('__skipped__'), isFalse);
    });

    test('decoding a readOnly wire yields TestTissue.readOnly (unchanged)',
        () {
      final wire = TissueList<int>.of([1]).unmodifiable.toJson();
      final decoded = decodeTissueNucleus(wire);
      expect(identical(decoded.testRule, TestTissue.readOnly), isTrue);
    });
  });

  group('deputy and unmodifiable flattening (ported from legacy suite)', () {
    test('serialising a deputy flattens to a standalone tissue', () async {
      final source = TissueList<int>.of([1, 2, 3]);
      final deputy = await source.deputy(testRule: TestTissue.readOnly);
      final json = deputy.toJson();
      expect(json['governance']['testRule'], {'tag': 'readOnly'});
      final decoded = TissueList<int>.fromJson(json);
      expect(decoded.toList(), [1, 2, 3]);
      expect(decoded.validate, same(TestTissue.readOnly));
      // Standalone: the decoded tissue does not share the source's state.
      source.add(4);
      expect(decoded.length, 3);
    });

    test('serialising an unmodifiable view produces a readOnly tissue',
        () async {
      final source = TissueList<int>.of([1, 2]);
      final view = source.unmodifiable;
      final json = view.toJson();
      expect(json['governance']['testRule'], {'tag': 'readOnly'});
      final decoded = TissueList<int>.fromJson(json);
      expect(decoded.toList(), [1, 2]);
      expect(decoded.validate, same(TestTissue.readOnly));
    });

    test('unmodifiable queue round-trips as a standalone readOnly queue',
        () async {
      final source = TissueQueue<int>.of([1, 2, 3]);
      final view = source.unmodifiable;
      final json = view.toJson();
      expect(json['kind'], 'queue');
      expect(json['governance']['testRule'], {'tag': 'readOnly'});
      final decoded = TissueQueue<int>.fromJson(json);
      expect(decoded.toList(), [1, 2, 3]);
      expect(decoded.validate, same(TestTissue.readOnly));
    });
  });
}
