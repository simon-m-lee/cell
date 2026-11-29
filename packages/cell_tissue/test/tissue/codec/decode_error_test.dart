// every malformed document raises `TissueNucleusDecodeError`.
// `TypeError` is never leaked from the decoder.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

Map<String, dynamic> listWire() => TissueList<int>.of([1, 2, 3]).toJson();

void main() {
  group("decoder cast failures are TissueNucleusDecodeError", () {
    test('elements: String where a List is expected (list/set/queue)', () {
      const containers = {
        'list': 'growableTrue',
        'set': 'set',
        'queue': 'queue',
      };
      for (final entry in containers.entries) {
        final wire = listWire()..['kind'] = entry.key;
        (wire['config'] as Map)['container'] = entry.value;
        wire['elements'] = 'not-a-list';
        expect(
            () => decodeTissueNucleus(wire),
            throwsA(isA<TissueNucleusDecodeError>()
                .having((e) => e.field, 'field', 'elements')),
            reason: entry.key);
      }
    });

    test('elements: 42 where a Map/List is expected (map)', () {
      final wire = listWire()..['kind'] = 'map';
      wire['config'] = {'container': 'map', 'capacity': null, 'synapses': 'enabled'};
      wire['elements'] = 42;
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });

    // NOTE: a runtime non-string key cannot reach the codec through the
    // public `Map<String, dynamic>` signature (Dart's map enforces key
    // types even under dynamic insertion, and `jsonDecode` stringifies
    // keys). The `_castOrDecodeError<String>` gates in the map/context
    // paths are defensive; they are exercised by unit coverage, not by a
    // constructible wire.

    test('decodeTissueNucleus<int> with a String element throws decode error',
        () {
      final wire = TissueList<Object>.of([1, 'two', 3]).toJson();
      expect(
          () => decodeTissueNucleus<int>(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));
    });

    test('decodeTissueNucleus (dynamic E) on mixed elements succeeds', () {
      final wire = TissueList<Object>.of([1, 'two', 3]).toJson();
      final decoded = decodeTissueNucleus(wire);
      expect((decoded.container.store as List), [1, 'two', 3]);
    });

    test('malformed config raises decode error on field config', () {
      final wire = listWire();
      wire['config'] = [];
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'config')));
    });

    test('skippedReport remains reachable after a lenient cast drop', () {
      final wire = listWire()..['kind'] = 'map';
      wire['config'] = {'container': 'map', 'capacity': null, 'synapses': 'enabled'};
      wire['elements'] = [
        [
          {
            '__cell__': 'missing-key',
          },
          1,
        ],
      ];
      final skipped = <String>[];
      final decoded = decodeTissueNucleus(wire,
          lenient: true, onSkipped: skipped.addAll);
      expect(decoded.skippedReport, isNotNull);
      expect((decoded.skippedReport!['decode'] as List).single['field'],
          'elements');
    });
  });

  group("wire validation tightening", () {
    Map<String, dynamic> queueWireWithCapacity(Object? capacity) {
      final wire = TissueQueue<int>.of([1]).toJson();
      wire['config']['capacity'] = capacity;
      return wire;
    }

    test('capacity -2 is rejected (was silently accepted)', () {
      expect(
          () => decodeTissueNucleus(queueWireWithCapacity(-2)),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'capacity')));
    });

    test('lenient mode also rejects capacity -2 (structural)', () {
      expect(
          () => decodeTissueNucleus(queueWireWithCapacity(-2), lenient: true),
          throwsA(isA<TissueNucleusDecodeError>()));
    });

    test('capacity 0 is valid (edge pin)', () {
      final decoded = decodeTissueNucleus(queueWireWithCapacity(0));
      expect(decoded, isA<TissueQueueNucleus<dynamic>>());
    });

    test('malformed testRule tag includes the offending value', () {
      final wire = listWire();
      (wire['governance'] as Map)['testRule'] = {'tag': 42};
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.message, 'message', contains('42'))));
    });

    test('version 1.0.1 is rejected (was silently accepted)', () {
      final wire = listWire()..['__nucleus__'] = '1.0.1';
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', '__nucleus__')));
    });

    test('version 1.5.0 is rejected (was silently accepted)', () {
      final wire = listWire()..['__nucleus__'] = '1.5.0';
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', '__nucleus__')));
    });

    test('version 1.0.0 still decodes (compat)', () {
      expect(() => decodeTissueNucleus(listWire()), returnsNormally);
    });
  });
}
