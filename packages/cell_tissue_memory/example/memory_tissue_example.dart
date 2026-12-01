// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The walk-through example for `cell_tissue_memory`: a governed
/// [TissueList] that hydrates from and persists to a [MemoryStore].
///
/// Run from `packages/cell_tissue_memory`:
///
///   dart run example/memory_tissue_example.dart
library;

import 'package:cell_tissue_memory/cell_tissue_memory.dart';

Future<void> main() async {
  // 1. The store and the governed collection.
  final store = InMemoryMemoryStore();
  final tasks = TissueList.of(<int>[0]);

  // 2. Open the durable tissue: a stored snapshot (if any) replaces the
  //    collection contents through the tissue's own governance gates.
  final tissue = await MemoryTissue.openList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: store,
      codec: JsonListMemoryCodec<int>(),
    ),
  );
  print('after open: ${tasks.toList()} '
      '(snapshot revision ${tissue.snapshot.revision})');

  // 3. Governed mutations persist per the MemoryStrategy; close flushes
  //    and releases the cell.
  tasks.add(1);
  print('after add: ${tasks.toList()}');
  await tissue.close();

  // 4. Reopen on the same record: the stored snapshot is hydrated back.
  final resumed = await MemoryTissue.openList<int>(
    tasks,
    record: MemoryRecord<List<int>>(
      id: 'tasks',
      store: store,
      codec: JsonListMemoryCodec<int>(),
    ),
  );
  print('after reopen: ${tasks.toList()}');
  await resumed.close();
}
