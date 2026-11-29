// one-factor-at-a-time (OFAT) perturbation matrix, plus the
// decode-side perturbations that cannot be expressed as tissue fixtures.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '_support/assertions.dart';
import '_support/matrix.dart';
import '_support/world.dart';

void main() {
  group('OFAT', () {
    tearDown(TissueNucleusGovernanceRegistry.forceReset);

    final cases = ofatCases().toList();
    for (final c in cases) {
      test(c.name, () {
        final world = CodecWorld();
        expectAll(c.build(world), world);
      });
    }
    test('case count is in the expected range', () {
      expect(cases.length, greaterThanOrEqualTo(100));
    });
  });

  group('OFAT — decode-side perturbations', () {
    tearDown(TissueNucleusGovernanceRegistry.forceReset);

    test('registered:missing strict throws, lenient falls back readOnly', () {
      final wire = _allowAllWire();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:missing';

      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'testRule')));

      final skipped = <String>[];
      final decoded = decodeTissueNucleus(wire,
          lenient: true, onSkipped: skipped.addAll);
      expect(decoded.testRule, same(TestTissue.readOnly));
      expect(skipped, ['testRule']);
    });

    test('unresolvable bind id decodes as null in both modes', () {
      final world = CodecWorld();
      final source = TissueList<dynamic>.of(
          [1],
          bind: world.cell(CodecWorld.bindId));
      final wire = source.toJson();
      expect(wire['governance']['bind'], isNotEmpty);

      final strict =
          decodeTissueNucleus(wire, cellResolver: CodecWorld.noResolver);
      expect(strict.bind, isNull);

      final lenient = decodeTissueNucleus(wire,
          cellResolver: CodecWorld.noResolver, lenient: true);
      expect(lenient.bind, isNull);
    });

    test('unresolvable Cell element becomes null for list (both modes)', () {
      final wire = _allowAllWire();
      wire['elements'] = [
        {
          '__cell__': 'missing-element',
        },
      ];

      final strict =
          decodeTissueNucleus(wire, cellResolver: CodecWorld.noResolver);
      expect((strict.container.store as List).single, isNull);

      final lenient = decodeTissueNucleus(wire,
          cellResolver: CodecWorld.noResolver, lenient: true);
      expect((lenient.container.store as List).single, isNull);
    });

    test('unresolvable Cell key for map: strict throws, lenient drops entry',
        () {
      final wire = _allowAllWire();
      wire['kind'] = 'map';
      (wire['config'] as Map)['container'] = 'map';
      wire['elements'] = [
        [
          {
            '__cell__': 'missing-key',
          },
          1,
        ],
      ];

      expect(
          () => decodeTissueNucleus(wire, cellResolver: CodecWorld.noResolver),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', 'elements')));

      final skipped = <String>[];
      final lenient = decodeTissueNucleus(wire,
          cellResolver: CodecWorld.noResolver,
          lenient: true,
          onSkipped: skipped.addAll);
      expect((lenient.container.store as MapStore).isEmpty, isTrue);
      expect(skipped, ['elements']);
    });
  });
}

Map<String, dynamic> _allowAllWire() => TissueList<int>.of([1, 2, 3]).toJson();
