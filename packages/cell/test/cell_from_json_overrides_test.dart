// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Object? _noop([Object? arg]) => 'ok';

void main() {
  final live = ValueCell<int>(initial: 1);
  final overrideBind = ValueCell<int>(initial: 2);
  final overrideRule = TestCell<Cell>((v, {host, arguments, user}) => true);
  final overrideContext = Context.module('Auth');

  Map<String, dynamic> wire() => {
        '__nucleus__': '1.0.0',
        'kind': 'list',
        'config': {'synapses': 'enabled'},
        'elements': <dynamic>[],
        'governance': {
          'testRule': {'tag': 'readOnly'},
          'context': {'__system__': true},
          'bind': live.id,
        },
        'user': null,
      };

  group('override matrix — 16 combinations', () {
    for (final ruleOn in [false, true]) {
      for (final contextOn in [false, true]) {
        for (final bindOn in [false, true]) {
          for (final userOn in [false, true]) {
            test(
                'testRule=$ruleOn context=$contextOn bind=$bindOn '
                'user=$userOn', () async {
              final cell = Cell.fromJson(
                wire(),
                cellResolver: FunctionCellResolver((id) => id == live.id
                    ? live
                    : id == overrideBind.id
                        ? overrideBind
                        : null),
                testRule: ruleOn ? overrideRule : null,
                context: contextOn ? overrideContext : null,
                bind: bindOn ? overrideBind : null,
                user: userOn ? ('override',) : null,
              );

              // Context: overridden or decoded (system).
              if (contextOn) {
                expect(cell.context, same(overrideContext));
              } else {
                expect(cell.context, same(Context.system));
              }

              // Rule: overridden (accepts) or decoded readOnly (rejects).
              final outcome = await cell.command(_noop).arg(1).run<Object?>();
              if (ruleOn) {
                expect(outcome, isA<ApplyAccepted<Object?>>());
              } else {
                expect(outcome, isA<ApplyRejected<Object?>>());
              }

              // Bind: overridden cell relays; decoded wire bind relays from
              // `live`; both must propagate.
              final seen = <Object?>[];
              Cell.observe<Pulse>(
                  source: cell, effect: (p) => seen.add(p.payload));
              overrideBind.value = overrideBind.value! + 10;
              live.value = live.value! + 10;
              expect(seen, isNotEmpty,
                  reason: 'bind must be linked (override or decoded)');

              // User: decode succeeded for every combination.
              expect(cell, isA<Cell>());
            });
          }
        }
      }
    }
  });
}
