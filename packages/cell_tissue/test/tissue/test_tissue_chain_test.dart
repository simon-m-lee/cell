// `TestTissue.chain` must preserve `parent` and `user` in the
// `strategy == null` forwarding path (previously both were silently dropped).
//
// Parent preservation is asserted behaviorally: the chain validates exactly
// as `r` then `parent`. User preservation is asserted through the `strategy`
// variants, where the strategy closure receives the chain's `user`. (For the
// strategy-less branches the chain's `user` is stored on the internal record
// but is not propagated to child-rule closures by the framework — a
// documented storage guarantee, not an observable evaluation one.)

@Tags(['chain'])
library;

import 'dart:async';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

TestTissue<int, TissueList<int>> evenRule() => TestTissue<int, TissueList<int>>(
    (v, {host, arguments, user}) => v.isEven);

TestTissue<int, TissueList<int>> positiveRule() =>
    TestTissue<int, TissueList<int>>(
        (v, {host, arguments, user}) => v > 0);

FutureOr<bool> Function(dynamic, {TissueList<int>? host, dynamic arguments, dynamic user})
    underTenStrategy() =>
        (v, {host, arguments, user}) => v < 10;

void main() {
  group('TestTissue.chain — null strategy(parent preservation)', () {
    test('chain([r]) validates as r', () {
      final chain = TestTissue<int, TissueList<int>>.chain([evenRule()]);
      expect(chain.call(2), isTrue);
      expect(chain.call(3), isFalse);
    });

    test('chain([r], parent: p) validates as r then p', () {
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        parent: positiveRule(),
      );
      expect(chain.call(2), isTrue); // even ✓, positive ✓
      expect(chain.call(-2), isFalse); // even ✓, positive ✗
      expect(chain.call(3), isFalse); // even ✗
    });

    test('chain([r], user: u) keeps the stored user and validates as r', () {
      // The user is stored on the record (the parent-preservation fix); framework evaluation
      // does not forward a chain-level user to child-rule closures, so the
      // observable contract here is validation == r.
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        user: 'audit-token',
      );
      expect(chain.call(2), isTrue);
      expect(chain.call(3), isFalse);
    });

    test('chain([r], parent: p, user: u) validates as r then p', () {
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        parent: positiveRule(),
        user: 'audit-token',
      );
      expect(chain.call(2), isTrue);
      expect(chain.call(-2), isFalse);
    });
  });

  group('TestTissue.chain — strategy variants(chain parity)', () {
    test('chain([r], strategy: s) honors the strategy only', () {
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        strategy: underTenStrategy(),
      );
      expect(chain.call(2), isTrue);
      expect(chain.call(3), isTrue); // odd but < 10: strategy wins
      expect(chain.call(12), isFalse);
    });

    test('chain([r], strategy: s, parent: p) evaluates strategy then parent',
        () {
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        strategy: underTenStrategy(),
        parent: positiveRule(),
      );
      expect(chain.call(2), isTrue);
      expect(chain.call(-2), isFalse); // strategy ✓, parent ✗
      expect(chain.call(12), isFalse); // strategy ✗
    });

    test('chain([r], strategy: s, user: u) passes user to the strategy', () {
      Object? seenUser;
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        strategy: (v, {host, arguments, user}) {
          seenUser = user;
          return true;
        },
        user: 'audit-token',
      );
      expect(chain.call(2), isTrue);
      expect(seenUser, 'audit-token');
    });

    test('chain([r], strategy: s, parent: p, user: u) preserves all three',
        () {
      Object? seenUser;
      final chain = TestTissue<int, TissueList<int>>.chain(
        [evenRule()],
        strategy: (v, {host, arguments, user}) {
          seenUser = user;
          return v < 10;
        },
        parent: positiveRule(),
        user: 'audit-token',
      );
      expect(chain.call(2), isTrue);
      expect(seenUser, 'audit-token');
      expect(chain.call(-2), isFalse); // parent rejects
      expect(chain.call(12), isFalse); // strategy rejects
    });
  });

  group('TestTissue.chain — composition and edges', () {
    test('chain([r]) + p composes as r then p (operator path unchanged)', () {
      final composed =
          TestTissue<int, TissueList<int>>.chain([evenRule()]) + positiveRule();
      expect(composed.call(2), isTrue);
      expect(composed.call(-2), isFalse);
      expect(composed.call(3), isFalse);
    });

    test('chain([]) validates as allowAll semantics', () {
      final chain = TestTissue<int, TissueList<int>>.chain(const []);
      expect(chain.call(-1), isTrue);
      expect(chain.call(0), isTrue);
    });

    test('chain([], strategy: s) honors the strategy', () {
      final chain = TestTissue<int, TissueList<int>>.chain(
        const [],
        strategy: underTenStrategy(),
      );
      expect(chain.call(5), isTrue);
      expect(chain.call(15), isFalse);
    });

    test('element with an empty chain returns true — allowAll semantics ',
        () {
      final chain = TestTissue<int, TissueList<int>>.chain(const []);
      final host = TissueList<int>.of([1, 2, 3]);
      expect(chain.element(-1, host: host), isTrue);
      expect(chain.element(0, host: host), isTrue);
    });
  });
}
