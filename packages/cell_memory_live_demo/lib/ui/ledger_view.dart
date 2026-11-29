// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';

import '../skin/mock_mcp_adapter.dart';

/// One forensic ledger row (accepted mutations only — denials never land
/// in the ledger).
typedef LedgerRow = ({
  int seq,
  String receiptId,
  String cell,
  bool vetted,
});

/// The receipts pane: the Mock MCP provenance rows — wire tool, outcome,
/// receipt id, ledger sequence, and the memory boundary's revision and
/// generation snapshot taken right after each call settled.
class ReceiptsPane extends StatelessWidget {
  const ReceiptsPane({
    super.key,
    required this.provenance,
    required this.ledgerRows,
  });

  final StateHandle<List<ProvenanceRow>> provenance;

  final StateHandle<List<LedgerRow>> ledgerRows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _ColumnPane(
              title: 'Receipts (Mock MCP provenance)',
              child: CellListView<ProvenanceRow>.builder(
                cell: provenance.cell,
                reverse: true,
                itemBuilder: (context, row, index) => ListTile(
                  dense: true,
                  title: Text(
                      '${row.tool} · ${row.outcome}'
                      '${row.receiptId == null ? '' : ' · receipt ${row.receiptId!.substring(0, 8)}'}'),
                  subtitle: Text(
                    'ledger #${row.ledgerSeq ?? '—'} · stock rev '
                    '${row.stockRevision ?? '—'} gen '
                    '${row.stockGeneration == null ? '—' : row.stockGeneration!.substring(0, 8)} · '
                    'cash rev ${row.cashRevision ?? '—'} · orders rev '
                    '${row.ordersRevision ?? '—'}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ColumnPane(
              title: 'Forensic ledger (accepted only)',
              child: CellListView<LedgerRow>.builder(
                cell: ledgerRows.cell,
                reverse: true,
                itemBuilder: (context, row, index) => ListTile(
                  dense: true,
                  title: Text('#${row.seq} · ${row.cell}'),
                  subtitle: Text(
                    'receipt ${row.receiptId.substring(0, 8)} · '
                    'vetted ${row.vetted}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColumnPane extends StatelessWidget {
  const _ColumnPane({required this.title, required this.child});

  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}
