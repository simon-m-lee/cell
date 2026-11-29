// every `nucleusNull*` sentinel must implement its documented
// semantics, and the sentinel must be distinguishable from `null`.
//
// `nucleusNullContainer` previously (it behaved like `null` instead of
// resetting to the framework default) and wired `nucleusNullElements` into
// the List/Set/Queue factories. This file pins all seven sentinels.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group("sentinel semantics", () {
    test('nucleusNullTestRule widens to allowAll; null keeps the wire rule',
        () {
      final wire = TissueList<int>.of([1]).toJson();
      final widened =
          TissueList<int>.fromJson(wire, testRule: nucleusNullTestRule);
      expect(widened.validate, same(TestTissue.allowAll));

      final kept = TissueList<int>.fromJson(wire, testRule: null);
      expect(kept.validate, same(TestTissue.allowAll)); // wire said allowAll
    });

    test('nucleusNullBind strips the bind; null keeps the wire bind', () {
      final upstream = ValueCell<int>(initial: 1);
      final wire = TissueList<int>.of([1], bind: upstream).toJson();
      final stripped = TissueList<int>.fromJson(wire, bind: nucleusNullBind);
      expect(stripped.toJson()['governance']['bind'], isNull);

      final kept = TissueList<int>.fromJson(wire,
          bind: null,
          cellResolver:
              TissueResolver((id) => id == upstream.id ? upstream : null));
      expect(kept.toJson()['governance']['bind'], upstream.id);
    });

    test('nucleusNullContainer resets growableFalse list to growableTrue', () {
      final wire = TissueList<int>.of([1], growable: false).toJson();
      expect(wire['config']['container'], 'growableFalse');
      final back =
          TissueList<int>.fromJson(wire, container: nucleusNullContainer);
      expect(back.toJson()['config']['container'], 'growableTrue');

      final kept = TissueList<int>.fromJson(wire, container: null);
      expect(kept.toJson()['config']['container'], 'growableFalse');
    });

    test('nucleusNullContainer resets identitySet set to set', () {
      final wire = TissueSet<int>.fromNucleus(
          TissueSetNucleus.create<int, TissueSet<int>>(
              container: Container.identitySet),
          elements: [1]).toJson();
      final back =
          TissueSet<int>.fromJson(wire, container: nucleusNullContainer);
      expect(back.toJson()['config']['container'], 'set');
    });

    test('nucleusNullContainer resets identityMap map to map', () {
      final json = (TissueMap<String, int>()..['a'] = 1).toJson();
      final wire =
          TissueMap<String, int>.fromJson(json, identity: true).toJson();
      expect(wire['config']['container'], 'identityMap');
      final back = TissueMap<String, int>.fromJson(wire,
          container: nucleusNullContainer);
      expect(back.toJson()['config']['container'], 'map');
    });

    test('nucleusNullContainer on queue and value is an idempotent default',
        () {
      final queueWire = TissueQueue<int>.of([1], capacity: 2).toJson();
      final queue =
          TissueQueue<int>.fromJson(queueWire, container: nucleusNullContainer);
      expect(queue.toJson()['config']['container'], 'queue');

      final valueWire = TissueValue<int>.fromNucleus(
              TissueValueNucleus.create<int, TissueValue<int>>(
                  container: Container.finalValue),
              value: 7)
          .toJson();
      final value =
          TissueValue<int>.fromJson(valueWire, container: nucleusNullContainer);
      expect(value.toJson()['config']['container'], 'value');
    });

    test('nucleusNullUser strips metadata; null keeps the wire user', () {
      final wire = TissueList.create<int, TissueList<int>>(
          elements: [1], user: ('audit',)).toJson();
      final stripped = TissueList<int>.fromJson(wire, user: nucleusNullUser);
      expect(stripped.toJson()['user'], isNull);

      final kept = TissueList<int>.fromJson(wire, user: null);
      expect(kept.toJson()['user'], ['audit']);
    });

    test('nucleusNullElements reconstructs empty collections', () {
      final listWire = TissueList<int>.of([1, 2]).toJson();
      expect(
          TissueList<int>.fromJson(listWire, elements: nucleusNullElements)
              .toList(),
          isEmpty);

      final setWire = TissueSet<int>.of([1, 2]).toJson();
      expect(
          TissueSet<int>.fromJson(setWire, elements: nucleusNullElements)
              .toList(),
          isEmpty);

      final queueWire = TissueQueue<int>.of([1, 2], capacity: 4).toJson();
      expect(
          TissueQueue<int>.fromJson(queueWire, elements: nucleusNullElements)
              .toList(),
          isEmpty);

      final mapWire = (TissueMap<String, int>()..['a'] = 1).toJson();
      expect(
          TissueMap<String, int>.fromJson(mapWire, entries: nucleusNullElements)
              .isEmpty,
          isTrue);
    });

    test('nucleusNullCapacity reconstructs an unlimited queue', () {
      final wire = TissueQueue<int>.of([1], capacity: 3).toJson();
      final unlimited =
          TissueQueue<int>.fromJson(wire, capacity: nucleusNullCapacity);
      expect(unlimited.toJson()['config']['capacity'], isNull);

      final kept = TissueQueue<int>.fromJson(wire, capacity: null);
      expect(kept.toJson()['config']['capacity'], 3);
    });

    test('nucleusNullValue reconstructs a null value', () {
      final wire = TissueValue<int>(42).toJson();
      expect(TissueValue<int>.fromJson(wire, value: nucleusNullValue).value,
          isNull);

      final kept = TissueValue<int>.fromJson(wire, value: null);
      expect(kept.value, 42);
    });

    test('every sentinel is distinguishable from null', () {
      final sentinels = <Object?>[
        nucleusNullTestRule,
        nucleusNullBind,
        nucleusNullContainer,
        nucleusNullUser,
        nucleusNullElements,
        nucleusNullCapacity,
        nucleusNullValue,
      ];
      for (final sentinel in sentinels) {
        expect(identical(sentinel, null), isFalse,
            reason: '${sentinel.toString()} must not be null');
        expect(identical(sentinel, sentinel), isTrue,
            reason: '${sentinel.toString()} must be const-identical');
      }
    });
  });
}
