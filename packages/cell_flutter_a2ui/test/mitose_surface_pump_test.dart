// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mitose_fixture/counter-plan.dart';

void main() {
  testWidgets('the emitted counter messages execute R3', (tester) async {
    final StateHandle<int> counter = Cell.state<int>(initial: 0);
    final IngressHandle<String> commands = Cell.ingress<String>();

    // The test is the harness: its observer implements the BRD rule R2.
    // The generated library never contains this observer.
    final EgressHandle<Pulse<String>> observer = Cell.observe<Pulse<String>>(
      source: commands.cell,
      effect: (Pulse<String> pulse) {
        if (pulse.payload == 'increment') {
          // R2: each accepted `increment` adds 1 to `counter`.
          counter.update((counter.cell.value ?? 0) + 1);
        }
      },
    );
    addTearDown(observer.stop);

    final CellRegistry registry = MitoseA2ui.registryFrom(<String, Cell>{
      'counter': counter.cell,
      'commands': commands.cell,
    });
    final MitosisMessageProcessor processor = MitosisMessageProcessor(
      registry: registry,
    );
    addTearDown(processor.dispose);
    processor.processMessages(MitoseA2ui.messagesFor(counterPlan));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MitosisA2uiSurface(
            surface: processor.model.getSurface('main')!,
            registry: registry,
          ),
        ),
      ),
    );

    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.text('Increment'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
  });

  test('the generated library carries no policy', () {
    final String source = MitoseA2ui.surfaceLibrary(counterPlan);

    expect(source, contains('counterSurfaceMessages'));
    expect(source, contains('counterProcessor'));
    expect(source, isNot(contains('Cell.observe')));
    expect(source, isNot(contains('txApply')));
    expect(source, isNot(contains('counter.update')));
    expect(source, isNot(contains('Cell.state')));
    expect(source, isNot(contains('Cell.ingress')));
    expect(source, isNot(contains('void main')));
  });

  test('the generated library embeds the fixture messages', () {
    final String source = MitoseA2ui.surfaceLibrary(counterPlan);

    expect(source, contains(kMitosisCatalogId));
    expect(source, contains("'cellId': 'counter'"));
    expect(source, contains("'payload': 'increment'"));
  });
}
