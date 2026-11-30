// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The v1.0 basic catalog id, carried by basic-catalog components in test
/// messages. In A2UI v1.0 a component from a non-default catalog declares
/// its catalog with the reserved `@catalogId` key; the surface's default
/// catalog here is the mitosis catalog.
const String _basicCatalogId =
    'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';

/// Pumps a `MaterialApp` → `Scaffold` → [MitosisA2uiSurface] for one
/// surface whose `Column` root has [components] as children.
///
/// The processor is created with [MitosisMessageProcessor], both built-in
/// catalogs are registered, and `processor.dispose` is a tear-down.
Future<MitosisMessageProcessor> pumpSurface(
  WidgetTester tester, {
  required CellRegistry registry,
  required List<Map<String, Object?>> components,
}) async {
  final MitosisMessageProcessor processor = MitosisMessageProcessor(
    registry: registry,
  );
  addTearDown(processor.dispose);
  processor.processMessages(<Map<String, Object?>>[
    <String, Object?>{
      'version': '1.0',
      'createSurface': <String, Object?>{
        'surfaceId': 'test',
        'catalogId': kMitosisCatalogId,
      },
    },
    <String, Object?>{
      'version': '1.0',
      'updateComponents': <String, Object?>{
        'surfaceId': 'test',
        'components': <Object?>[
          <String, Object?>{
            'id': 'root',
            'component': 'Column',
            '@catalogId': _basicCatalogId,
            'children': <Object?>[
              for (final Map<String, Object?> component in components)
                component['id'],
            ],
          },
          ...components,
        ],
      },
    },
  ]);
  final SurfaceModel<ComponentImplementation> surface = processor.model
      .getSurface('test')!;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MitosisA2uiSurface(surface: surface, registry: registry),
      ),
    ),
  );
  return processor;
}
