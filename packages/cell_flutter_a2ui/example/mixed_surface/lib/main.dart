// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter/material.dart';

import 'messages.dart';

void main() {
  final StateHandle<int> counter = Cell.state<int>(initial: 0);
  final StateHandle<String> message = Cell.state<String>(initial: 'Hello');
  final IngressHandle<String> commands = Cell.ingress<String>();

  // App code, not a catalog component: the stand-in for a
  // Mitose-generated graph. It increments the counter whenever the
  // commands ingress receives 'increment'.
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
    ..register('message', message.cell)
    ..register('commands', commands.cell);

  final MitosisMessageProcessor processor = MitosisMessageProcessor(
    registry: registry,
  );
  processor.processMessages(kSurfaceMessages);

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
