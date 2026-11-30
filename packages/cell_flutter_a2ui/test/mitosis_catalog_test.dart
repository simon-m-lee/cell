// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart'
    show A2uiProtocolVersion, MessageProcessor;
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart' show basicCatalog;
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

/// A no-props, no-layout component used to exercise the `extra` list.
final ComponentImplementation probe = ComponentImplementation(
  name: 'Probe',
  schema: Schema.object(),
  builder: (context, node, props, buildChild) => const SizedBox.shrink(),
);

void main() {
  group('mitosisCatalog', () {
    test('defaults to the stable mitosis catalog id', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.catalog.id, kMitosisCatalogId);
    });

    test('uses the custom id', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(
        registry: registry,
        id: 'https://example.test/catalog.json',
      );

      expect(binding.catalog.id, 'https://example.test/catalog.json');
    });

    test('rejects an empty id', () {
      final registry = CellRegistry();

      expect(
        () => mitosisCatalog(registry: registry, id: ''),
        throwsArgumentError,
      );
    });

    test('targets A2UI protocol v1.0', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.catalog.protocolVersion, A2uiProtocolVersion.v1_0);
    });

    test('keeps the same registry instance, no copy and no global', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.registry, same(registry));
    });

    test('ships the six built-in components in order', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.catalog.components.keys.toList(), [
        'CellValue',
        'CellText',
        'CellButton',
        'CellTextField',
        'CellList',
        'CellAsync',
      ]);
    });

    test('appends the extra components as-is', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry, extra: [probe]);

      expect(binding.catalog.components['Probe'], same(probe));
    });

    test('forwards instructions when given', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(
        registry: registry,
        instructions: 'prefer the mitosis components',
      );

      expect(binding.catalog.instructions, 'prefer the mitosis components');
    });

    test('defaults to the mitosis catalog instructions', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.catalog.instructions, kMitosisCatalogInstructions);
      expect(binding.catalog.instructions, contains('literal registry key'));
      expect(binding.catalog.instructions, contains('CellList'));
      expect(binding.catalog.instructions, contains('field'));
      expect(binding.catalog.instructions, contains('CellDataModelAdapter'));
    });

    test('does not duplicate the basic catalog functions', () {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);

      expect(binding.catalog.functions, isEmpty);
    });

    testWidgets('createSurface accepts the mitosis catalog id', (tester) async {
      final registry = CellRegistry();
      final binding = mitosisCatalog(registry: registry);
      final processor = MessageProcessor<ComponentImplementation>(
        catalogs: [basicCatalog(), binding.catalog],
      );
      addTearDown(processor.dispose);

      processor.processMessages([
        {
          'version': '1.0',
          'createSurface': {
            'surfaceId': 'phase0',
            'catalogId': kMitosisCatalogId,
          },
        },
      ]);

      expect(processor.model.getSurface('phase0'), isNotNull);
    });
  });
}
