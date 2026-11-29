// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';

import '../boundary/memory.dart';
import '../domain/books.dart';
import '../domain/pipeline.dart';
import '../skin/membrane.dart';
import '../skin/mock_mcp_adapter.dart';

/// Whether the demo plays itself (the recording mode for the animated
/// GIF). `--dart-define=DEMO_MODE=true`.
const bool demoMode = bool.fromEnvironment('DEMO_MODE');

/// The deterministic demo driver.
///
/// The beats are fixed and the pacing is a fixed pause unit — no wall
/// clock, no randomness, no user input. The script is the storyboard of
/// the animated GIF:
///
/// 1. Cold boot (the books' initial state).
/// 2. The Mock MCP agent: three brews, a restock, a settlement, and the
///    below-zero restock denial.
/// 3. Sync books — the memory boundary settles every write.
/// 4. Verify & replay — the real ReplayEngine into a fresh graph;
///    the zero-divergence banner is the causal-integrity claim.
/// 5. The receipts finale: accepted receipts, ledger entries, and the
///    books' memory revisions, side by side.
///
/// The two-kiosk Firestore race and the process restart remain manual
/// beats (the runbook + the CI acceptance gate cover them).
final class DemoDriver {
  DemoDriver({
    required this.books,
    required this.pipeline,
    required this.boundary,
    required this.membrane,
    required this.adapter,
    required this.status,
    this.pauseUnit = const Duration(milliseconds: 900),
  });

  final KioskBooks books;

  final OrderPipeline pipeline;

  final MemoryBoundary boundary;

  final KioskMembrane membrane;

  final MockMcpAdapter adapter;

  /// The beat banner the kiosk tab renders during the run.
  final StateHandle<String> status;

  /// Fixed pacing unit; tests shrink it to milliseconds.
  final Duration pauseUnit;

  bool _running = false;

  bool get isRunning => _running;

  ReplayResult? lastReplay;

  Future<void> run() async {
    if (_running) return;
    _running = true;
    try {
      await _beat('Beat 1 · cold boot — stock 24, cash \$0.00, orders 0', 2);
      await _beat('Beat 2 · the Mock MCP agent drives the membrane', 1);
      await adapter.start();
      await _pause(2);
      await _beat('Beat 3 · sync books — the memory boundary settles every '
          'write', 1);
      await boundary.syncAll();
      final stock = await boundary.store.read('stock');
      await _beat('Beat 3 · stock rev ${stock?.revision} · gen '
          '${stock == null ? '—' : stock.generation.substring(0, 8)} · '
          '${books.stock.value} cups left', 2);
      await _beat('Beat 4 · verify & replay — ReplayEngine into a fresh '
          'graph', 1);
      lastReplay = await membrane.verifyAndReplay();
      final entries = await membrane.allEntries();
      await _beat(
          lastReplay!.divergences.isEmpty
              ? 'Beat 4 · ZERO DIVERGENCE — ${lastReplay!.entriesReplayed} '
                  'entries replayed, ${entries.length} recorded'
              : 'Beat 4 · replay reported ${lastReplay!.divergences.length} '
                  'divergence(s)',
          2);
      await _beat('Beat 5 · receipts finale — ${entries.length} ledger '
          'entries, every accepted receipt cross-referenced with its '
          'memory revision and generation', 2);
      await _beat('Demo complete — the books stand at stock '
          '${books.stock.value}, cash \$${books.cash.value?.toStringAsFixed(2)}, '
          'orders ${books.orders.cell.value}', 3);
    } finally {
      _running = false;
    }
  }

  Future<void> _beat(String label, int units) async {
    status.update(label);
    await _pause(units);
  }

  Future<void> _pause([int units = 1]) =>
      Future<void>.delayed(pauseUnit * units);
}
