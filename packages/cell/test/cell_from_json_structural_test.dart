// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Map<String, dynamic> wire() => {
      '__nucleus__': '1.0.0',
      'kind': 'list',
      'config': {'synapses': 'enabled'},
      'elements': <dynamic>[],
      'governance': <String, dynamic>{
        'testRule': {'tag': 'allowAll'},
        'context': {'__system__': true},
        'bind': null,
      },
      'user': null,
    };

/// Replaces [key] with each invalid value in [values] — or removes it when
/// [values] is empty — and asserts [CellDecodeError] with [field] in both
/// strict and lenient modes, with no `TypeError`/`StateError` leak.
void expectStructural(String key, List<Object?> values,
    {required String field, String? govKey}) {
  for (final lenient in [false, true]) {
    for (final value in values) {
      Object? caught;
      try {
        final w = wire();
        if (govKey != null) {
          (w['governance'] as Map)[govKey] = value;
        } else {
          w[key] = value;
        }
        Cell.fromJson(w, lenient: lenient);
        fail('expected CellDecodeError for $key=$value '
            '(lenient=$lenient)');
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<CellDecodeError>(),
          reason: '$key=$value lenient=$lenient');
      expect((caught as CellDecodeError).field, field,
          reason: '$key=$value lenient=$lenient');
      expect(caught, isNot(isA<TypeError>()));
      expect(caught, isNot(isA<StateError>()));
    }
  }
}

void main() {
  group('exhaustive structural corruption matrix', () {
    test('__nucleus__', () {
      expectStructural('__nucleus__', [null, 1, '2.0.0', [], {}, true],
          field: '__nucleus__');
    });

    test('kind', () {
      expectStructural('kind', [null, 1, 'unknown', [], {}], field: 'kind');
    });

    test('governance', () {
      expectStructural('governance', [null, 1, 'x', []], field: 'governance');
    });

    test('governance.testRule', () {
      expectStructural(
          'governance',
          [
            null,
            1,
            'x',
            [],
            {},
            {'tag': null},
            {'tag': 1}
          ],
          field: 'testRule',
          govKey: 'testRule');
    });

    test('governance.context', () {
      expectStructural('governance', [null, 1, 'x', [], {}],
          field: 'context', govKey: 'context');
    });

    test('governance.bind', () {
      expectStructural('governance', [1, [], {}],
          field: 'bind', govKey: 'bind');
    });

    test('__skipped__', () {
      expectStructural('__skipped__', [1, 'x', {}], field: '__skipped__');
    });

    test('__decode_skipped__', () {
      expectStructural('__decode_skipped__', [1, 'x', {}],
          field: '__decode_skipped__');
    });
  });
}
