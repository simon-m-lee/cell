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

/// The `CellAsync` component: loading, data, or error for an async cell.
///
/// Loading (no pulse yet) shows a [CircularProgressIndicator]; data shows
/// `toString()` of the value (or the `empty` fallback); an async failure
/// renders [CellBindingError] with the error text and never escapes the
/// build.
ComponentImplementation cellAsyncComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellAsync',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellAsync'},
        'cellId': <String, Object?>{'type': 'string'},
        'empty': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/DynamicString',
        },
      },
      'required': <Object?>['component', 'cellId'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final String? empty = props.string('empty');
      final Cell cell;
      try {
        cell = registry.anyCell(cellId);
      } on CellNotFoundException {
        return CellBindingError(
          component: 'CellAsync',
          id: cellId,
          message: 'no cell',
        );
      }
      return CellAsyncBuilder<Object?>(
        cell: cell,
        builder: (BuildContext context, AsyncSnapshot<Object?> snapshot) {
          if (snapshot.hasError) {
            return CellBindingError(
              component: 'CellAsync',
              id: cellId,
              message: '${snapshot.error}',
            );
          }
          if (snapshot.hasData) {
            final Object? value = snapshot.data;
            final String text = value == null || '$value'.isEmpty
                ? (empty ?? '')
                : '$value';
            return Text(text);
          }
          return const CircularProgressIndicator(semanticsLabel: 'loading');
        },
      );
    },
  );
}
