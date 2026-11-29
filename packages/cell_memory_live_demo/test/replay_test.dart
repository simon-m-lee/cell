// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_live_demo/boundary/memory.dart';
import 'package:cell_memory_live_demo/domain/books.dart';
import 'package:cell_memory_live_demo/domain/pipeline.dart';
import 'package:cell_memory_live_demo/skin/membrane.dart';
import 'package:cell_memory_live_demo/skin/mock_mcp_adapter.dart';
import 'package:flutter_test/flutter_test.dart';


/// The authoritative ledger entries land on the ledger stream after the
/// apply responses; poll until the expected number has arrived.
Future<List<dynamic>> settleLedger(KioskMembrane membrane, int expected) async {
  List<dynamic> entries = [];
  for (var i = 0; i < 200; i++) {
    entries = await membrane.allEntries();
    if (entries.length >= expected) return entries;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return entries;
}

void main() {
  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    CellGraphRegistry.forceReset();
  });

  test('Phase E: the ledger replays into a fresh graph with zero divergences',
      () async {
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
    );
    await adapter.start();

    // The hash chain must verify before replaying.
    await membrane.verify();

    // The replay twin registers the same graph id; the demo deliberately
    // clears the global registry first — the one test-only call the
    // replay overlay requires (same as Echo Home).
    // ignore: invalid_use_of_visible_for_testing_member
    CellGraphRegistry.forceReset();
    final twinBooks = KioskBooks();
    final twinPipeline = OrderPipeline(twinBooks);
    final twin = KioskMembrane(
      books: twinBooks,
      pipeline: twinPipeline,
      graphId: membrane.graphId,
    );
    await twin.buildGraphOnly();

    final entries = await settleLedger(membrane, 1);
    expect(entries, isNotEmpty);

    final result = await membrane.replayInto(twin);
    expect(result.divergences, isEmpty,
        reason: 'the live graph and the fresh replay twin must not diverge');
    expect(result.entriesReplayed, entries.length);

    await boundary.dispose();
  });
}
