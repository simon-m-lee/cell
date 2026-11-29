// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_skin/cell_skin.dart';

import '../boundary/memory.dart';
import '../domain/books.dart';
import 'membrane.dart';

/// One scripted tool call's provenance row: the wire tool, the outcome,
/// the real receipt, and the memory boundary's revision/generation
/// snapshot right after the call settled.
typedef ProvenanceRow = ({
  String tool,
  String outcome,
  String? receiptId,
  int? ledgerSeq,
  int? stockRevision,
  String? stockGeneration,
  int? cashRevision,
  int? ordersRevision,
});

/// The Mock MCP agent.
///
/// Implements the real `McpAdapter` seam (start/close) over an in-process
/// scripted transport — no `dart_mcp`, no network, no LLM. Every tool
/// call travels as a `SkinPulseTypes.mcpToolsCall` wire pulse through the
/// real four-cell membrane, so the receipts, the ledger entries, and the
/// governance rejections are the framework's own.
///
/// The Mock label is carried in the pane title and every transcript line
/// begins with `mock-mcp`.
final class MockMcpAdapter implements McpAdapter {
  MockMcpAdapter({
    required this.membrane,
    required this.boundary,
    required this.transcript,
    required this.provenance,
    this.pace,
  });

  /// Optional pacing between tool calls — DEMO_MODE uses it so the
  /// recording shows every beat; tests leave it null for instant runs.
  final Duration? pace;

  final KioskMembrane membrane;

  final MemoryBoundary boundary;

  /// Newest-first transcript lines, prefixed with the Mock label.
  final StateHandle<List<String>> transcript;

  /// Newest-first provenance rows for the receipts pane.
  final StateHandle<List<ProvenanceRow>> provenance;

  bool _running = false;

  bool get isRunning => _running;

  @override
  Future<void> start() async {
    if (_running) return;
    _running = true;
    try {
      await _runScript();
    } finally {
      _running = false;
    }
  }

  @override
  Future<void> close() async {}

  Future<void> _runScript() async {
    _emit('discovery: requesting the somatic index (tool catalogue)');
    final manifest = await membrane.manifest();
    final specs = mcpToolSpecs(manifest);
    _emit('catalogue: ${specs.map((s) => s.dottedName).join(', ')}');

    await _call('reserve', 'brew', ['flat white']);
    await _call('reserve', 'brew', ['flat white']);
    await _call('reserve', 'brew', ['cold brew']);
    await _call('reserve', 'restock', [6]);
    await _call('drawer', 'settle', [5.50]);
    // The plan's denial beat: the governance gate refuses a below-zero
    // restock; the membrane reports the real ApplyRejected.
    await _call('reserve', 'restock', [-99]);
  }

  Future<void> _call(
    String cellId,
    String function,
    List<Object?> positional,
  ) async {
    if (pace != null) await Future<void>.delayed(pace!);
    _emit('call $cellId.$function(${positional.join(', ')})');
    final outcome = await membrane.applyMCP(cellId, function, positional);
    // Settle the books' writes so the provenance snapshot reads the
    // committed revisions, not a pending chain.
    await boundary.saveAll();
    final stock = await boundary.store.read('stock');
    final cash = await boundary.store.read('cash');
    final orders = await boundary.store.read('orders');

    switch (outcome) {
      case ApplyAccepted<Object?>(:final receipt):
        _emit('accepted · receipt ${receipt.id} · ledger #${receipt.ledgerSeq}');
        // Project the settled order into the UI feed from outside the
        // membrane dispatch (cell updates on unregistered cells throw
        // inside the dispatch).
        if (cellId == 'reserve' && function == 'brew') {
          final drink = positional.isEmpty ? null : positional.first;
          final price = drink is String ? KioskMembrane.menu[drink] : null;
          if (drink is String && price != null) {
            membrane.pipeline
                .recordFeed(OrderLine(drink: drink, price: price));
          }
        }
        _addProvenance(
          tool: '$cellId.$function',
          outcome: 'accepted',
          receiptId: receipt.id,
          ledgerSeq: receipt.ledgerSeq,
          stock: stock,
          cash: cash,
          orders: orders,
        );
      case ApplyRejected<Object?>(:final reason):
        _emit('rejected · ${reason ?? 'integrity gate'}');
        _addProvenance(
          tool: '$cellId.$function',
          outcome: 'rejected',
          receiptId: null,
          ledgerSeq: null,
          stock: stock,
          cash: cash,
          orders: orders,
        );
      case ApplyStaged():
        _emit('staged');
      case null:
        _emit('pending (receipt not landed)');
    }
  }

  void _addProvenance({
    required String tool,
    required String outcome,
    required String? receiptId,
    required int? ledgerSeq,
    required MemoryEnvelope? stock,
    required MemoryEnvelope? cash,
    required MemoryEnvelope? orders,
  }) {
    provenance.update([
      (
        tool: tool,
        outcome: outcome,
        receiptId: receiptId,
        ledgerSeq: ledgerSeq,
        stockRevision: stock?.revision,
        stockGeneration: stock?.generation,
        cashRevision: cash?.revision,
        ordersRevision: orders?.revision,
      ),
      ...?provenance.cell.value,
    ]);
  }

  void _emit(String line) {
    transcript.update(['mock-mcp · $line', ...?transcript.cell.value]);
  }
}
