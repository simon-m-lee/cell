// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  group('the original ask — Tissue JSON to Cell', () {
    test('Tissue JSON decodes to Cell via Cell.fromJson', () async {
      final live = ValueCell<int>(initial: 1);
      final source = TissueList<int>.of([1, 2, 3], bind: live);
      final json = source.toJson();

      final cell = Cell.fromJson(
        json,
        cellResolver: FunctionCellResolver((id) => id == live.id ? live : null),
      );
      expect(cell, isNot(isA<Tissue>()));
      expect(cell, isNot(isA<Iterable<dynamic>>()));

      // The demoted bind is live: the cell relays from the principal.
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      live.value = 42;
      expect(seen, contains(42));
    });

    test('the same JSON decodes to a Tissue via TissueList.fromJson', () {
      final live = ValueCell<int>(initial: 1);
      final json = TissueList<int>.of([1, 2, 3], bind: live).toJson();

      final tissue = TissueList<int>.fromJson(
        json,
        cellResolver: TissueResolver((id) => id == live.id ? live : null),
      );
      expect(tissue, isA<Tissue>());
      expect(tissue.toJson()['governance']['bind'], live.id);
    });

    test('one resolver, two factories — same JSON, both decode', () {
      final live = ValueCell<int>(initial: 1);
      final json = TissueList<int>.of([1, 2, 3], bind: live).toJson();
      final shared = TissueResolver((id) => id == live.id ? live : null);

      final cell = Cell.fromJson(json, cellResolver: shared);
      final tissue = TissueList<int>.fromJson(json, cellResolver: shared);
      expect(cell, isNot(isA<Tissue>()));
      expect(tissue, isA<Tissue>());
    });
  });
}
