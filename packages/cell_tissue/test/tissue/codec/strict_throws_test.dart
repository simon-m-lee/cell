// Strict-mode encode gates, the lenient escape-hatch contract, and
// fail-closed lenient security — ported from the pre-restructure
// `test/src/tissue_codec/` suite into the canonical codec matrix location.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

/// A cell whose id is the empty string — exercises the `Cell.id.isEmpty`
/// serialisation gate.
class EmptyIdCell extends ValueCell<int> {
  EmptyIdCell() : super(initial: 1);

  @override
  String get id => '';
}

EphemeralPolicy policy() => EphemeralPolicy(
    onEvent: (object, {required cell, arguments, required policy, user}) =>
        (events: 0),
    onInvalidate: (nucleus) => false,
    duration: const Duration(minutes: 5));

void main() {
  group('encodeTissueNucleus strict gates', () {
    test('custom TissueReceptor throws field: receptor', () {
      final tissue = TissueList<int>.of([1],
          receptor: TissueReceptor<int, TissueList<int>>(
              (tissue, pulse, {user}) => pulse));
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'receptor')));
    });

    test('anonymous TestTissue throws field: testRule', () {
      final tissue = TissueList<int>.of([1],
          testRule: TestTissue<int, TissueList<int>>(
              (v, {host, arguments, user}) => v > 0));
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'testRule')));
    });

    test('EphemeralPolicy throws field: policy', () {
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          ephemeralPolicy: policy());
      final tissue = TissueList.fromNucleus(nucleus, elements: [1]);
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'policy')));
    });

    test('custom Container throws field: container', () {
      final custom = Container.create<int, List<int>>(
          add: (tissue, list, e) {
            list.add(e);
            return true;
          },
          remove: (tissue, list, e) => list.remove(e));
      final tissue = Tissue.create<int, List<int>, Tissue<int>>(
          container: custom, elements: [1]);
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'container')));
    });

    test('Cell element with empty id throws field: elements', () {
      final tissue = TissueList<Cell>.of([EmptyIdCell()]);
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('non-JSON element throws field: elements', () {
      final tissue = TissueList<Object>.of([Object()]);
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('bind with empty id throws field: bind', () {
      final tissue = TissueList<int>.of([1], bind: EmptyIdCell());
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'bind')));
    });

    test('non-JSON user throws field: user', () {
      final tissue = TissueList.create<int, TissueList<int>>(
          elements: [1], user: (Object(),));
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('strict encoding has no __skipped__ field', () {
      final json = TissueList<int>.of([1, 2, 3]).toJson();
      expect(json.containsKey('__skipped__'), isFalse);
    });

    test('TissueNucleusNotSerializable.toString names the lenient escape hatch',
        () {
      final nucleus = TissueListNucleus.create<int, TissueList<int>>();
      final error = TissueNucleusNotSerializable('receptor', nucleus);
      expect(error.toString(), contains('lenient: true'));
    });
  });

  group('lenient-mode security', () {
    TissueList<int> anonymousRule() => TissueList<int>.of([1],
        testRule: TestTissue<int, TissueList<int>>(
            (v, {host, arguments, user}) => v > 0));

    test('default lenientFallbackTestRule is readOnly (fail-closed)', () {
      final json = anonymousRule().toJson(lenient: true);
      expect(json['governance']['testRule'], {'tag': 'readOnly'});
      final decoded = decodeTissueNucleus(json, lenient: true);
      expect(decoded.testRule, same(TestTissue.readOnly));
    });

    test('allowAll requires an explicit opt-in', () {
      final json = anonymousRule()
          .toJson(lenient: true, lenientFallbackTestRule: TestTissue.allowAll);
      expect(json['governance']['testRule'], {'tag': 'allowAll'});
      final decoded = decodeTissueNucleus(json,
          lenient: true, lenientFallbackTestRule: TestTissue.allowAll);
      expect(decoded.testRule, same(TestTissue.allowAll));
    });

    test('strict decode of a lenient encoding does not widen permissions', () {
      final json = anonymousRule().toJson(lenient: true);
      final decoded = decodeTissueNucleus(json); // strict decode.
      expect(decoded.testRule, same(TestTissue.readOnly));
    });

    test('skippedReport is present when a rule was substituted', () {
      final json = anonymousRule().toJson(lenient: true);
      final decoded = decodeTissueNucleus(json, lenient: true);
      expect(decoded.skippedReport, isNotNull);
      expect(decoded.skippedReport!['wire'], ['testRule']);
    });

    test('unresolved registered tag in lenient decode fails closed', () {
      final json = TissueList<int>.of([1]).toJson();
      ((json['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:positiveInt';
      final decoded = decodeTissueNucleus(json, lenient: true);
      expect(decoded.testRule, same(TestTissue.readOnly));
    });
  });
}
