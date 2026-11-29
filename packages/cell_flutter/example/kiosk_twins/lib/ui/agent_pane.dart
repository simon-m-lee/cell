// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';

import '../skin/mock_mcp_adapter.dart';

/// The Mock MCP pane: the scripted agent's transcript, newest first.
/// The Mock label is on screen at all times — this is a recorded
/// in-process transport, never a live LLM.
class AgentPane extends StatefulWidget {
  const AgentPane({super.key, required this.adapter, required this.transcript});

  final MockMcpAdapter? adapter;

  final StateHandle<List<String>> transcript;

  @override
  State<AgentPane> createState() => _AgentPaneState();
}

class _AgentPaneState extends State<AgentPane> {
  bool _running = false;

  Future<void> _run() async {
    final adapter = widget.adapter;
    if (adapter == null || _running) return;
    setState(() => _running = true);
    await adapter.start();
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.smart_toy_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mock MCP agent (scripted · in-process · no network)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              FilledButton.icon(
                onPressed: widget.adapter == null || _running ? null : _run,
                icon: _running
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(_running ? 'Running…' : 'Run mock MCP script'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CellListView<String>.builder(
                  cell: widget.transcript.cell,
                  reverse: true,
                  itemBuilder: (context, line, index) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.record_voice_over),
                    title: Text(line, style: const TextStyle(fontSize: 12)),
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
