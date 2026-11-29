// property suite over generated valid nuclei.
//
// P1 round-trip observable state; P2 byte identity (strict + lenient);
// P3 strict contract per broken field; P4 decoder error uniformity.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '../_support/world.dart';
import '_generators.dart';
import '_harness.dart';

void main() {
  final world = CodecWorld();
  setUp(world.reset);
  tearDown(world.reset);

  group('P1 — round-trip preserves observable state', () {
    testProp('kind, elements, user, and rule survive decode(encode(t))',
        (seed) {
      final t = genValidNucleus(seed, world);
      final wire = encodeTissueNucleus(t);
      final back = decodeTissueNucleus(wire,
          cellResolver: world.resolver, governanceResolver: world.governance);
      expect(back.containerType, t.containerType);
      expect(
          canonicalJsonEncode(encodeTissueNucleus(back)),
          canonicalJsonEncode(wire),
          reason: 'observable state must re-encode byte-identically');
    });
  });

  group('P2 — byte identity / idempotence', () {
    testProp('encode(decode(encode(t))) == encode(t) (strict)', (seed) {
      final t = genValidNucleus(seed, world);
      final w1 = encodeTissueNucleus(t);
      final n1 = decodeTissueNucleus(w1,
          cellResolver: world.resolver, governanceResolver: world.governance);
      final w2 = encodeTissueNucleus(n1);
      expect(canonicalJsonEncode(w2), canonicalJsonEncode(w1));
    });

    testProp('encode(decode(encode(t))) == encode(t) (lenient path)', (seed) {
      final t = genValidNucleus(seed, world);
      final w1 = encodeTissueNucleus(t, lenient: true);
      final n1 = decodeTissueNucleus(w1,
          lenient: true,
          cellResolver: world.resolver,
          governanceResolver: world.governance);
      final w2 = encodeTissueNucleus(n1, lenient: true);
      expect(canonicalJsonEncode(w2), canonicalJsonEncode(w1));
    });
  });

  group('P3 — strictness contract', () {
    for (final field in ['testRule', 'user', 'bind', 'elements']) {
      testProp('strict encode throws TissueNucleusNotSerializable on $field',
          (seed) {
        final broken = genBrokenNucleus(seed, world, field);
        expect(
            () => encodeTissueNucleus(broken),
            throwsA(isA<TissueNucleusNotSerializable>()
                .having((e) => e.field, 'field', field)),
            reason: 'field=$field seed=$seed');
      });
    }

    testProp('lenient encode records the broken field in __skipped__',
        (seed) {
      for (final field in ['testRule', 'user', 'bind', 'elements']) {
        final broken = genBrokenNucleus(seed + 100, world, field);
        final wire = encodeTissueNucleus(broken, lenient: true);
        expect(wire['__skipped__'], contains(field),
            reason: 'field=$field seed=$seed');
      }
    });
  });

  group('P4 — decoder error uniformity', () {
    testProp('decode throws only TissueNucleusDecodeError on malformed wires',
        (seed) {
      for (var i = 0; i < 8; i++) {
        final wire = genMalformedWire(seed * 8 + i);
        for (final lenient in [false, true]) {
          try {
            decodeTissueNucleus(wire,
                lenient: lenient,
                cellResolver: world.resolver,
                governanceResolver: world.governance);
          } on TissueNucleusDecodeError {
            // expected
          } catch (e, st) {
            fail('decode leaked ${e.runtimeType} '
                '(lenient: $lenient, wire: $wire)\n$st');
          }
        }
      }
    });
  });
}
