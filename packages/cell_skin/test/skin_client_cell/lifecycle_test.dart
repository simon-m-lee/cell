// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Transactions honor the gate (governed commits adopt, narrowed commits
/// roll back loudly); the lifecycle is explicit: close latches, flushes
/// once, is idempotent, and never invalidates.
library;

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('Cell.transaction commit through the principal adopts the value',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<Object?>>[];
    final observer =
        Cell.observe<Pulse<Object?>>(source: cell, effect: seen.add);

    final outcome = _fakeOutcome(cell);
    final tx = Cell.transaction();
    tx.begin([cell]);
    tx.update(cell, outcome);
    await tx.commit();

    expect(identical(cell.lastOutcome, outcome), isTrue,
        reason: 'the governed commit adopted into the runtime cache');
    expect(cell.applyCount, 0,
        reason: 'adopt is not a membrane apply');
    expect(seen, hasLength(1),
        reason: 'the adopt resumed exactly one event pulse');

    observer.stop();
  });

  test('a commit through a narrowed deputy or the unmodifiable view raises '
      'TransactionValidationException and changes nothing', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final narrowed = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );
    final view = cell.unmodifiable;

    final outcome = _fakeOutcome(cell);
    for (final target in [narrowed, view]) {
      final tx = Cell.transaction();
      tx.begin([target]);
      tx.update(target, outcome);
      await expectLater(
        tx.commit(),
        throwsA(isA<TransactionValidationException>()),
      );
      expect(cell.lastOutcome, isNull,
          reason: 'the value cache is unchanged after the rollback');
      expect(cell.applyCount, 0);
    }
  });

  test('close is idempotent, flushes pending replies once with '
      'SkinError(closed), and never invalidates', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    // A pending reply at close time is flushed exactly once.
    final pending = Completer<Object?>();
    cell.runtimeForTest.pendingReplies.add(pending);
    final expectation = expectLater(
      pending.future,
      throwsA(isA<SkinError>().having((e) => e.code, 'code', 'closed')),
    );

    cell.close();
    expect(cell.isClosed, isTrue);
    cell.close(); // idempotent — no double-complete, no throw
    await expectation;

    expect(cell.isInvalidated, isFalse,
        reason: 'close is not invalidation — that is the policy flag');

    // Commands issued after close fail fast with no membrane call.
    final before = f.thermostat.cell.value;
    await expectLater(
      cell.invoke('home.living.thermostat', 'setTarget', positional: [25]),
      throwsA(isA<SkinError>().having((e) => e.code, 'code', 'closed')),
    );
    expect(cell.applyCount, 0);
    expect(f.thermostat.cell.value, before,
        reason: 'no membrane call after close');
  });

  test('an invalidated governed deputy drops the next command before any '
      'membrane call — the public future stays pending', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final policy = EphemeralPolicy<Cell>(
      onEvent: (object,
              {required cell, arguments, required policy, user}) =>
          (events: 1),
      onInvalidate: (nucleus) => true,
      eventLimit: 1,
    );
    final governed = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
      ephemeralPolicy: policy,
    );

    // The first command is delivered, then the policy invalidates the cell.
    final accepted = await f.run(() => governed
        .invoke('home.living.thermostat', 'setTarget', positional: [20]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
    expect(governed.isInvalidated, isTrue);

    // The next command drops at the receptor before the dispatcher: no
    // membrane call, and the reply never completes.
    final applyCountBefore = cell.applyCount;
    final second = governed
        .invoke('home.living.thermostat', 'setTarget', positional: [21]);
    await expectLater(
      second.timeout(const Duration(milliseconds: 300)),
      throwsA(isA<TimeoutException>()),
      reason: 'the public future stays pending — check isInvalidated '
          'before driving a governed handle',
    );
    expect(cell.applyCount, applyCountBefore,
        reason: 'the command was dropped before any membrane call');
  });

  test('a public apply and a concurrent manifest share one chain and one '
      'lock without deadlocking', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final results = await Future.wait([
      f.run(() => cell
          .invoke('home.living.thermostat', 'setTarget', positional: [21])),
      f.run(cell.manifest),
    ]);

    expect(results[0], isA<ApplyAccepted<Object?>>());
    expect((results[1] as SkinManifest).toolCount, 5);
    expect(cell.applyCount, 1);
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
