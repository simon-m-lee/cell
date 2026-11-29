// traversal safety.
//
// - Cycles in `user`/`elements`/`context` raise
//   `TissueNucleusNotSerializable` instead of crashing the isolate;
//   shared-but-acyclic references still encode.
// - `maxDepth` bounds container nesting on encode and decode.
//   Depth semantics: `maxDepth` counts the containers permitted along one
//   path (the top-level container is the first). Both strict and lenient
//   decode throw for structural depth, per the lenient contract.

@Tags(['codec'])
library;

import 'dart:isolate';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

/// Runs [body] in a spawned isolate and rethrows its error. Dart stack
/// overflow terminates the isolate, so pre-fix cyclic input manifests as a
/// timeout on the calling side — the strongest possible regression guard.
Future<T> _runIsolated<T>(T Function() body) => Isolate.run(body);

/// Builds [depth] nested containers around `1` (depth 1 == `[1]`).
Object? nestedList(int depth) {
  Object? value = 1;
  for (var i = 0; i < depth; i++) {
    value = [value];
  }
  return value;
}

TissueList<int> withUser(Object? user) => TissueList.create<int,
    TissueList<int>>(elements: [1], user: user as Record?);

TissueNucleus<dynamic> withUserNucleus(Object? user) {
  final nucleus = TissueListNucleus.create<dynamic, TissueList<dynamic>>(
      user: user as Record?);
  TissueList.fromNucleus(nucleus, elements: [1]);
  return nucleus;
}

TissueNucleus<dynamic> withContext(Map<String, Object?> constraints) {
  final nucleus = TissueListNucleus.create<dynamic, TissueList<dynamic>>(
      context: Context(constraints: constraints));
  TissueList.fromNucleus(nucleus, elements: [1]);
  return nucleus;
}

Map<String, dynamic> valueKindWire(Object? value) => {
      '__nucleus__': '1.0.0',
      'kind': 'value',
      'config': {
        'container': 'value',
        'capacity': null,
        'synapses': 'enabled',
      },
      'elements': value,
      'governance': {
        'testRule': {'tag': 'allowAll'},
        'context': {'__system__': true},
        'bind': null,
      },
      'user': null,
    };

