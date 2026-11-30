// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import '../../registry/cell_registry.dart';
import '../../registry/cell_registry_exception.dart';
import 'binding_error.dart';

/// The `CellValue` component: shows the current value of a registry cell.
///
/// Deliberately untyped: any [Cell] renders as its stringified value, so a
/// `ValueCell<int>` and a derived cell both work. Null and empty are blank.
ComponentImplementation cellValueComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellValue',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellValue'},
        'cellId': <String, Object?>{'type': 'string'},
      },
      'required': <Object?>['component', 'cellId'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final Cell cell;
      try {
        cell = registry.anyCell(cellId);
      } on CellNotFoundException {
        return CellBindingError(
          component: 'CellValue',
          id: cellId,
          message: 'no cell',
        );
      }
      return CellValueBuilder<Object?>(
        cell: cell,
        builder: (BuildContext context, Object? value) =>
            Text('${value ?? ''}'),
      );
    },
  );
}
