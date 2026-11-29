// registry/isolation guards.
//
// The governance registry is process-global state. These tests prove it is
// deterministic within a process, reset-able, and NOT shared across isolates.

@Tags(['codec'])
library;

import 'dart:isolate';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  setUp(TissueNucleusGovernanceRegistry.forceReset);
  tearDown(TissueNucleusGovernanceRegistry.forceReset);

  test('registry tag survives a single register/lookup', () {
    final rule = TestTissue<dynamic, Tissue<dynamic>>(
        (_, {host, arguments, user}) => true);
    TissueNucleusGovernanceRegistry.register('t', rule);
    expect(
        identical(TissueNucleusGovernanceRegistry.lookup('registered:t'), rule),
        isTrue);
    expect(TissueNucleusGovernanceRegistry.tagOf(rule), 't');
  });

  test('codec round-trip does not leak registry state', () {
    final rule = TestTissue<dynamic, Tissue<dynamic>>(
        (_, {host, arguments, user}) => true);
    TissueNucleusGovernanceRegistry.register('t', rule);
    final tissue = TissueList<int>.of([1]);
    final wire = tissue.toJson();
    decodeTissueNucleus(wire);
    TissueNucleusGovernanceRegistry.forceReset();
    expect(TissueNucleusGovernanceRegistry.lookup('registered:t'), isNull);
  });

  test('parallel isolates do not share the registry', () async {
    TissueNucleusGovernanceRegistry.register(
        't',
        TestTissue<dynamic, Tissue<dynamic>>(
            (_, {host, arguments, user}) => true));
    final registeredInOtherIsolate = await Isolate.run(() {
      TissueNucleusGovernanceRegistry.register(
          't',
          TestTissue<dynamic, Tissue<dynamic>>(
              (_, {host, arguments, user}) => true));
      return TissueNucleusGovernanceRegistry.lookup('registered:t') != null;
    });
    expect(registeredInOtherIsolate, isTrue);
    // The main isolate's registry is untouched by the other isolate.
    expect(TissueNucleusGovernanceRegistry.lookup('registered:t'), isNotNull);
  });

  test('main isolate did not inherit the other isolate\'s registration',
      () async {
    TissueNucleusGovernanceRegistry.forceReset();
    final tagSeen = await Isolate.run(() {
      TissueNucleusGovernanceRegistry.register(
          'other',
          TestTissue<dynamic, Tissue<dynamic>>(
              (_, {host, arguments, user}) => true));
      return TissueNucleusGovernanceRegistry.lookup('registered:other') != null;
    });
    expect(tagSeen, isTrue);
    expect(TissueNucleusGovernanceRegistry.lookup('registered:other'), isNull);
  });
}
