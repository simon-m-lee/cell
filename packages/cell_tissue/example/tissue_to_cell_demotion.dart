// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

// A worked example of demoting a Tissue to a Cell via Cell.fromJson.
//
// Run with:
//   dart run example/tissue_to_cell_demotion.dart

import 'package:cell_tissue/cell_tissue.dart';

void main() {
  // 1. Build a tissue with a live bind and a user value.
  final liveBind = ValueCell<int>(initial: 0);
  final nucleus = TissueListNucleus.create<int, TissueList<int>>(
      bind: liveBind, context: Context.system, user: ('persisted-at-boot',));
  final source = TissueList.fromNucleus(nucleus, elements: [1, 2, 3]);

  // 2. Persist as JSON.
  final json = source.toJson();
  print('Encoded: $json');

  // 3. Decode as a plain Cell.
  final cell = Cell.fromJson(
    json,
    cellResolver:
        FunctionCellResolver((id) => id == liveBind.id ? liveBind : null),
  );
  print('Decoded as Cell: $cell');
  print('cell is Tissue: ${cell is Tissue}'); // false
  print('cell is Iterable: ${cell is Iterable}'); // false
  print('cell.context is Context.system: '
      '${identical(cell.context, Context.system)}');

  // 4. Decode the same JSON as a Tissue (one resolver, two factories).
  final shared = TissueResolver((id) => id == liveBind.id ? liveBind : null);
  final cell2 = Cell.fromJson(json, cellResolver: shared);
  final tissue = TissueList<int>.fromJson(json, cellResolver: shared);
  print('cell2 is Tissue: ${cell2 is Tissue}'); // false
  print('tissue is Tissue: ${(tissue as dynamic) is Tissue}'); // true

  // 5. The demoted cell's bind is live: it relays upstream pulses.
  final seen = <Object?>[];
  Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
  liveBind.value = 42;
  print('demoted cell relayed the update: ${seen.contains(42)}'); // true
}
