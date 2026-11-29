// the governance resolver convention.
//
// Resolvers receive the FULL wire tag (`registered:foo`), never the bare
// key; `bareKeyOf` is the documented bridge for bare-key maps.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  setUp(TissueNucleusGovernanceRegistry.forceReset);
  tearDown(TissueNucleusGovernanceRegistry.forceReset);

  group("resolver prefix convention", () {
    test('resolver receives the full registered: tag', () {
      final wire = TissueList<int>.of([1]).toJson();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:foo';
      final seen = <String>[];
      decodeTissueNucleus(wire,
          lenient: true, governanceResolver: (tag) {
        seen.add(tag);
        return null;
      });
      expect(seen, ['registered:foo']);
    });

    test('allowAll/readOnly tags never reach the resolver', () {
      final seen = <String>[];
      decodeTissueNucleus(TissueList<int>.of([1]).toJson(),
          governanceResolver: (tag) {
        seen.add(tag);
        return null;
      });
      expect(seen, isEmpty);
    });

    test('bareKeyOf strips the prefix and is idempotent', () {
      expect(TissueNucleusGovernanceRegistry.bareKeyOf('registered:foo'),
          'foo');
      expect(TissueNucleusGovernanceRegistry.bareKeyOf('foo'), 'foo');
      expect(TissueNucleusGovernanceRegistry.bareKeyOf('registered:'), '');
    });

    test('tagOf returns the bare key', () {
      final rule = TestTissue<dynamic, Tissue<dynamic>>(
          (_, {host, arguments, user}) => true);
      TissueNucleusGovernanceRegistry.register('foo', rule);
      expect(TissueNucleusGovernanceRegistry.tagOf(rule), 'foo');
    });

    test('a bareKeyOf-delegating resolver resolves end-to-end', () {
      final rule = TestTissue<int, TissueList<int>>(
          (v, {host, arguments, user}) => v > 0);
      final myRules = <String, TestTissue<dynamic, Tissue<dynamic>>>{
        'foo': rule as dynamic,
      };
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          testRule: rule as dynamic);
      final tissue = TissueList.fromNucleus(nucleus, elements: [1]);
      // Register the rule so the encode side can tag it.
      TissueNucleusGovernanceRegistry.register('foo', rule as dynamic);
      final wire = tissue.toJson();
      expect(wire['governance']['testRule'], {
        'tag': 'registered:foo',
      });

      TissueNucleusGovernanceRegistry.forceReset(); // decode out-of-process
      final decoded = decodeTissueNucleus(wire,
          governanceResolver: (tag) =>
              myRules[TissueNucleusGovernanceRegistry.bareKeyOf(tag)]);
      expect(decoded.testRule, same(rule as dynamic));
    });

    test('size reflects register/unregister counts', () {
      final rule = TestTissue<dynamic, Tissue<dynamic>>(
          (_, {host, arguments, user}) => true);
      TissueNucleusGovernanceRegistry.register('a', rule);
      TissueNucleusGovernanceRegistry.register('b', rule);
      expect(TissueNucleusGovernanceRegistry.size, 2);
      TissueNucleusGovernanceRegistry.unregister('a');
      expect(TissueNucleusGovernanceRegistry.size, 1);
      TissueNucleusGovernanceRegistry.unregister('missing');
      expect(TissueNucleusGovernanceRegistry.size, 1);
    });
  });
}
