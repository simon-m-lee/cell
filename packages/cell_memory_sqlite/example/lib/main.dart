// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The walk-through example for `cell_memory_sqlite`: a [SqliteMemoryStore]
/// on an in-memory SQLite database, exercising one write + read round trip
/// through the shared `cell_memory` [MemoryStore] contract.
library;

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_sqlite/cell_memory_sqlite.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  // Desktop/test hosts need the FFI factory; mobile and web use the
  // platform factories instead.
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  runApp(const MemorySqliteExampleApp());
}

class MemorySqliteExampleApp extends StatelessWidget {
  const MemorySqliteExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'cell_memory_sqlite example',
      home: Scaffold(
        appBar: AppBar(title: const Text('cell_memory_sqlite example')),
        body: FutureBuilder<String>(
          future: _roundTrip(),
          builder: (context, snapshot) => Center(
            child: snapshot.hasData
                ? Text('Read back: ${snapshot.data}')
                : snapshot.hasError
                    ? Text('Error: ${snapshot.error}')
                    : const CircularProgressIndicator(),
          ),
        ),
      ),
    );
  }

  /// Writes one record through the SQLite-backed store and reads it back.
  Future<String> _roundTrip() async {
    final store = await SqliteMemoryStore.open(path: inMemoryDatabasePath);
    try {
      await store.write(MemoryDraft(
        id: 'hello',
        payload: 'Hello from SQLite',
        codec: 'json',
        codecVersion: 1,
      ));
      final envelope = await store.read('hello');
      return '${envelope?.payload}';
    } finally {
      await store.close();
    }
  }
}
