// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Cross-layer integration audit: the seam matrix between the cell and the
/// infrastructure, the package-wide drive (principal, deputy, view,
/// transaction, compositions), and the error/pulse fidelity contracts.
library;

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('the package-wide drive: principal, deputy, view, transaction, '
      'compositions', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);

    final cell = SkinClient.open(membrane: f.membrane);
    final manifestHandle = ManifestCell.bindTo(cell);
    final ledgerSeen = <Pulse<WireMessage>>[];
    final ledgerHandle = LedgerCell.bindTo(cell, since: -1, effect: ledgerSeen.add);
    final egressSeen = <Pulse<WireMessage>>[];
    final egressHandle = EgressCell.bindTo(
      cell,
      'home.living.thermostat',
      effect: egressSeen.add,
    );
    final deputy = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );
    final view = cell.unmodifiable;

    // 1. One apply through the principal.
    final accepted = await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [20]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
    expect(cell.applyCount, 1);

    // 2. One apply through the narrowed deputy.
    final viaDeputy = await f.run(() => deputy
        .invoke('home.living.thermostat', 'setTarget', positional: [21]));
    expect(viaDeputy, isA<ApplyAccepted<Object?>>());
    expect(cell.applyCount, 2, reason: 'the deputy shares the runtime');

    // 3. The unmodifiable view seals.
    expect(
      () => view.invoke(
          'home.living.thermostat', 'setTarget', positional: [99]),
      throwsUnsupportedError,
    );

    // 4. A transaction commit through the principal adopts.
    final outcome = _fakeOutcome(cell);
    final tx = Cell.transaction();
    tx.begin([cell]);
    tx.update(cell, outcome);
    await tx.commit();
    expect(identical(cell.lastOutcome, outcome), isTrue);

    // 5. The compositions observed their lanes.
    final manifest = await f.run(cell.manifest);
    await f.settle();
    expect(identical(manifestHandle.cell.value, manifest), isTrue);
    expect(ledgerSeen.where((p) => p.payload is WireLedgerEntry), isNotEmpty);
    await f.run(() => f.thermostat.update(18));
    await f.settle();
    expect(egressSeen, isNotEmpty);
    expect(egressSeen.every((p) => p.payload is WireStateChange), isTrue);

    ledgerHandle.stop();
    egressHandle.stop();
  });

  test('the SkinCall zone is visible only inside the target gate — never '
      'inside the client dispatcher', () async {
    final gate = ZoneProbeGate();
    final target = Cell.state<int>(initial: 0, testRule: gate);
    final graph = (CellGraph.builder(graphId: 'audit-zone')
          ..register('audit-zone.t', target.cell))
        .build();
    final bindings = SkinBindingTable()
      ..register(SkinBinding.state(
        cellId: 'audit-zone.t',
        functionName: 'set',
        target: target.cell,
        nextValue: (int v) => v,
        argumentSchema: const JsonSchema(
          type: 'object',
          properties: {'v': JsonSchema(type: 'integer')},
          required: ['v'],
        ),
        positionalNames: ['v'],
      ));
    final membrane = await SkinMembrane.open(
      graph: graph,
      bindings: bindings,
      journal: RecordingJournal(),
      send: (_) {},
    );
    addTearDown(membrane.close);
    final cell = SkinClient.open(membrane: membrane);

    final zoneOutside = SkinCall.current;
    await cell.invoke('audit-zone.t', 'set', positional: [7]);

    expect(zoneOutside, isNull,
        reason: 'no zone at the client call site');
    expect(gate.sawSkinCall, hasLength(1));
    expect(gate.sawSkinCall.single, isTrue,
        reason: 'the membrane installs the zone exactly once around the '
            'target apply — the client never installs its own');
  });

  test('pulse identity: command pulses never appear on the membrane stream',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final membraneSeen = <Pulse<WireMessage>>[];
    final sub = f.membrane.responses.listen(membraneSeen.add);
    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [22]));
    await f.settle();

    expect(membraneSeen, isNotEmpty);
    expect(membraneSeen.every((p) => p.type is! SkinCommand), isTrue,
        reason: 'a command pulse must never leak onto the wire stream');

    await sub.cancel();
  });

  test('error fidelity: a membrane rejection is a Future.error(SkinError), '
      'never ApplyRejected', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    await expectLater(
      cell.invoke('home.front.door', 'explode'),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'unknown_tool')),
    );
    expect(cell.lastError, isA<SkinError>());
    expect(cell.lastOutcome, isNull);
  });

  test('dual visibility: membrane responses and cell synapses carry '
      'distinct pulse instances with equal payloads', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final cellSeen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: cellSeen.add);
    final membraneSeen = <Pulse<WireMessage>>[];
    final sub = f.membrane.responses.listen(membraneSeen.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [23]));
    await f.settle();

    final cellResponse = cellSeen.singleWhere((p) => p.payload is WireResponse);
    final membraneResponse = membraneSeen
        .firstWhere((p) => p.payload is WireResponse &&
            (p.payload as WireResponse).correlationId ==
                (cellResponse.payload as WireResponse).correlationId);

    expect(identical(cellResponse, membraneResponse), isFalse,
        reason: 'distinct Pulse instances on distinct subscription paths');
    expect(
      (cellResponse.payload as WireResponse).correlationId,
      (membraneResponse.payload as WireResponse).correlationId,
    );

    observer.stop();
    await sub.cancel();
  });
}

/// Records whether `SkinCall.current` is visible inside `action`.
final class ZoneProbeGate extends TestCell<Cell> {
  ZoneProbeGate() : super((object, {host, arguments, user}) => true);

  final List<bool> sawSkinCall = [];

  @override
  FutureOr<bool> action(
    Function action, {
    required Cell host,
    Arguments? arguments,
    ApplyCommand? command,
  }) {
    sawSkinCall.add(SkinCall.current != null);
    return super
        .action(action, host: host, arguments: arguments, command: command);
  }
}

/// A real `ApplyAccepted` receipt-backed outcome.
ApplyAccepted<Object?> _fakeOutcome(Cell cell) => ApplyAccepted<Object?>(
      null,
      ApplyLedger.receipt(
        cell: cell,
        command: (
          function: () {},
          arguments: (positionalArguments: null, namedArguments: null),
          compensation: null,
        ),
        vetted: false,
      ),
    );
