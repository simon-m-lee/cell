// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:cell_tissue/cell_tissue.dart';
import 'package:flutter/material.dart';

const String _basicCatalogId =
    'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';

void main() {
  final StateHandle<Map<String, Object?>> user =
      Cell.state<Map<String, Object?>>(
        initial: <String, Object?>{'name': 'Simon', 'city': 'HK'},
      );
  final TissueList<Map<String, Object?>> bags =
      TissueList<Map<String, Object?>>.of(<Map<String, Object?>>[
        <String, Object?>{'id': '1', 'label': 'One'},
        <String, Object?>{'id': '2', 'label': 'Two'},
      ]);
  final Completer<String> quoteCompleter = Completer<String>();
  final Cell quote = Cell.fromFuture<String>(
    quoteCompleter.future,
    journal: RecordingJournal(),
  );

  final CellRegistry registry = CellRegistry()
    ..register('user', user.cell)
    ..register('bags', bags)
    ..register('quote', quote);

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
            'children': <Object?>['name', 'modelName', 'bags', 'quote'],
          },
          <String, Object?>{
            'id': 'name',
            'component': 'CellValue',
            'cellId': 'user',
            'field': 'name',
          },
          <String, Object?>{
            'id': 'modelName',
            'component': 'Text',
            '@catalogId': _basicCatalogId,
            'text': <String, Object?>{'@path': '/user/name'},
          },
          <String, Object?>{
            'id': 'bags',
            'component': 'CellList',
            'cellId': 'bags',
            'titleField': 'label',
            'subtitleField': 'id',
          },
          <String, Object?>{
            'id': 'quote',
            'component': 'CellAsync',
            'cellId': 'quote',
            'empty': 'no quote yet',
          },
        ],
      },
    },
  ]);

  // The adapter is host code beside the surface. Only the listed cells
  // are projected; components never write the model themselves.
  final CellDataModelAdapter adapter = CellDataModelAdapter(
    registry: registry,
    model: processor.model.getSurface('main')!.dataModel,
    bindings: <CellModelBinding>[
      const CellModelBinding(cellId: 'user', path: '/user'),
      const CellModelBinding(cellId: 'bags', path: '/bags'),
    ],
  );
  adapter.start();

  runApp(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('advanced_bindings')),
        body: Column(
          children: <Widget>[
            Expanded(
              child: MitosisA2uiSurface(
                surface: processor.model.getSurface('main')!,
                registry: registry,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                FilledButton(
                  onPressed: () {
                    bags.add(<String, Object?>{
                      'id': '${bags.length + 1}',
                      'label': 'Bag ${bags.length + 1}',
                    });
                  },
                  child: const Text('Add bag'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () {
                    if (!quoteCompleter.isCompleted) {
                      quoteCompleter.complete('quote!');
                    }
                  },
                  child: const Text('Complete quote'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
