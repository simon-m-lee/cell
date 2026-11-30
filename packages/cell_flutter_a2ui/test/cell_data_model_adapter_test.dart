// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:cell_tissue/cell_tissue.dart';
import 'package:flutter_test/flutter_test.dart';

/// A real `DataModel` from a real surface, per the Phase 2 testing
/// contract. Returns the model and the registry sharing the processor.
(DataModel, CellRegistry) makeModelHarness() {
  final CellRegistry registry = CellRegistry();
  final MitosisMessageProcessor processor = MitosisMessageProcessor(
    registry: registry,
  );
  addTearDown(processor.dispose);
  processor.processMessages(<Map<String, Object?>>[
    <String, Object?>{
      'version': '1.0',
      'createSurface': <String, Object?>{
        'surfaceId': 'model',
        'catalogId': kMitosisCatalogId,
      },
    },
  ]);
  final DataModel model = processor.model.getSurface('model')!.dataModel;
  return (model, registry);
}

void main() {
  group('CellDataModelAdapter', () {
    test('push copies a scalar cell into the model', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'hello');
      registry.register('user', user.cell);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'user', path: '/user')],
      );
      addTearDown(adapter.dispose);

      adapter.push();

      expect(model.get('/user'), 'hello');
    });

    test('start pushes once and cell updates reach the model', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'hello');
      registry.register('user', user.cell);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'user', path: '/user')],
      );
      addTearDown(adapter.dispose);

      adapter.start();
      expect(model.get('/user'), 'hello');

      user.update('world');

      expect(model.get('/user'), 'world');
    });

    test('both pulls a model write onto the cell', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'a');
      registry.register('user', user.cell);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [
          const CellModelBinding(
            cellId: 'user',
            path: '/user',
            direction: CellModelDirection.both,
          ),
        ],
      );
      addTearDown(adapter.dispose);

      adapter.start();

      model.set('/user', 'b');

      expect(user.cell.value, 'b');
    });

    test('the loop guard limits one user change to one write each way', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'a');
      registry.register('user', user.cell);
      final List<Object?> modelWrites = <Object?>[];
      final List<Object?> cellPulses = <Object?>[];
      model.subscribe<Object?>('/user', (Object? value) {
        modelWrites.add(value);
      });
      final EgressHandle<Pulse<Object?>> observer =
          Cell.observe<Pulse<Object?>>(
            source: user.cell,
            effect: (Pulse<Object?> pulse) {
              cellPulses.add(pulse.payload);
            },
          );
      addTearDown(observer.stop);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [
          const CellModelBinding(
            cellId: 'user',
            path: '/user',
            direction: CellModelDirection.both,
          ),
        ],
      );
      addTearDown(adapter.dispose);

      adapter.start();
      modelWrites.clear();
      cellPulses.clear();

      user.update('c');

      expect(modelWrites, ['c']);
      expect(cellPulses, ['c']);
      expect(model.get('/user'), 'c');
    });

    test('a two-way binding on a list is rejected at start', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final TissueList<String> bags = TissueList<String>.of(['a']);
      registry.register('bags', bags);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [
          const CellModelBinding(
            cellId: 'bags',
            path: '/bags',
            direction: CellModelDirection.both,
          ),
        ],
      );
      addTearDown(adapter.dispose);

      expect(adapter.start, throwsArgumentError);
    });

    test('a custom object is reported and never written into the model', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<Object> user = Cell.state<Object>(
        initial: DateTime(2026),
      );
      registry.register('user', user.cell);
      final List<CellModelSyncError> reported = <CellModelSyncError>[];
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'user', path: '/user')],
        onError: reported.add,
      );
      addTearDown(adapter.dispose);

      adapter.push();

      expect(adapter.errors, hasLength(1));
      expect(adapter.errors.single.cellId, 'user');
      expect(reported, hasLength(1));
      expect(model.get('/user'), isNull);
    });

    test('an unknown cell id fails fast at start', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'missing', path: '/missing')],
      );
      addTearDown(adapter.dispose);

      expect(adapter.start, throwsArgumentError);
    });

    test('a pointer without a leading slash is rejected', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();

      expect(
        () => CellDataModelAdapter(
          registry: registry,
          model: model,
          bindings: [const CellModelBinding(cellId: 'user', path: 'user/name')],
        ),
        throwsArgumentError,
      );
    });

    test('dispose drops listeners; later cell updates stay unprojected', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'hello');
      registry.register('user', user.cell);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'user', path: '/user')],
      );
      adapter.start();
      adapter.dispose();

      user.update('ignored');

      expect(model.get('/user'), 'hello');
    });

    test('a TissueList of strings projects as a JSON array', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final TissueList<String> bags = TissueList<String>.of(['a', 'b', 'c']);
      registry.register('bags', bags);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'bags', path: '/bags')],
      );
      addTearDown(adapter.dispose);

      adapter.push();

      expect(model.get('/bags'), ['a', 'b', 'c']);
    });

    test('start twice throws StateError', () {
      final (DataModel model, CellRegistry registry) = makeModelHarness();
      final StateHandle<String> user = Cell.state<String>(initial: 'hello');
      registry.register('user', user.cell);
      final CellDataModelAdapter adapter = CellDataModelAdapter(
        registry: registry,
        model: model,
        bindings: [const CellModelBinding(cellId: 'user', path: '/user')],
      );
      addTearDown(adapter.dispose);

      adapter.start();
      expect(adapter.start, throwsStateError);
    });
  });
}
