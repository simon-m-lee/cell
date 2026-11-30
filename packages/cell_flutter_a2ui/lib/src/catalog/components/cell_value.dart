// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import '../../registry/cell_registry.dart';
import 'field_selector.dart';

/// The `CellValue` component: shows the current value of a registry cell.
///
/// Without [field] it is deliberately untyped: any `Cell` renders as its
/// stringified value. With the optional literal `field` prop the cell
/// must be a `ValueCell` of a string-keyed map; the one key is selected
/// with `CellSelector`, so changes to other keys do not rebuild this row.
/// Null and empty are blank.
ComponentImplementation cellValueComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellValue',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellValue'},
        'cellId': <String, Object?>{'type': 'string'},
        'field': <String, Object?>{'type': 'string'},
      },
      'required': <Object?>['component', 'cellId'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final String? field = props.string('field');
      return buildCellFieldDisplay(
        registry: registry,
        component: 'CellValue',
        cellId: cellId,
        field: field,
        buildValue: (BuildContext context, Object? value) =>
            Text('${value ?? ''}'),
      );
    },
  );
}
