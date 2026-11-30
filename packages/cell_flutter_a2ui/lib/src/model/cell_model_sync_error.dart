// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// A projection failure recorded by [CellDataModelAdapter].
///
/// Sync errors never enter the cell graph: a bad value (such as a custom
/// Dart object) is reported here and through the adapter's `onError`
/// callback instead of being written into the model or thrown from a
/// listener.
final class CellModelSyncError {
  /// Creates an error for [cellId] at [path].
  const CellModelSyncError({
    required this.cellId,
    required this.path,
    required this.message,
  });

  /// The registry id of the cell whose projection failed.
  final String cellId;

  /// The data-model path the value would have been written to.
  final String path;

  /// What went wrong.
  final String message;

  @override
  String toString() => 'CellModelSyncError: "$cellId" at $path: $message';
}
