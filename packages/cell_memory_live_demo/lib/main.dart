// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:flutter/material.dart';

import 'boundary/memory.dart';
import 'boundary/stores.dart';
import 'demo/demo_driver.dart';
import 'domain/books.dart';
import 'domain/pipeline.dart';
import 'skin/membrane.dart';
import 'skin/mock_mcp_adapter.dart';
import 'ui/kiosk.dart';
import 'ui/ledger_view.dart';

/// Kiosk Twins — Phase E: the Skin membrane is open.
///
/// The books live behind the memory boundary; the Flow pipeline is the
/// domain's single write path; the `SkinMembrane` exposes the three
/// tools (`reserve.brew`, `reserve.restock`, `drawer.settle`) to the
/// Mock MCP agent, whose accepted calls land in the forensic ledger and
/// whose denials surface as real `ApplyRejected`s.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final store = await selectStore();
  final books = KioskBooks();
  final boundary = MemoryBoundary(books: books, store: store, ownsStore: true);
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
    // DEMO_MODE paces the tool calls so the recording shows each beat.
    pace: demoMode ? const Duration(milliseconds: 900) : null,
  );

  final ledgerRows = Cell.state<List<LedgerRow>>(initial: const []);

  // DEMO_MODE: the recorded run plays the fixed beats itself — no wall
  // clock, no randomness, no user input. The status cell drives the
  // beat banner in the kiosk tab.
  final demoStatus = Cell.state<String>(initial: '');
  if (demoMode) {
    DemoDriver(
      books: books,
      pipeline: pipeline,
      boundary: boundary,
      membrane: membrane,
      adapter: adapter,
      status: demoStatus,
    ).run();
  }

  membrane.entries.listen((entry) {
    ledgerRows.update([
      (
        seq: entry.seq,
        receiptId: entry.receipt.id,
        cell: entry.receipt.cell.id,
        vetted: entry.receipt.vetted,
      ),
      ...?ledgerRows.cell.value,
    ]);
  });

  runApp(KioskTwinsApp(
    books: books,
    boundary: boundary,
    pipeline: pipeline,
    membrane: membrane,
    adapter: adapter,
    transcript: transcript,
    provenance: provenance,
    ledgerRows: ledgerRows,
    demoStatus: demoMode ? demoStatus : null,
  ));
}

class KioskTwinsApp extends StatelessWidget {
  const KioskTwinsApp({
    super.key,
    required this.books,
    required this.pipeline,
    this.boundary,
    this.membrane,
    this.adapter,
    this.transcript,
    this.provenance,
    this.ledgerRows,
    this.demoStatus,
  });

  final KioskBooks books;

  final OrderPipeline pipeline;

  final MemoryBoundary? boundary;

  final KioskMembrane? membrane;

  final MockMcpAdapter? adapter;

  final StateHandle<List<String>>? transcript;

  final StateHandle<List<ProvenanceRow>>? provenance;

  final StateHandle<List<LedgerRow>>? ledgerRows;

  final StateHandle<String>? demoStatus;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kiosk Twins',
      theme: ThemeData(colorSchemeSeed: Colors.brown),
      home: KioskScreen(
        books: books,
        pipeline: pipeline,
        boundary: boundary,
        membrane: membrane,
        adapter: adapter,
        transcript: transcript,
        provenance: provenance,
        ledgerRows: ledgerRows,
        demoStatus: demoStatus,
      ),
    );
  }
}
