// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:flutter/material.dart';

import '../skin/membrane.dart';

/// The "Verify & Replay" pane: verifies the ledger's hash chain, rebuilds
/// the same graph fresh, and runs the real `ReplayEngine` into it. Zero
/// divergences is the demo's causal-integrity claim, made live.
class ReplayPane extends StatefulWidget {
  const ReplayPane({super.key, required this.membrane});

  final KioskMembrane? membrane;

  @override
  State<ReplayPane> createState() => _ReplayPaneState();
}

class _ReplayPaneState extends State<ReplayPane> {
  bool _running = false;
  String _status = 'idle';
  int? _entries;
  int? _replayed;
  int? _divergences;

  Future<void> _verifyAndReplay() async {
    final membrane = widget.membrane;
    if (membrane == null || _running) return;
    setState(() {
      _running = true;
      _status = 'verifying the ledger hash chain…';
    });
    try {
      final result = await membrane.verifyAndReplay();
      final entries = await membrane.allEntries();
      setState(() {
        _entries = entries.length;
        _replayed = result.entriesReplayed;
        _divergences = result.divergences.length;
        _status = _divergences == 0
            ? 'ZERO DIVERGENCE — replay reproduced every entry'
            : 'replay reported $_divergences divergence(s)';
      });
    } catch (error) {
      setState(() => _status = 'replay failed: $error');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final zero = _divergences == 0 && (_entries ?? 0) > 0;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Verify & Replay (ReplayEngine)',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              FilledButton.icon(
                onPressed: widget.membrane == null || _running
                    ? null
                    : _verifyAndReplay,
                icon: const Icon(Icons.history),
                label: const Text('Verify & replay'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (zero)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Zero divergence: $_replayed of $_entries ledger entries '
                'replayed into a fresh graph with no divergences.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(_status),
        ],
      ),
    );
  }
}
