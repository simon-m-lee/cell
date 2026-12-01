// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The cell shape a [MitoseCellRef] names, which constrains which
/// components may reference it.
enum MitoseCellKind {
  /// A stateful value cell: `CellValue`, `CellText`, `CellTextField`.
  value,

  /// An ingress cell: `CellButton`.
  ingress,

  /// A `TissueList`: `CellList`.
  tissueList,

  /// An async cell: `CellAsync`.
  asyncValue,
}
