// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The executable verification surface for §7 of
// `packages/cell/guide/HowTo-Memory.md` (the Cell-perspective
// application view): the Firestore snippet runs against the scripted
// double. No network, no Firebase project, no Java.

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/scripted_firestore.dart';

void main() {
  test('cell guide §7: a cell syncs through Firestore', () async {
    final db = ScriptedFirestore();
    final store = FirebaseMemoryStore(firestore: db, uid: 'user-a');

    final theme = Cell.state<String>(initial: 'light');
    final memory = await rememberState<String>(
      theme,
      record: MemoryRecord<String>(
        id: 'theme',
        store: store,
        codec: JsonMemoryCodec<String>.value(),
      ),
      strategy: MemoryStrategy(
        conflict: const MemoryConflictPolicy.adopt(),
        write: firestoreWritePolicy,
      ),
    );

    theme.update('dark');
    await memory.save();
    expect((await store.read('theme'))!.payload, 'dark');
    await memory.close();
    await store.close();
  });
}
