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

/// The `CellTextField` component: a two-way string field against a
/// `ValueCell<String>` from the registry.
///
/// Writes go to the cell only — the A2UI data model is never touched.
/// A cell that is not a `ValueCell<String>` renders [CellBindingError].
ComponentImplementation cellTextFieldComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellTextField',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellTextField'},
        'cellId': <String, Object?>{'type': 'string'},
        'label': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/DynamicString',
        },
      },
      'required': <Object?>['component', 'cellId'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final String? label = props.string('label');
      final ValueCell<String> cell;
      try {
        cell = registry.cell<String>(cellId);
      } on CellNotFoundException {
        return CellBindingError(
          component: 'CellTextField',
          id: cellId,
          message: 'no cell',
        );
      } on CellTypeException {
        return CellBindingError(
          component: 'CellTextField',
          id: cellId,
          message: 'wrong cell type',
        );
      }
      return CellTextField(
        cell: cell,
        decoration: label == null ? null : InputDecoration(labelText: label),
      );
    },
  );
}
