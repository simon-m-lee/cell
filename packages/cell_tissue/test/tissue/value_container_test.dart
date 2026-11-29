// `ValueContainer.value` is public for codec reconstruction
// only; direct assignment bypasses the reactive pipeline. This pins the doc
// claim: direct mutation skips the `TestTissue` gate, the formal setter
// does not.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group("ValueContainer.value bypass pin", () {
    test('direct container mutation skips the testRule gate', () {
      final positiveOnly = TestTissue<int, TissueValue<int>>(
          (v, {host, arguments, user}) => v > 0);
      final nucleus = TissueValueNucleus.create<int, TissueValue<int>>(
          testRule: positiveOnly as dynamic);
      final tissue = TissueValue.fromNucleus(nucleus, value: 1);

      // Direct field assignment: no validation, no pulse, no throw. The
      // tissue shares the nucleus's physical store, so the mutation is
      // visible through `tissue.value` — but the gate never ran.
      final container = nucleus.container.store as ValueContainer;
      container.value = -1;
      expect(tissue.value, -1, reason: 'the raw storage changed');

      // The formal setter routes through the gate and rejects the value
      // (silently — `set` returns false without committing).
      tissue.value = -2;
      expect(tissue.value, -1,
          reason: 'a rejected setter transition leaves storage untouched');
    });
  });
}
