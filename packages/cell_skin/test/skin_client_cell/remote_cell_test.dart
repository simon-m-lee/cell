// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// `RemoteClient`: the deputy variant — apply through the transport, observe
/// through the bound stream, no manifest/verify/ledger authority, and the
/// inherited narrowing pipeline.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('RemoteClient.inProcess behaves like RemoteClient.inProcess',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final remote = RemoteClient.inProcess(cell, 'home.living.thermostat');
    expect(remote, isA<Cell>());

    final outcome =
        await f.run(() => remote.invoke('home.living.thermostat', 'setTarget',
            positional: [18]));
    expect(outcome, isA<ApplyAccepted<Object?>>());
    expect(f.thermostat.cell.value, 18);

    final changes = <Pulse<WireMessage>>[];
    final subscription = remote.observe('home.living.thermostat').listen(changes.add);
    await f.run(() => f.thermostat.update(17));
    await f.settle();
    expect(changes, isNotEmpty);
    expect(changes.last.payload, isA<WireStateChange>());

    await subscription.cancel();
  });

  test('apply routes through the transport closure — never a membrane '
      'request', () async {
    final calls = <WireMessage>[];
    final observeStreams = <String>[];
    final remote = RemoteClient.remote(
      boundCellId: 'remote.target',
      transport: (message, type) {
        calls.add(message);
        expect(type, SkinPulseTypes.restApplyRequest);
        return Future.value(WireResponse(
          correlationId: (message as WireRequest).correlationId,
          pendingReceipt: true,
        ));
      },
      observeStream: (cellId) {
        observeStreams.add(cellId);
        return const Stream.empty();
      },
    );

    final outcome =
        await remote.invoke('remote.target', 'set', positional: [7]);

    expect(calls, hasLength(1));
    expect((calls.single as WireRequest).cellId, 'remote.target');
    expect(outcome, isNull, reason: 'pendingReceipt maps to null');
    expect(remote.applyCount, 1);
    expect(remote.lastOutcome, isNull);
  });

  test('manifest and verify are sealed; ledger is unsupported', () async {
    final remote = RemoteClient.remote(
      boundCellId: 'remote.target',
      transport: (message, type) =>
          Future.value(const WireError(correlationId: 'e', code: 'x', message: 'x')),
      observeStream: (cellId) => const Stream.empty(),
    );

    expect(remote.manifest, throwsUnsupportedError);
    expect(remote.verify, throwsUnsupportedError);
    expect(remote.ledger, throwsA(isA<SkinError>().having(
        (e) => e.code, 'code', 'not_supported')));
  });

  test('modifiable is narrowed to the apply action', () async {
    final remote = RemoteClient.remote(
      boundCellId: 'remote.target',
      transport: (message, type) =>
          Future.value(const WireError(correlationId: 'e', code: 'x', message: 'x')),
      observeStream: (cellId) => const Stream.empty(),
    );

    final actions = remote.modifiable
        .map((fn) => remote.actionOf(fn))
        .whereType<SkinAction>()
        .toSet();
    expect(actions, {SkinAction.apply});
    expect(remote.modifiable.where((fn) => remote.actionOf(fn) == null),
        hasLength(1), reason: 'the framework apply<dynamic>');
  });

  test('observe returns the bound observation stream exactly', () async {
    final observed = <String>[];
    final remote = RemoteClient.remote(
      boundCellId: 'remote.target',
      transport: (message, type) =>
          Future.value(const WireError(correlationId: 'e', code: 'x', message: 'x')),
      observeStream: (cellId) {
        observed.add(cellId);
        return const Stream.empty();
      },
    );

    await remote.observe('anything').toList();
    expect(observed, ['remote.target'],
        reason: 'the stream factory is called with the BOUND id, not the '
            'argument');
  });

  test('a narrowed RemoteClient deputy still rejects the disallowed action',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);
    final remote = RemoteClient.inProcess(cell, 'home.living.thermostat');

    final narrowed = await remote.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );

    // The remote has only the apply tear-off; a foreign tear-off is not
    // vetted by the rule. The inherited pipeline narrows what remains.
    final outcome = await f.run(() => narrowed.invoke(
        'home.living.thermostat', 'setTarget', positional: [19]));
    expect(outcome, isA<ApplyAccepted<Object?>>());

    // A narrower remote deputy can still strip the apply action.
    final stripped = await narrowed.deputy(
      testRule: SkinClient.allow(const <SkinAction>{}),
    );
    await expectLater(
      stripped.invoke(
          'home.living.thermostat', 'setTarget', positional: [20]),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );
  });
}
