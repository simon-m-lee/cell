// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Map<String, dynamic> wire({
  String rule = 'allowAll',
  Object? context,
  String? bind,
  Object? user,
  List<String>? skipped,
  List<Map<String, Object?>>? decodeSkipped,
}) =>
    {
      '__nucleus__': '1.0.0',
      'kind': 'list',
      'config': {'synapses': 'enabled'},
      'elements': <dynamic>[],
      'governance': {
        'testRule': {'tag': rule},
        'context': context ?? {'__system__': true},
        'bind': bind,
      },
      'user': user,
      if (skipped != null) '__skipped__': skipped,
      if (decodeSkipped != null) '__decode_skipped__': decodeSkipped,
    };

void main() {
  setUp(() => CellNucleusGovernanceRegistry.forceReset());

  group('onSkipped invariants', () {
    test('lenient with skips: called exactly once with the deduplicated set',
        () {
      final skipped = <String>[];
      Cell.fromJson(
          wire(
            rule: 'registered:missing',
            skipped: ['testRule'],
            decodeSkipped: [
              {'field': 'testRule'},
              {'field': 'context'},
            ],
          ),
          lenient: true,
          onSkipped: skipped.addAll);
      expect(skipped, containsAll(['testRule', 'context']));
      expect(skipped.toSet().length, skipped.length, reason: 'no duplicates');
    });

    test('lenient without skips: not called', () {
      var calls = 0;
      Cell.fromJson(wire(), lenient: true, onSkipped: (_) => calls++);
      expect(calls, 0);
    });

    test('strict with wire skips: not called', () {
      var calls = 0;
      Cell.fromJson(wire(skipped: ['testRule']), onSkipped: (_) => calls++);
      expect(calls, 0);
    });

    test('strict with an unresolvable tag: throws and does not call', () {
      var calls = 0;
      expect(
        () => Cell.fromJson(wire(rule: 'registered:missing'),
            onSkipped: (_) => calls++),
        throwsA(isA<CellDecodeError>()),
      );
      expect(calls, 0);
    });

    test('wrapper skips and top-level skips merge into the deduplicated set',
        () {
      final skipped = <String>[];
      Cell.fromJson(
          wire(
            user: [
              'v',
              {
                '__nucleus_skip__': true,
                'wire': ['receptor'],
                'decode': [
                  {'field': 'testRule'},
                ],
              },
            ],
            skipped: ['receptor', 'context'],
          ),
          lenient: true,
          onSkipped: skipped.addAll);
      expect(skipped.toSet(), {'receptor', 'testRule', 'context'});
    });

    test('a null onSkipped is a no-op', () {
      expect(
          () => Cell.fromJson(wire(rule: 'registered:missing'), lenient: true),
          returnsNormally);
    });
  });
}
