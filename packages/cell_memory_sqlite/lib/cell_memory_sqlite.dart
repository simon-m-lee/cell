// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The Flutter SQLite backend for `cell_memory`.
///
/// Exports [SqliteMemoryStore] and nothing else. Callers import
/// `package:cell_memory/cell_memory.dart` for the cell, the envelope,
/// and the codec.
library;

export 'src/sqlite_store.dart' show SqliteMemoryStore;
