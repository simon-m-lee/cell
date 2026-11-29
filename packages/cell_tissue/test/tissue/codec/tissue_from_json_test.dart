// Tests for the generic `Tissue.fromJson` factory.
//
// The factory decodes any shape-specific wire (list/set/map/queue/value)
// into a generic `Tissue<E>`: elements are preserved as an iterable, the
// wire's governance (testRule/context) is applied, and the documented
// override surface (testRule/context/bind/user/elements) wins over the
// wire. Generic-typed lenient fallbacks are adapted to the wire shape so
// they survive the shape-specific nucleus in the decoder.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group('Tissue.fromJson — decode basics', () {
    test('decodes a list wire into a generic Tissue with the wire elements',
        () {
      final wire = TissueList<int>.of([1, 2, 3]).toJson();
      final tissue = Tissue<int>.fromJson(wire);
      expect(tissue, isA<Tissue<int>>());
      expect(tissue, isNot(isA<TissueList<int>>()));
      expect(tissue.toList(), [1, 2, 3]);
    });

    test('preserves the wire testRule', () {
      final wire = TissueList<int>.of([1]).toJson();
      expect(
          identical(Tissue<int>.fromJson(wire).validate, TestTissue.allowAll),
          isTrue);

      final readOnlyWire =
          TissueList<int>.of([1], testRule: TestTissue.readOnly as dynamic)
              .toJson();
      expect(
          identical(
              Tissue<int>.fromJson(readOnlyWire).validate, TestTissue.readOnly),
          isTrue);
    });

    test('preserves the wire context', () {
      final systemWire = TissueList<int>.of([1]).toJson();
      expect(
          identical(Tissue<int>.fromJson(systemWire).context, Context.system),
          isTrue);

      final customWire = TissueList.create<int, TissueList<int>>(
              elements: [1], context: Context(type: 'T', identity: 'fixture'))
          .toJson();
      final decoded = Tissue<int>.fromJson(customWire);
      expect(decoded.context.type, 'T');
      expect(decoded.context.identity, 'fixture');
    });

    test('decodes every shape-specific wire kind', () {
      final setWire = TissueSet<int>.of({5, 6}).toJson();
      expect(Tissue<int>.fromJson(setWire).toList(), containsAll([5, 6]));

      final mapWire = TissueMap<String, int>.fromEntries([
        MapEntry('a', 1),
        MapEntry('b', 2),
      ]).toJson();
      expect(Tissue<dynamic>.fromJson(mapWire).toList(), containsAll([1, 2]));

      final queueWire = TissueQueue<int>.of([9, 8]).toJson();
      expect(Tissue<int>.fromJson(queueWire).toList(), [9, 8]);

      final valueWire = TissueValue<int>(7).toJson();
      expect(Tissue<int>.fromJson(valueWire).toList(), [7]);
    });

    test('resolves cell elements through the resolver', () {
      // The generic Tissue projects Cell elements to their unmodifiable
      // deputies during iteration (deep-immutability default), so identity
      // is observed through the deputy: same id, read-only surface.
      final cell = ValueCell<int>(initial: 1);
      final wire = TissueList<Cell>.of([cell]).toJson();
      final decoded = Tissue<Cell>.fromJson(wire,
          cellResolver: TissueResolver((id) => id == cell.id ? cell : null));
      final element = decoded.toList().single;
      expect(element.id, cell.id);
      expect(element, isA<Unmodifiable>());
    });

    test('unresolved cell elements become null (nullable E)', () {
      final cell = ValueCell<int>(initial: 1);
      final wire = TissueList<Cell>.of([cell]).toJson();
      final decoded = Tissue<Cell?>.fromJson(wire);
      expect(decoded.toList(), [null]);
    });
  });

  group('Tissue.fromJson — rule handling', () {
    Map<String, dynamic> missingRuleWire() {
      final wire = TissueList<int>.of([1]).toJson();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:missing';
      return wire;
    }

    test('a registered rule on the wire resolves and stays usable', () {
      final rule = TestTissue<dynamic, TissueList<dynamic>>(
          (v, {host, arguments, user}) => v is int && v >= 0);
      TissueNucleusGovernanceRegistry.register('fromJsonRule', rule);
      addTearDown(TissueNucleusGovernanceRegistry.forceReset);

      final wire = TissueList<int>.of([1]).toJson();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:fromJsonRule';
      final decoded = Tissue<int>.fromJson(wire);
      expect(decoded.toList(), [1]);
      expect(decoded.validate.call(5, host: decoded), isTrue);
      expect(decoded.validate.call(-1, host: decoded), isFalse);
    });

    test('testRule override wins over the wire', () {
      final override =
          TestTissue<int, Tissue<int>>((v, {host, arguments, user}) => v == 42);
      final wire = TissueList<int>.of([1]).toJson();
      final decoded = Tissue<int>.fromJson(wire, testRule: override);
      expect(identical(decoded.validate, override), isTrue);
      expect(decoded.validate.call(42, host: decoded), isTrue);
      expect(decoded.validate.call(1, host: decoded), isFalse);
    });

    test('nucleusNullTestRule override widens to allowAll', () {
      final readOnlyWire =
          TissueList<int>.of([1], testRule: TestTissue.readOnly as dynamic)
              .toJson();
      final decoded =
          Tissue<int>.fromJson(readOnlyWire, testRule: nucleusNullTestRule);
      expect(identical(decoded.validate, TestTissue.allowAll), isTrue);
    });

    test('strict mode throws on an unresolvable rule', () {
      expect(() => Tissue<int>.fromJson(missingRuleWire()),
          throwsA(isA<TissueNucleusDecodeError>()));
    });

    test('lenient mode falls back to readOnly and reports the skip', () {
      final skipped = <String>[];
      final decoded = Tissue<int>.fromJson(missingRuleWire(),
          lenient: true, onSkipped: skipped.addAll);
      expect(identical(decoded.validate, TestTissue.readOnly), isTrue);
      expect(skipped, ['testRule']);
    });

    test('a custom generic lenient fallback is used and stays identical', () {
      final fallback =
          TestTissue<int, Tissue<int>>((v, {host, arguments, user}) => v > 0);
      final decoded = Tissue<int>.fromJson(missingRuleWire(),
          lenient: true, lenientFallbackTestRule: fallback);
      expect(identical(decoded.validate, fallback), isTrue);
      expect(decoded.validate.call(5, host: decoded), isTrue);
      expect(decoded.validate.call(-5, host: decoded), isFalse);
    });

    test('a custom generic lenient fallback works for every wire kind', () {
      final fallback = TestTissue<int, Tissue<int>>(
          (v, {host, arguments, user}) => v is int);
      final kinds = <String, Map<String, dynamic>>{
        'list': TissueList<int>.of([1]).toJson(),
        'set': TissueSet<int>.of({1}).toJson(),
        'map': TissueMap<String, int>.fromEntries([MapEntry('a', 1)]).toJson(),
        'queue': TissueQueue<int>.of([1]).toJson(),
        'value': TissueValue<int>(1).toJson(),
      };
      for (final entry in kinds.entries) {
        ((entry.value['governance'] as Map)['testRule'] as Map)['tag'] =
            'registered:missing';
        final decoded = Tissue<int>.fromJson(entry.value,
            lenient: true, lenientFallbackTestRule: fallback);
        expect(decoded.validate.call(1, host: decoded), isTrue,
            reason: entry.key);
      }
    });

    test('overrides suppress the onSkipped report', () {
      final override =
          TestTissue<int, Tissue<int>>((v, {host, arguments, user}) => true);
      final skippedRule = <String>[];
      Tissue<int>.fromJson(missingRuleWire(),
          lenient: true, testRule: override, onSkipped: skippedRule.addAll);
      expect(skippedRule, isEmpty);

      final skippedUser = <String>[];
      Tissue<int>.fromJson(missingRuleWire(),
          lenient: true, user: (1,), onSkipped: skippedUser.addAll);
      expect(skippedUser, isEmpty);
    });
  });

  group('Tissue.fromJson — overrides', () {
    final wire = TissueList<int>.of([1, 2, 3]).toJson();

    test('context override wins', () {
      final pulse = PulseContext(actor: 'tester', reason: 'fromJson');
      final decoded = Tissue<int>.fromJson(wire, context: pulse);
      expect(identical(decoded.context, pulse), isTrue);
    });

    test('elements override replaces the wire elements', () {
      final decoded = Tissue<int>.fromJson(wire, elements: [9, 9]);
      expect(decoded.toList(), [9, 9]);
    });

    test('nucleusNullElements reconstructs an empty tissue', () {
      final decoded = Tissue<int>.fromJson(wire, elements: nucleusNullElements);
      expect(decoded, isEmpty);
    });

    test('bind overrides decode without errors', () {
      final upstream = ValueCell<int>(initial: 1);
      final decoded = Tissue<int>.fromJson(wire, bind: upstream);
      expect(decoded.toList(), [1, 2, 3]);

      final stripped = Tissue<int>.fromJson(wire, bind: nucleusNullBind);
      expect(stripped.toList(), [1, 2, 3]);
    });

    test('user overrides decode without errors', () {
      expect(Tissue<int>.fromJson(wire, user: (7,)).toList(), [1, 2, 3]);
      expect(Tissue<int>.fromJson(wire, user: nucleusNullUser).toList(),
          [1, 2, 3]);
    });
  });

  group('Tissue.fromJson — error surface', () {
    test('a document without __nucleus__ throws TissueNucleusDecodeError', () {
      expect(() => Tissue<int>.fromJson({'kind': 'list'}),
          throwsA(isA<TissueNucleusDecodeError>()));
    });

    test('an unsupported wire version throws TissueNucleusDecodeError', () {
      final wire = TissueList<int>.of([1]).toJson()..['__nucleus__'] = '2.0.0';
      expect(
          () => Tissue<int>.fromJson(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', '__nucleus__')));
    });

    test('a non-map json argument is rejected by the parameter type', () {
      // The factory signature is `Map<String, dynamic> json`; a non-map
      // argument fails at the parameter boundary, before the body runs.
      expect(() => Tissue<int>.fromJson('not-a-map' as dynamic),
          throwsA(isA<TypeError>()));
    });

    test('a lenient wire carrying __skipped__ decodes and reports it', () {
      final good = ValueCell<int>(initial: 1);
      final wire = TissueList<Cell>.of([
        _EmptyIdCell(),
        good,
      ]).toJson(lenient: true);
      expect(wire['__skipped__'], ['elements']);

      final skipped = <String>[];
      final decoded = Tissue<Cell>.fromJson(wire,
          lenient: true,
          cellResolver: TissueResolver((id) => id == good.id ? good : null),
          onSkipped: skipped.addAll);
      // The dropped (empty-id) element was removed at encode time; the
      // remaining element resolves to the live cell's deputy.
      expect(decoded.toList(), [isA<Cell>()]);
      expect(decoded.single.id, good.id);
      expect(skipped, contains('elements'));
    });
  });
}

/// A cell whose id is empty — the strict-encode gate.
class _EmptyIdCell extends ValueCell<int> {
  _EmptyIdCell() : super(initial: 1);

  @override
  String get id => '';
}
