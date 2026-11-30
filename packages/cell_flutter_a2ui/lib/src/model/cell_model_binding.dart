// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'cell_model_direction.dart';

/// One explicit projection between a registry cell and a data-model path.
///
/// [path] is a JSON Pointer (`/user/name`); it must start with `/`.
/// The binding is fixed at construction of the adapter — the adapter
/// copies its list, so mutating the caller's list later does nothing.
final class CellModelBinding {
  /// Creates a binding for [cellId] at [path].
  const CellModelBinding({
    required this.cellId,
    required this.path,
    this.direction = CellModelDirection.cellToModel,
  });

  /// The registry id of the bound cell.
  final String cellId;

  /// The JSON Pointer in the data model.
  final String path;

  /// The sync direction.
  final CellModelDirection direction;
}
