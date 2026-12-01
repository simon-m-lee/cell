// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:io';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The integration proof: a real file on disk survives close and
/// reopen, and the reopened row equals the envelope that was written.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
      'write, close, reopen the same path, read — the envelope is '
      'unchanged', () async {
    final dir = await Directory.systemTemp.createTemp('cell_sqlite_reopen');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    final path = '${dir.path}/memory.db';

    final fixture = MemoryDraft(
      id: 'cart',
      codec: 'identity',
      codecVersion: 2,
      payload: {
        'items': ['flat white', 'cold brew'],
        'count': 2,
      },
      sourceCellId: 'kiosk.orders',
      meta: {'owner': 'a'},
    );

    final first = await SqliteMemoryStore.open(path: path);
    final committed = await first.write(fixture);
    await first.close();

    final second = await SqliteMemoryStore.open(path: path);
    final back = await second.read('cart');
    expect(back, isNotNull);
    expect(back!.id, committed.id);
    expect(back.revision, committed.revision);
    expect(back.generation, committed.generation);
    expect(back.codec, committed.codec);
    expect(back.codecVersion, committed.codecVersion);
    expect(back.sourceCellId, committed.sourceCellId);
    expect(back.meta, committed.meta);
    expect(back.payload, committed.payload);
    await second.close();
  });
}
