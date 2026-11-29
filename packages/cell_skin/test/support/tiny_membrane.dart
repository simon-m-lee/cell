// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Shared test support: a minimal one-cell membrane.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';

/// Opens a minimal one-cell membrane with a distinct graph id. The cell id is
/// derived from the graph id because the graph registry is process-global and
/// two membranes in one test must not claim the same name.
Future<SkinMembrane> openTinyMembrane(String graphId) async {
  final cellId = '$graphId-t';
  final target = Cell.state<int>(initial: 0);
  final graph = (CellGraph.builder(graphId: graphId)
        ..register(cellId, target.cell))
      .build();
  final bindings = SkinBindingTable()
    ..register(SkinBinding.state(
      cellId: cellId,
      functionName: 'set',
      target: target.cell,
      nextValue: (int v) => v,
      argumentSchema: const JsonSchema(
        type: 'object',
        properties: {'v': JsonSchema(type: 'integer')},
        required: ['v'],
      ),
      positionalNames: ['v'],
    ));
  return SkinMembrane.open(
    graph: graph,
    bindings: bindings,
    journal: RecordingJournal(),
    send: (_) {},
  );
}
