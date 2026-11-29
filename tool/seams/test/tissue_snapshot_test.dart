// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.10 — tissue snapshot shape. Non-blocking: recorded so
// Phase 1 does not grow a tissue helper by accident.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group('tissue snapshot', () {
    test('encodeTissue returns Map<String, dynamic>', () {
      final list = TissueList<int>.of([1, 2, 3]);
      final wire = encodeTissue(list);
      expect(wire, isA<Map<String, dynamic>>());
      expect(wire['__tissue__'], isA<String>());
      print('SEAM|encodeTissue|Map<String, dynamic> encodeTissue('
          'Tissue<dynamic>, {bool lenient = false, TestTissue '
          'lenientFallbackTestRule})|present');
    });

    test('decodeTissue rebuilds a new tissue from the map', () {
      final list = TissueList<int>.of([1, 2, 3]);
      final wire = encodeTissue(list);
      final rebuilt = decodeTissue(wire);
      expect(rebuilt, isA<TissueBase<dynamic, dynamic, dynamic>>());
      expect(rebuilt.length, 3);
      print('SEAM|decodeTissue|returns a new TissueBase, does not fill an '
          'existing tissue|present');
    });

    test('TissueList supports List mutation API (clear + addAll)', () {
      final list = TissueList<int>.of([1, 2, 3]);
      list.clear();
      list.addAll([4, 5]);
      expect(list.toList(), [4, 5]);
      print('SEAM|TissueList-replace|clear + addAll public (List<E> '
          'interface)|restore via List API');
    });
  });
}
