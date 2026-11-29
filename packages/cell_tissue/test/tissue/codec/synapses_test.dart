// `Synapses` is a closed enum for serialization.
//
// A user can construct `Synapses()`, but the
// nucleus factories normalize non-disabled instances to enabled semantics,
// and the framework itself stores a fresh `Synapses()` placeholder for
// enabled nuclei — so identity against the `enabled` singleton is not a
// valid test. Only the `disabled` singleton has a distinct wire tag;
// everything else is `'enabled'`. This file pins that contract.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

TissueList<int> withSynapses(Synapses synapses) {
  final nucleus = TissueListNucleus.create<int, TissueList<int>>(
      synapses: synapses);
  return TissueList.fromNucleus(nucleus, elements: [1]);
}

void main() {
  group("synapses closed-enum semantics", () {
    test('Synapses.enabled encodes as enabled', () {
      final wire = withSynapses(Synapses.enabled).toJson();
      expect(wire['config']['synapses'], 'enabled');
      expect(wire.containsKey('__skipped__'), isFalse);
    });

    test('Synapses.disabled encodes as disabled', () {
      final wire = withSynapses(Synapses.disabled).toJson();
      expect(wire['config']['synapses'], 'disabled');
      expect(wire.containsKey('__skipped__'), isFalse);
    });

    test('a user-constructed Synapses is normalized to enabled semantics', () {
      final custom = Synapses();
      expect(custom, isNot(same(Synapses.enabled)));
      expect(custom, isNot(same(Synapses.disabled)));
      expect(withSynapses(custom).toJson()['config']['synapses'], 'enabled');
    });

    test('enabled and disabled round-trip unchanged', () {
      final enabledWire = withSynapses(Synapses.enabled).toJson();
      final enabledDecoded = decodeTissueNucleus(enabledWire);
      expect(identical(enabledDecoded.synapses, Synapses.disabled), isFalse);

      final disabledWire = withSynapses(Synapses.disabled).toJson();
      final disabledDecoded = decodeTissueNucleus(disabledWire);
      expect(identical(disabledDecoded.synapses, Synapses.disabled), isTrue);
    });
  });
}
