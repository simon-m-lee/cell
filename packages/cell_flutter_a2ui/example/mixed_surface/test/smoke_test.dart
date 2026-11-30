// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mixed_surface/messages.dart';

void main() {
  testWidgets('shows both catalogs and the button increments', (tester) async {
    final StateHandle<int> counter = Cell.state<int>(initial: 0);
    final StateHandle<String> message = Cell.state<String>(initial: 'Hello');
    final IngressHandle<String> commands = Cell.ingress<String>();
    final EgressHandle<Pulse<String>> observer = Cell.observe<Pulse<String>>(
      source: commands.cell,
      effect: (Pulse<String> pulse) {
        if (pulse.payload == 'increment') {
          counter.update((counter.cell.value ?? 0) + 1);
        }
      },
    );
    addTearDown(observer.stop);

    final CellRegistry registry = CellRegistry()
      ..register('counter', counter.cell)
      ..register('message', message.cell)
      ..register('commands', commands.cell);
    final MitosisMessageProcessor processor = MitosisMessageProcessor(
      registry: registry,
    );
    addTearDown(processor.dispose);
    processor.processMessages(kSurfaceMessages);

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

    // Basic catalog and mitosis catalog in one surface.
    expect(find.text('basic catalog'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Message: Hello'), findsOneWidget);

    await tester.tap(find.text('Increment'));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
  });
}
