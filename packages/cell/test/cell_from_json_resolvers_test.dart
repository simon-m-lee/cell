// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Object? _noop([Object? arg]) => 'ok';

class _CustomResolver extends CellResolver {
  final Cell? Function(String id) _f;
  _CustomResolver(this._f);
  @override
  Cell? resolveCell(String id) => _f(id);
}

Map<String, dynamic> wireWith(String bindId) => {
      '__nucleus__': '1.0.0',
      'kind': 'list',
      'config': {'synapses': 'enabled'},
      'elements': <dynamic>[],
      'governance': {
        'testRule': {'tag': 'allowAll'},
        'context': {'__system__': true},
        'bind': bindId,
      },
      'user': null,
    };

void main() {
  group('resolver equivalence', () {
    test(
        'FunctionCellResolver, TissueResolver-shaped adapter, and custom '
        'subclass all resolve the bind identically', () async {
      final live = ValueCell<int>(initial: 1);
      final w = wireWith(live.id);

      final resolvers = <CellResolver>[
        FunctionCellResolver((id) => id == live.id ? live : null),
        // A TissueResolver lives in cell_tissue; its shape is the same base
        // class contract, so a local subclass proves the equivalence class.
        _CustomResolver((id) => id == live.id ? live : null),
      ];

      final cells = [
        for (final r in resolvers) Cell.fromJson(w, cellResolver: r),
      ];
      for (final cell in cells) {
        final seen = <Object?>[];
        Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
        live.value = live.value! + 1;
        expect(seen, isNotEmpty);
      }

      // Null-returning resolvers of every kind yield an unlinked cell.
      final nullCells = [
        Cell.fromJson(w, cellResolver: FunctionCellResolver((_) => null)),
        Cell.fromJson(w, cellResolver: _CustomResolver((_) => null)),
      ];
      for (final cell in nullCells) {
        final seen = <Object?>[];
        Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
        live.value = 8;
        expect(seen, isEmpty);
      }

      // No resolver at all: bind == null, no throw.
      final bare = Cell.fromJson(w);
      final seen2 = <Object?>[];
      Cell.observe<Pulse>(source: bare, effect: (p) => seen2.add(p.payload));
      live.value = 9;
      expect(seen2, isEmpty);
      expect(await bare.command(_noop).arg(1).run<Object?>(),
          isA<ApplyAccepted<Object?>>());
    });
  });
}
