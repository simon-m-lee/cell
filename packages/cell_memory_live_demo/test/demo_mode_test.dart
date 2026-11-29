// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_live_demo/boundary/memory.dart';
import 'package:cell_memory_live_demo/demo/demo_driver.dart';
import 'package:cell_memory_live_demo/domain/books.dart';
import 'package:cell_memory_live_demo/domain/pipeline.dart';
import 'package:cell_memory_live_demo/skin/membrane.dart';
import 'package:cell_memory_live_demo/skin/mock_mcp_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    CellGraphRegistry.forceReset();
  });

  test('DEMO_MODE completes every beat within its budget and ends with '
      'the recorded finale: books settled, ledger verified, replay with '
      'zero divergences', () async {
    final store = InMemoryMemoryStore();
    final books = KioskBooks();
    final boundary = MemoryBoundary(books: books, store: store);
    await boundary.open();
    final pipeline = OrderPipeline(books);
    final membrane = KioskMembrane(books: books, pipeline: pipeline);
    await membrane.build();
    final transcript = Cell.state<List<String>>(initial: const []);
    final provenance = Cell.state<List<ProvenanceRow>>(initial: const []);
    final adapter = MockMcpAdapter(
      membrane: membrane,
      boundary: boundary,
      transcript: transcript,
      provenance: provenance,
      pace: const Duration(milliseconds: 1),
    );
    final status = Cell.state<String>(initial: '');

    final driver = DemoDriver(
      books: books,
      pipeline: pipeline,
      boundary: boundary,
      membrane: membrane,
      adapter: adapter,
      status: status,
      // The recorded run's real pacing shrinks to milliseconds here.
      pauseUnit: const Duration(milliseconds: 1),
    );
    await driver.run().timeout(const Duration(seconds: 30));

    // The finale beat played and the scripted state is the storyboard's.
    expect(status.cell.value, contains('Demo complete'));
    expect(status.cell.value, contains('stock 27'));
    expect(books.stock.value, 27);
    expect(books.cash.value, closeTo(13.50, 0.001));
    expect(books.orders.cell.value, 3);
    // The pipeline feed filled with the three brews' stage events even
    // though they arrived through the membrane.
    expect(pipeline.feed.cell.value, hasLength(12));
    expect(transcript.cell.value!.any((l) => l.contains('rejected')), isTrue);

    // Beat 4 ran the real ReplayEngine with zero divergences.
    final replay = driver.lastReplay;
    expect(replay, isNotNull);
    expect(replay!.divergences, isEmpty);
    expect(replay.entriesReplayed, greaterThan(0));

    await boundary.dispose();
  });
}
