// baseline round-trip matrix: 5 kinds × 2 containers.
//
// Every cell must pass with the CURRENT behavior pinned in
// `_support/fixtures.dart`. Later fixes flip named expectation rows.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '_support/assertions.dart';
import '_support/matrix.dart';
import '_support/world.dart';

void main() {
  group('baseline round-trip', () {
    tearDown(TissueNucleusGovernanceRegistry.forceReset);

    for (final c in baselineCases()) {
      test(c.name, () {
        final world = CodecWorld();
        expectAll(c.build(world), world);
      });
    }
  });
}
