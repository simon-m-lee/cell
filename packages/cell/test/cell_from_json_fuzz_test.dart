// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:math';

import 'package:cell/cell.dart';
import 'package:test/test.dart';

const _kFuzzIterations = 1000;
const _kSeed = 0xC0DEC0DE;

Object? _any(Random r) {
  switch (r.nextInt(8)) {
    case 0:
      return null;
    case 1:
      return r.nextBool();
    case 2:
      return r.nextInt(1000);
    case 3:
      return 's${r.nextInt(10)}';
    case 4:
      return List.generate(r.nextInt(4), (_) => r.nextInt(10));
    case 5:
      return {
        for (var i = 0; i < r.nextInt(3); i++) 'k$i': _any(r),
      };
    case 6:
      return 1.5 * r.nextInt(10);
    default:
      return Object();
  }
}

Map<String, dynamic> _randomWire(Random r) {
  final kinds = ['list', 'set', 'map', 'queue', 'value', 'wat'];
  final tags = ['allowAll', 'readOnly', 'registered:x', 1, null];
  return {
    '__nucleus__': r.nextBool() ? '1.0.0' : (r.nextBool() ? '2.0.0' : _any(r)),
    'kind': r.nextBool() ? kinds[r.nextInt(kinds.length)] : _any(r),
    'config': r.nextBool() ? {'synapses': 'enabled'} : _any(r),
    'elements': _any(r),
    'governance': r.nextBool()
        ? {
            'testRule':
                r.nextBool() ? {'tag': tags[r.nextInt(tags.length)]} : _any(r),
            'context': r.nextBool()
                ? {'__system__': true}
                : (r.nextBool()
                    ? {
                        '__context__': {
                          'k': _any(r),
                        },
                      }
                    : _any(r)),
            'bind': r.nextBool() ? 'some-id' : _any(r),
          }
        : _any(r),
    'user': _any(r),
    '__skipped__': r.nextBool() ? _any(r) : ['x'],
    '__decode_skipped__': r.nextBool()
        ? _any(r)
        : [
            {'field': 'x'},
          ],
  };
}

void main() {
  group('seeded fuzz', () {
    test('random wires never leak non-CellDecodeError exceptions', () {
      final r = Random(_kSeed);
      for (var i = 0; i < _kFuzzIterations; i++) {
        final input = _randomWire(r);
        final lenient = r.nextBool();
        final skipped = <String>[];
        Object? outcome;
        try {
          final cell = Cell.fromJson(input,
              lenient: lenient, onSkipped: lenient ? skipped.addAll : null);
          outcome = cell;
        } catch (e) {
          outcome = e;
        }
        expect(
          outcome,
          anyOf(isA<Cell>(), isA<CellDecodeError>()),
          reason: 'seed=$_kSeed iteration=$i input=$input lenient=$lenient '
              'outcome=${outcome.runtimeType}',
        );
        if (outcome is CellDecodeError) {
          expect(outcome, isNot(isA<TypeError>()));
          expect(outcome, isNot(isA<StateError>()));
        } else if (outcome is Cell) {
          expect(outcome, isNot(isA<Iterable<dynamic>>()),
              reason: 'iteration=$i demotion violated');
          expect(outcome.context, isA<Context>());
          expect(outcome.id, isNotEmpty);
        }
        if (lenient) {
          expect(skipped, everyElement(isA<String>()));
        }
      }
    });
  });
}
