// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0 seam stub: `implements Cell` exactly as cell_memory plans to do.
// Every member the analyzer demanded is stubbed; members the stub has no
// honest behaviour for throw UnimplementedError. The stub records the only
// public ingress there is on the Cell interface: apply().

import 'dart:async';

import 'package:cell/cell.dart';

/// A probe cell built with `implements Cell` — the shape `cell_memory`
/// plans for [Cell]-conforming `MemoryCell`.
final class StubCell implements Cell {
  /// Creates a stub cell.
  StubCell({
    this.id = 'stub-cell',
    Context context = Context.system,
    TestCell validate = TestCell.allowAll,
  })  : _context = context,
        _validate = validate;

  @override
  final String id;

  final Context _context;

  final TestCell _validate;

  /// Every [Cell.apply] call this stub received, with its `tx` argument.
  final applyCalls = <({ApplyCommand command, ApplyTransactionScope? tx})>[];

  /// Payloads delivered through synapses, if the framework ever delivers.
  /// Seam 4.3 exists to find out whether this list can be populated.
  final receivedPayloads = <Object?>[];

  @override
  FutureOr<ApplyOutcome<R>> apply<R>(
    ApplyCommand command, {
    ApplyTransactionScope? tx,
  }) {
    applyCalls.add((command: command, tx: tx));
    return ApplyRejected<R>(_receiptFor(command), reason: 'stub');
  }

  ApplyReceipt _receiptFor(ApplyCommand command) => (
        id: 'stub-receipt-${applyCalls.length}',
        cell: this,
        function: command.function,
        arguments: command.arguments,
        timestamp: DateTime.now(),
        txSequence: null,
        vetted: false,
        ledgerSeq: null,
        pulseDigest: null,
        receptorVersion: null,
        ruleVersion: null,
        contextVersion: null,
      );

  @override
  FutureOr<Cell> deputy({
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    EphemeralPolicy? ephemeralPolicy,
    Synapses synapses = Synapses.enabled,
  }) =>
      throw UnimplementedError('StubCell.deputy');

  @override
  ModifiableAsync<Cell> get async => throw UnimplementedError('StubCell.async');

  @override
  Context get context => _context;

  @override
  bool get isGoverned => false;

  @override
  bool get isInvalidated => false;

  @override
  bool get isTerminal => false;

  @override
  Iterable<Function> get modifiable => const [];

  @override
  Cell get unmodifiable => throw UnimplementedError('StubCell.unmodifiable');

  @override
  TestCell get validate => _validate;
}

/// A probe cell built the way the framework's own test fixtures are built:
/// `extends CellBase`. The framework's `RecordingCell` does exactly this.
final class RecorderCell extends CellBase {
  /// Creates a recorder cell. [synapses] is kept reachable so an external
  /// owner can wire egress with `synapses.link(recorder, downstreamCell: …)`.
  RecorderCell({super.bind, super.synapses})
      : super(
          receptor: Receptor((cell, pulse, {user}) {
            (cell as RecorderCell)
              ..receivedPulses.add(pulse)
              ..receivedPayloads.add(pulse.payload);
            return pulse;
          }),
        );

  /// Pulses delivered to the recorder through synapses.
  final receivedPulses = <Pulse>[];

  /// Payloads delivered to the recorder through synapses.
  final receivedPayloads = <Object?>[];
}
