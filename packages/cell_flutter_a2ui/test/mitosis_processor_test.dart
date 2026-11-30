// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import 'support/surface_harness.dart';

/// A no-props, no-layout component used to exercise `extraComponents`.
final ComponentImplementation probe = ComponentImplementation(
  name: 'Probe',
  schema: Schema.object(),
  builder: (context, node, props, buildChild) => const SizedBox.shrink(),
);

void main() {
  group('MitosisMessageProcessor', () {
    test('registers the basic catalog and the mitosis catalog', () {
      final registry = CellRegistry();
      final processor = MitosisMessageProcessor(registry: registry);
      addTearDown(processor.dispose);

      final List<String> ids = processor.catalogs
          .map((catalog) => catalog.id)
          .toList();

      expect(
        ids[0],
        'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
      );
      expect(ids[1], kMitosisCatalogId);
    });

    test('appends extra components to the mitosis catalog', () {
      final registry = CellRegistry();
      final processor = MitosisMessageProcessor(
        registry: registry,
        extraComponents: [probe],
      );
      addTearDown(processor.dispose);

      expect(processor.binding.catalog.components['Probe'], same(probe));
    });

    testWidgets('a surface can contain a basic Text and a CellValue together', (
      tester,
    ) async {
      final counter = Cell.state<int>(initial: 7);
      final registry = CellRegistry()..register('counter', counter.cell);

      await pumpSurface(
        tester,
        registry: registry,
        components: [
          {
            'id': 'basic',
            'component': 'Text',
            '@catalogId':
                'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
            'text': 'basic catalog',
          },
          {'id': 'count', 'component': 'CellValue', 'cellId': 'counter'},
        ],
      );

      expect(find.text('basic catalog'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
    });

    test('extra catalogs are appended after the built-ins', () {
      final registry = CellRegistry();
      final extra = mitosisCatalog(
        registry: registry,
        id: 'https://example.test/extra/catalog.json',
      ).catalog;
      final processor = MitosisMessageProcessor(
        registry: registry,
        extraCatalogs: [extra],
      );
      addTearDown(processor.dispose);

      processor.processMessages(<Map<String, Object?>>[
        <String, Object?>{
          'version': '1.0',
          'createSurface': <String, Object?>{
            'surfaceId': 'extra',
            'catalogId': 'https://example.test/extra/catalog.json',
          },
        },
      ]);

      expect(processor.model.getSurface('extra'), isNotNull);
    });
  });
}
