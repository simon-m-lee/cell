// byte-identity test over the baseline matrix.
//
// `encode(decode(encode(t))) == encode(t)` in strict and lenient modes,
// compared canonically. Positional-record fixtures carry a weakened
// assertion (documented limitation).

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '_support/assertions.dart';
import '_support/matrix.dart';
import '_support/world.dart';

void main() {
  group('byte identity', () {
    tearDown(TissueNucleusGovernanceRegistry.forceReset);

    for (final c in baselineCases()) {
      test(c.name, () {
        final world = CodecWorld();
        expectByteIdentity(c.build(world), world);
      });
    }
  });
}
