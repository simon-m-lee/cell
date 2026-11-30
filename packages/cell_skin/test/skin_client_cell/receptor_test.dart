// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Receptor discipline: one broadcast per event, commands are never the
/// signal, drops never resume, echoes are silenced, governed commits adopt.
library;

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test(
      'one apply + one observer → exactly one resumed Pulse<WireMessage> '
      'carrying the WireResponse', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: seen.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [20]));
    await f.settle();

    expect(seen, hasLength(1),
        reason: 'the continuation owns the single broadcast');
    expect(seen.single.payload, isA<WireResponse>(),
        reason: 'observers see the resumed event, never the command');
    expect(seen.single.payload, isNot(isA<SkinCommand>()));

    observer.stop();
  });

  test('two observers → one callback each', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final first = <Pulse<WireMessage>>[];
    final second = <Pulse<WireMessage>>[];
    final o1 =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: first.add);
    final o2 =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: second.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [21]));

    expect(first, hasLength(1));
    expect(second, hasLength(1));

    o1.stop();
    o2.stop();
  });

  test('manifest resolves the reply and emits one secondary manifest event',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: seen.add);

    final manifest = await f.run(cell.manifest);

    expect(manifest.toolCount, 5);
    expect(cell.lastManifest, same(manifest));
    expect(seen.where((p) => p.payload is WireManifestResponse), hasLength(1),
        reason: 'the manifest secondary event is the only emission — no '
            'dispatcher-resumed primary event exists for this command');

    observer.stop();
  });

  test('an echoed event pulse is silenced: no re-adopt, no broadcast',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: seen.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [22]));
    await f.settle();
    expect(seen, hasLength(1));

    final applyCountBefore = cell.applyCount;
    final outcomeBefore = cell.lastOutcome;

    // Feed the cell's own emitted event back into its receptor.
    final result = cell.nucleusForTest.receptor.call(seen.single);
    if (result is Future<Pulse?>) await result;

    expect(seen, hasLength(1), reason: 'the echo produced no broadcast');
    expect(cell.applyCount, applyCountBefore,
        reason: 'the echo was not re-adopted as an apply');
    expect(identical(cell.lastOutcome, outcomeBefore), isTrue);

    observer.stop();
  });

  test('a governed commit runs only the adopt action', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<Object?>>[];
    final observer =
        Cell.observe<Pulse<Object?>>(source: cell, effect: seen.add);

    final outcome = _fakeOutcome(cell);
    final result = cell.nucleusForTest.receptor.call(
      Pulse<Object?>.governed(payload: outcome, source: cell),
    );
    if (result is Future<Pulse?>) await result;

    expect(identical(cell.lastOutcome, outcome), isTrue,
        reason: 'the governed ApplyOutcome was adopted into the cache');
    expect(cell.applyCount, 0,
        reason: 'adopt is not a membrane apply — only the adopt action ran');
    expect(seen, hasLength(1));
    expect(identical(seen.single.payload, outcome), isTrue);

    observer.stop();
  });

  test('two overlapping applies serialize on the turn chain in issue order',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final order = <int>[];
    final first = cell.invoke('home.living.thermostat', 'setTarget',
        positional: [20]).then((_) => order.add(1));
    final second = cell.invoke('home.living.thermostat', 'setTarget',
        positional: [21]).then((_) => order.add(2));

    await Future.wait([first, second]);

    expect(order, [1, 2],
        reason: 'completion order matches issue order on the shared chain');
    expect(cell.applyCount, 2);
    expect(f.thermostat.cell.value, 21);
  });

  test('a drop completes the command before any observer and never resumes',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: seen.add);
    final log = <String>[];

    final reply = Completer<ApplyOutcome<Object?>?>();
    final command = SkinApplyCommand(
      request: WireRequest(
        cellId: 'home.front.door',
        function: 'explode',
        correlationId: 'drop-1',
      ),
      reply: reply,
      wireType: SkinPulseTypes.restApplyRequest,
      onObservation: (pulse, o) {
        if (o is PulseComplete) log.add('commandComplete');
      },
    );
    // Attach the listener before the membrane work settles: an error
    // completed on an unlistened future is an unhandled async error.
    final expectation = expectLater(
      reply.future,
      throwsA(isA<SkinError>().having((e) => e.code, 'code', 'unknown_tool')),
    );
    await f.run(() async {
      final result = cell.nucleusForTest.receptor.call(command);
      if (result is Future<Pulse?>) await result;
    });
    await expectation;
    expect(log, contains('commandComplete'),
        reason: 'the synchronous drop path completes the command pulse');
    expect(seen, isEmpty,
        reason: 'a drop never calls the continuation — no observer event');
    expect(cell.lastError, isA<SkinError>());

    observer.stop();
  });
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
