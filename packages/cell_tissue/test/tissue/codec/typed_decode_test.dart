// `decodeTissueNucleus<E>` now honors `E` (Option A).
//
// Previously, `decodeTissueNucleus<int>(json)` threw a runtime `TypeError`
// at the return. Now it produces an honestly-typed nucleus, and a mismatched
// element raises a clean `TissueNucleusDecodeError` (a decode error, not a TypeError).

@Tags(['codec'])
library;

import 'dart:collection';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group("typed decodes", () {
    test('decodeTissueNucleus<int> on [1, 2, 3] returns an int nucleus', () {
      final nucleus = decodeTissueNucleus<int>(
          TissueList<int>.of([1, 2, 3]).toJson());
      expect(nucleus, isA<TissueNucleusBase<int, Iterable<int>, Tissue<int>>>());
      final store = nucleus.container.store;
      expect(store, isA<List<int>>());
      expect((store as List).first, isA<int>());
    });

    test('decodeTissueNucleus<int> on [1, "two", 3] throws decode error', () {
      final wire = TissueList<Object>.of([1, 'two', 3]).toJson();
      expect(
          () => decodeTissueNucleus<int>(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('decodeTissueNucleus<String> on strings works', () {
      final nucleus = decodeTissueNucleus<String>(
          TissueList<String>.of(['a', 'b']).toJson());
      expect(nucleus.container.store, isA<List<String>>());
    });

    test('typed map values: decodeTissueNucleus<int> on a map wire works', () {
      final wire = (TissueMap<String, int>()..['x'] = 1).toJson();
      final nucleus = decodeTissueNucleus<int>(wire);
      expect(nucleus, isA<TissueMapNucleus<dynamic, int>>());
      final entries = (nucleus.container.store as MapStore)
          .entries
          .cast<MapEntry<dynamic, int>>();
      expect(entries.single.key, 'x');
      expect(entries.single.value, isA<int>());
    });

    test('typed set, queue, and value decodes work', () {
      final set = decodeTissueNucleus<int>(TissueSet<int>.of([1, 2]).toJson());
      expect(set.container.store, isA<Set<int>>());

      final queue = decodeTissueNucleus<int>(
          TissueQueue<int>.of([1, 2], capacity: 3).toJson());
      expect(queue.container.store, isA<ListQueue<int>>());
      expect((queue as TissueQueueNucleus<int>).capacity, 3);

      final value = decodeTissueNucleus<int>(TissueValue<int>(7).toJson());
      expect((value.container.store as ValueContainer).value, isA<int>());
    });

    test('dynamic decode is unchanged (regression guard)', () {
      final wire = TissueList<Object>.of([1, 'two']).toJson();
      final nucleus = decodeTissueNucleus(wire);
      expect(nucleus, isA<TissueNucleusBase<dynamic, dynamic, dynamic>>());
      expect(nucleus.container.store, [1, 'two']);
    });

    test('empty element lists work for all five kinds with a concrete E', () {
      expect(
          decodeTissueNucleus<int>(TissueList<int>.of([]).toJson()).container.store,
          isEmpty);
      expect(
          decodeTissueNucleus<int>(TissueSet<int>.of([]).toJson()).container.store,
          isEmpty);
      expect(
          decodeTissueNucleus<int>(TissueQueue<int>.of([], capacity: 2).toJson())
              .container
              .store,
          isEmpty);
      final map = decodeTissueNucleus<int>(
          (TissueMap<String, int>()..remove('x')).toJson());
      expect(map.container.store, isEmpty);
    });

    test('decodeTissueNucleus<Never> on empty input succeeds; non-empty throws',
        () {
      final empty = decodeTissueNucleus<Never>(
          TissueList<int>.of([]).toJson());
      expect(empty.container.store, isEmpty);

      expect(
          () => decodeTissueNucleus<Never>(TissueList<int>.of([1]).toJson()),
          throwsA(isA<TissueNucleusDecodeError>()));
    });

    test('TissueNucleusList.fromJson path works with typed elements', () {
      final json = TissueList<int>.of([1, 2]).toJson();
      final decoded = TissueList<int>.fromJson(json);
      expect(decoded.toList(), [1, 2]);
    });
  });

  group("_jsonDecodeValue<E> fast path is pinned", () {
    test('dynamic E round-trips a nested map deep-equal', () {
      final source = TissueList<Map<String, Object?>>.of([
        {
          'a': {
            'b': 1,
          },
        },
      ]);
      final wire = source.toJson();
      final decoded = decodeTissueNucleus(wire);
      expect(decoded.container.store, [
        {
          'a': {
            'b': 1,
          },
        },
      ]);
    });

    test('concrete Map E raises TissueNucleusDecodeError (fast path pinned)',
        () {
      // JSON maps are `Map<String, Object?>` at runtime, so they never
      // satisfy `is Map<String, int>` — the pinned behavior is a clean
      // decode error, not silent coercion.
      final source = TissueList<Map<String, Object?>>.of([
        {
          'k': 1,
        },
      ]);
      final wire = source.toJson();
      expect(
          () => decodeTissueNucleus<Map<String, int>>(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });
  });
}
