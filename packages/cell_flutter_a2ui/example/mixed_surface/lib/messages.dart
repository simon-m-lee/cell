// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';

/// The A2UI protocol messages that build the demo surface.
///
/// The surface names the mitosis catalog, so basic-catalog components
/// declare their catalog with the v1.0 reserved `@catalogId` key.
const List<Map<String, Object?>> kSurfaceMessages = <Map<String, Object?>>[
  <String, Object?>{
    'version': '1.0',
    'createSurface': <String, Object?>{
      'surfaceId': 'main',
      'catalogId': kMitosisCatalogId,
    },
  },
  <String, Object?>{
    'version': '1.0',
    'updateComponents': <String, Object?>{
      'surfaceId': 'main',
      'components': <Object?>[
        <String, Object?>{
          'id': 'root',
          'component': 'Column',
          '@catalogId': _basicCatalogId,
          'children': <Object?>['card', 'basic'],
        },
        <String, Object?>{
          'id': 'card',
          'component': 'Card',
          '@catalogId': _basicCatalogId,
          'child': 'inner',
        },
        <String, Object?>{
          'id': 'inner',
          'component': 'Column',
          '@catalogId': _basicCatalogId,
          'children': <Object?>['count', 'message', 'edit', 'inc'],
        },
        <String, Object?>{
          'id': 'count',
          'component': 'CellValue',
          'cellId': 'counter',
        },
        <String, Object?>{
          'id': 'message',
          'component': 'CellText',
          'cellId': 'message',
          'prefix': 'Message: ',
          'empty': 'none',
        },
        <String, Object?>{
          'id': 'edit',
          'component': 'CellTextField',
          'cellId': 'message',
          'label': 'Message',
        },
        <String, Object?>{
          'id': 'inc',
          'component': 'CellButton',
          'cellId': 'commands',
          'label': 'Increment',
          'payload': 'increment',
        },
        <String, Object?>{
          'id': 'basic',
          'component': 'Text',
          '@catalogId': _basicCatalogId,
          'text': 'basic catalog',
        },
      ],
    },
  },
];

const String _basicCatalogId =
    'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';