void main() {
  group("cycle detection on encode", () {
    test('cyclic List in user throws (strict, field: user)', () {
      final l = <dynamic>[];
      l.add(l);
      expect(
          () => withUser((l,)).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('cyclic List in user substitutes null with a trail (lenient)', () {
      final l = <dynamic>[];
      l.add(l);
      final wire = withUser((l,)).toJson(lenient: true);
      expect(wire['user'], isNull);
      expect(wire['__skipped__'], ['user']);
    });

    test('cyclic Map in user throws (strict)', () {
      final m = <String, dynamic>{};
      m['self'] = m;
      expect(
          () => withUser((m,)).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('cyclic List as a value element throws (field: elements)', () {
      final l = <dynamic>[];
      l.add(l);
      final nucleus =
          TissueValueNucleus.create<dynamic, TissueValue<dynamic>>();
      final tissue = TissueValue.fromNucleus(nucleus, value: l);
      expect(
          () => tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('cyclic List in a context dimension throws (field: context)', () {
      final l = <dynamic>[];
      l.add(l);
      final nucleus = withContext({'self': l});
      expect(
          () => encodeTissueNucleus(nucleus),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'context')));
    });

    test('shared-but-acyclic values encode with both references', () {
      final shared = <int>[1, 2];
      final wire = withUser(([shared, shared],)).toJson();
      expect(wire['user'], [
        [
          [1, 2],
          [1, 2],
        ],
      ]);
    });

    test('shared-but-acyclic map values encode with both references', () {
      final shared = <String, int>{'k': 1};
      final wire = withUser(({
        'a': shared,
        'b': shared,
      },)).toJson();
      expect(wire['user'], [
        {
          'a': {'k': 1},
          'b': {'k': 1},
        },
      ]);
    });

    test('(1, [2, 3]) record containing a list encodes fine', () {
      final wire = withUser((1, [
        2,
        3,
      ])).toJson();
      expect(wire['user'], [
        1,
        [2, 3],
      ]);
    });

    test('(1, cyclicList) detects the cycle through the list', () {
      final l = <dynamic>[];
      l.add(l);
      expect(
          () => withUser((1, l)).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('cyclic input does not crash the isolate', () async {
      await expectLater(
          _runIsolated(() {
            final l = <dynamic>[];
            l.add(l);
            final nucleus = TissueListNucleus.create<dynamic,
                TissueList<dynamic>>(user: (l,));
            TissueList.fromNucleus(nucleus, elements: [1]);
            return encodeTissueNucleus(nucleus);
          }).timeout(const Duration(seconds: 5)),
          throwsA(isA<TissueNucleusNotSerializable>()));
    });
  });

  group("depth limiting on encode", () {
    test('10-level nested user encodes fine', () {
      final wire = withUser((nestedList(10),)).toJson();
      expect(wire['user'], isA<List<dynamic>>());
    });

    test('maxDepth: 1 permits one container', () {
      expect(
          () => encodeTissueNucleus(
              withUserNucleus((nestedList(1),)), maxDepth: 1),
          returnsNormally);
    });

    test('maxDepth: 1 rejects two containers (boundary pin)', () {
      expect(
          () => encodeTissueNucleus(
              withUserNucleus((nestedList(2),)), maxDepth: 1),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('maxDepth: 2 permits two containers', () {
      expect(
          () => encodeTissueNucleus(
              withUserNucleus((nestedList(2),)), maxDepth: 2),
          returnsNormally);
    });

    test('explicit maxDepth: 5 rejects 6 levels (parameter works)', () {
      expect(
          () => encodeTissueNucleus(
              withUserNucleus((nestedList(6),)), maxDepth: 5),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('lenient records user in __skipped__ on depth failure', () {
      final wire = encodeTissueNucleus(
          withUserNucleus((nestedList(6),)),
          lenient: true,
          maxDepth: 5);
      expect(wire['user'], isNull);
      expect(wire['__skipped__'], ['user']);
    });

    test('deep value element raises field: elements', () {
      final nucleus =
          TissueValueNucleus.create<dynamic, TissueValue<dynamic>>();
      TissueValue.fromNucleus(nucleus, value: nestedList(6));
      expect(
          () => encodeTissueNucleus(nucleus, maxDepth: 5),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('deep context dimension raises field: context', () {
      final nucleus = withContext({'deep': nestedList(6)});
      expect(
          () => encodeTissueNucleus(nucleus, maxDepth: 5),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'context')));
    });

    test('default limit still throws at 1001 levels (no stack overflow)', () {
      expect(
          () => withUser((nestedList(1001),)).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'user')));
    });
  });

  group("depth limiting on decode", () {
    test('10-level nested user decodes fine', () {
      final wire = withUser((nestedList(10),)).toJson();
      final decoded = decodeTissueNucleus(wire);
      final dynamic user = decoded.user;
      expect(user.$1, isA<List<dynamic>>());
    });

    test('maxDepth: 5 + 6-level user raises field: user', () {
      final wire = withUser((nestedList(6),)).toJson();
      expect(
          () => decodeTissueNucleus(wire, maxDepth: 5),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'user')));
    });

    test('deep elements (value kind) raises field: elements', () {
      final wire = valueKindWire(nestedList(6));
      expect(
          () => decodeTissueNucleus(wire, maxDepth: 5),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('deep context value raises field: context', () {
      final wire = TissueList<int>.of([1]).toJson();
      wire['governance']['context'] = {
        '__context__': {'constraints': nestedList(6)},
      };
      expect(
          () => decodeTissueNucleus(wire, maxDepth: 5),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'context')));
    });

    test('lenient mode still throws for structural depth', () {
      final wire = withUser((nestedList(6),)).toJson();
      expect(
          () => decodeTissueNucleus(wire, lenient: true, maxDepth: 5),
          throwsA(isA<TissueNucleusDecodeError>()));
    });

    test('caller-constructed cycle reaches the depth limit', () {
      final l = <dynamic>[];
      l.add(l);
      final wire = valueKindWire(l);
      expect(
          () => decodeTissueNucleus(wire, maxDepth: 16),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });
  });
}
