// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:cell/cell.dart';
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import '../../registry/cell_registry.dart';
import '../../registry/cell_registry_exception.dart';
import 'binding_error.dart';

/// The `CellButton` component: on press, emits [payload] (a literal string)
/// into the ingress cell named by `cellId`, then fires an optional A2UI
/// action.
///
/// The cell must be an ingress, not a stateful [ValueCell]: a `CellButton`
/// bound to a state cell renders [CellBindingError] instead of a button.
/// The action runs after the cell write and a failure in it does not roll
/// the write back.
ComponentImplementation cellButtonComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellButton',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellButton'},
        'cellId': <String, Object?>{'type': 'string'},
        'label': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/DynamicString',
        },
        'payload': <String, Object?>{'type': 'string', 'default': ''},
        'action': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/Action',
        },
      },
      'required': <Object?>['component', 'cellId', 'label'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final String label = props.string('label') ?? ' ';
      final String payload = props.string('payload') ?? '';
      final Cell target;
      try {
        target = registry.anyCell(cellId);
      } on CellNotFoundException {
        return CellBindingError(
          component: 'CellButton',
          id: cellId,
          message: 'no cell',
        );
      }
      if (target is ValueCell<Object?>) {
        return CellBindingError(
          component: 'CellButton',
          id: cellId,
          message: 'expects an ingress cell',
        );
      }
      return FilledButton(
        onPressed: () {
          try {
            registry.emitString(cellId, payload);
          } on CellNotFoundException {
            // The cell disappeared between build and press. No-op.
            return;
          } on CellTypeException {
            // The cell changed shape between build and press. No-op.
            return;
          }
          final NodeAction? action = props.action('action');
          if (action != null) {
            unawaited(action());
          }
        },
        child: Text(label),
      );
    },
  );
}
