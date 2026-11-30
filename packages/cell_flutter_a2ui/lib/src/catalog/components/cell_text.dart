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

/// The `CellText` component: a registry cell formatted with optional
/// [prefix], [suffix], and an [empty] fallback.
///
/// The optional literal `field` prop selects one key of a map-valued
/// cell; the prefix and suffix then apply to that field, not the whole
/// map. `prefix`, `suffix`, and `empty` may be A2UI dynamic strings
/// because they are display chrome, not registry keys. `cellId` and
/// `field` stay literals.
ComponentImplementation cellTextComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellText',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellText'},
        'cellId': <String, Object?>{'type': 'string'},
        'field': <String, Object?>{'type': 'string'},
        'prefix': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/DynamicString',
        },
        'suffix': <String, Object?>{
          r'$ref': r'common_types.json#/$defs/DynamicString',
        },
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
      final String? field = props.string('field');
      final String? prefix = props.string('prefix');
      final String? suffix = props.string('suffix');
      final String? empty = props.string('empty');
      return buildCellFieldDisplay(
        registry: registry,
        component: 'CellText',
        cellId: cellId,
        field: field,
        buildValue: (BuildContext context, Object? value) {
          final String text = value == null || '$value'.isEmpty
              ? (empty ?? '')
              : '${prefix ?? ''}$value${suffix ?? ''}';
          return Text(text);
        },
      );
    },
  );
}
