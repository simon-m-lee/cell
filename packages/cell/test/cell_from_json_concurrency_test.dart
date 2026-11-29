// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Map<String, dynamic> wireFor(int n) => {
      '__nucleus__': '1.0.0',
      'kind': 'list',
      'config': {'synapses': 'enabled'},
      'elements': <dynamic>[],
      'governance': {
        'testRule': {'tag': 'allowAll'},
        'context': {'__system__': true},
        'bind': null,
      },
      'user': n,
    };

void main() {
  group('concurrency (interleaved decodes)', () {
    test('100 concurrent decodes return independent correct cells', () async {
      CellNucleusGovernanceRegistry.forceReset();
      final rule = TestCell<Cell>((v, {host, arguments, user}) => true);
      CellNucleusGovernanceRegistry.register('k', rule);

      final cells = await Future.wait([
        for (var i = 0; i < 100; i++) Future(() => Cell.fromJson(wireFor(i))),
      ]);
      expect(cells, everyElement(isA<Cell>()));
      expect(cells.map((c) => c.id).toSet().length, greaterThan(1),
          reason: 'distinct cells get distinct nuclei');
      expect(cells, everyElement(isNot(isA<Iterable<dynamic>>())));
    });

    test('concurrent decodes with a registered rule stay consistent', () async {
      CellNucleusGovernanceRegistry.forceReset();
      final rule = TestCell<Cell>((v, {host, arguments, user}) => true);
      CellNucleusGovernanceRegistry.register('k', rule);

      final outcomes = await Future.wait([
        for (var i = 0; i < 50; i++)
          Future(() async {
            final cell = Cell.fromJson({
              '__nucleus__': '1.0.0',
              'kind': 'list',
              'config': {'synapses': 'enabled'},
              'elements': <dynamic>[],
              'governance': {
                'testRule': {'tag': 'registered:k'},
                'context': {'__system__': true},
                'bind': null,
              },
              'user': null,
            }, governanceResolver: (_) => null);
            return cell.command(_noop).arg(1).run<Object?>();
          }),
      ]);
      expect(outcomes, everyElement(isA<ApplyAccepted<Object?>>()));
    });
  });
}

Object? _noop([Object? arg]) => 'ok';
