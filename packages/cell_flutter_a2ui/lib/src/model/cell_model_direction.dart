// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Which way a [CellModelBinding] copies values.
///
/// [both] is legal only for scalar cells: a two-way binding on a list,
/// map, tissue, or ingress cell throws [ArgumentError] from
/// `CellDataModelAdapter.start()`.
enum CellModelDirection {
  /// The cell is the source; writes go cell → model.
  cellToModel,

  /// The model is the source; writes go model → cell.
  modelToCell,

  /// Both directions, for scalar cells only.
  both,
}
