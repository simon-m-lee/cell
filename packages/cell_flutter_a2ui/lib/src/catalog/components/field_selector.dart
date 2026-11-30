// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/widgets.dart';

import '../../registry/cell_registry.dart';
import '../../registry/cell_registry_exception.dart';
import 'binding_error.dart';

/// Shared display path for `CellValue` and `CellText`.
///
/// Without [field], any [Cell] renders through [CellValueBuilder] — the
/// Phase 1 behavior. With [field], the cell must be a [ValueCell] of a
/// string-keyed map and the single [field] key is selected through
/// [CellSelector], so a pulse that changes another key does not rebuild
/// this row. A missing key renders as an empty value.
Widget buildCellFieldDisplay({
  required CellRegistry registry,
  required String component,
  required String cellId,
  required String? field,
  required Widget Function(BuildContext context, Object? value) buildValue,
}) {
  final Cell cell;
  try {
    cell = registry.anyCell(cellId);
  } on CellNotFoundException {
    return CellBindingError(
      component: component,
      id: cellId,
      message: 'no cell',
    );
  }
  if (field == null) {
    return CellValueBuilder<Object?>(cell: cell, builder: buildValue);
  }
  final ValueCell<Map<String, Object?>> mapCell;
  try {
    mapCell = registry.cell<Map<String, Object?>>(cellId);
  } on CellTypeException {
    return CellBindingError(
      component: component,
      id: cellId,
      message: 'field requires a map cell',
    );
  }
  return CellSelector<Map<String, Object?>, Object?>(
    cell: mapCell,
    select: (Map<String, Object?>? value) => value?[field],
    builder: (BuildContext context, Object? selected) =>
        buildValue(context, selected),
  );
}
