// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The executable verification surface for §7 of
// `packages/cell_tissue_memory/guide/HowTo-Memory.md`: the Firestore
// snippet runs against the scripted double. No network, no Firebase
// project, no Java.

import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cell_tissue_memory/cell_tissue_memory.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_firestore.dart';

void main() {
  test('cell_tissue_memory guide §7: a tissue syncs through Firestore',
      () async {
    final db = ScriptedFirestore();
    final store = FirebaseMemoryStore(firestore: db, uid: 'user-a');

    final tasks = TissueList.of(<int>[1, 2]);
    final tissue = await MemoryTissue.rememberList<int>(
      tasks,
      record: MemoryRecord<List<int>>(
        id: 'tasks',
        store: store,
        codec: JsonListMemoryCodec<int>(),
      ),
      strategy: MemoryStrategy(
        conflict: const MemoryConflictPolicy.fail(),
        write: firestoreWritePolicy,
      ),
    );

    tasks.add(3);
    await tissue.save();
    expect((await store.read('tasks'))!.payload, [1, 2, 3]);
    await tissue.close();
    await store.close();
  });
}
