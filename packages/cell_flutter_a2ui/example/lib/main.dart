// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';

void main() {
  final StateHandle<int> counter = Cell.state<int>(initial: 0);
  final IngressHandle<String> commands = Cell.ingress<String>();

  // This observer is the business rule. The CellButton does not contain
  // it: the button only emits the payload the WalkThrough named.
  final EgressHandle<Pulse<String>> observer = Cell.observe<Pulse<String>>(
    source: commands.cell,
    effect: (Pulse<String> pulse) {
      if (pulse.payload == 'increment') {
        counter.update((counter.cell.value ?? 0) + 1);
      }
    },
  );
  observer.start();

  final CellRegistry registry = CellRegistry()
    ..register('counter', counter.cell)
    ..register('commands', commands.cell);

  final MitosisMessageProcessor processor = MitosisMessageProcessor(
    registry: registry,
  );
  processor.processMessages(<Map<String, Object?>>[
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
            'children': <Object?>['count', 'inc'],
          },
          <String, Object?>{
            'id': 'count',
            'component': 'CellValue',
            'cellId': 'counter',
          },
          <String, Object?>{
            'id': 'inc',
            'component': 'CellButton',
            'cellId': 'commands',
            'label': 'Increment',
            'payload': 'increment',
          },
        ],
      },
    },
  ]);

  runApp(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('cell_flutter_a2ui')),
        body: MitosisA2uiSurface(
          surface: processor.model.getSurface('main')!,
          registry: registry,
        ),
      ),
    ),
  );
}

const String _basicCatalogId =
    'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';
