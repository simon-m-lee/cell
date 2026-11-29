// pairwise matrix: a small curated all-pairs cover across
// (kind, context, rule, bind). Targets the interaction risk identified in the
// review: governance resolution combined with unusual context or bind.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '_support/assertions.dart';
import '_support/matrix.dart';
import '_support/world.dart';

void main() {
  group('pairwise', () {
    tearDown(TissueNucleusGovernanceRegistry.forceReset);

    final cases = pairwiseCases().toList();
    for (final c in cases) {
      test(c.name, () {
        final world = CodecWorld();
        expectAll(c.build(world), world);
      });
    }
    test('case count is in the expected range', () {
      expect(cases.length, inInclusiveRange(20, 40));
    });
  });
}
