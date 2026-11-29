// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Cell wiring and identity: construction through `fromNucleus`, field
/// forwarding, and the unchanged public surface.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';
import '../support/tiny_membrane.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('two opens have distinct runtimes; a write on one leaves the other '
      'untouched', () async {
    final membraneA = await openTinyMembrane('identity-a');
    final membraneB = await openTinyMembrane('identity-b');
    addTearDown(membraneA.close);
    addTearDown(membraneB.close);

    final cellA = SkinClient.open(membrane: membraneA);
    final cellB = SkinClient.open(membrane: membraneB);

    expect(identical(cellA.runtimeForTest, cellB.runtimeForTest), isFalse,
        reason: 'one holder per open');

    cellA.runtimeForTest.lastOutcome = _fakeOutcome(cellA);
    cellA.runtimeForTest.applyCount = 5;
    expect(cellB.lastOutcome, isNull);
    expect(cellB.applyCount, 0);
    expect(cellA.lastOutcome, isA<ApplyAccepted<Object?>>());
    expect(cellA.membrane, same(membraneA));
    expect(cellB.membrane, same(membraneB));
  });

  test('the inherited deputy with default arguments returns this', () async {
    final membrane = await openTinyMembrane('identity-deputy');
    addTearDown(membrane.close);
    final cell = SkinClient.open(membrane: membrane);

    final deputy = await cell.deputy();
    expect(identical(deputy, cell), isTrue,
        reason: 'no custom deputy yet — the inherited default returns this');
    expect(cell == deputy, isTrue, reason: 'identity resolves to the root');
  });

  test('unmodifiable is a cached view', () async {
    final membrane = await openTinyMembrane('identity-unmodifiable');
    addTearDown(membrane.close);
    final cell = SkinClient.open(membrane: membrane);

    expect(identical(cell.unmodifiable, cell.unmodifiable), isTrue,
        reason: 'the framework caches the read-only deputy');
  });

  test('Cell.id is non-empty and never the membrane string identity',
      () async {
    final membrane = await openTinyMembrane('identity-id');
    addTearDown(membrane.close);
    final cell = SkinClient.open(membrane: membrane);

    expect(cell.id, isNotEmpty);
    expect(cell.id, isNot(membrane.toString()),
        reason: 'no domain key; the framework id namespace is untouched');
  });

  test('the public surface matches SkinClient exactly', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);

    final cell = SkinClient.open(membrane: f.membrane);

    // invoke (the former SkinClient.apply): accepted + the target changed.
    final accepted = await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [19]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
    expect(f.thermostat.cell.value, 19);

    // manifest: the catalogue.
    final manifest = await f.run(cell.manifest);
    expect(manifest.toolCount, 5);

    // verify: requires the bound ledger.
    await f.run(cell.verify);

    // events / observe / ledger: the plain stream accessors.
    expect(cell.events, same(f.membrane.responses));
    expect(
        cell.observe('home.living.thermostat'), isA<Stream<Pulse<WireMessage>>>());
    expect(cell.ledger(), isA<Stream<Pulse<WireMessage>>>());
  });

  test('SkinClient throws SkinError for exposure misses, like SkinClient',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);

    final cell = SkinClient.open(membrane: f.membrane);
    await expectLater(
      f.run(() => cell.invoke('home.front.door', 'explode')),
      throwsA(isA<SkinError>().having((e) => e.code, 'code', 'unknown_tool')),
    );
  });
}

/// A real `ApplyAccepted` receipt-backed outcome, for runtime-cache writes.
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
