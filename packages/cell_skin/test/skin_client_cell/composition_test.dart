// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The composition cells: `Cell.state` / `Cell.observe` usages, never
/// `CellBase` subclasses.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('ManifestCell.bindTo reflects the latest manifest the client fetched',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final handle = ManifestCell.bindTo(cell);
    expect(handle.cell, isA<ValueCell<SkinManifest?>>());
    expect(handle.cell.value, isNull);

    final manifest = await f.run(cell.manifest);
    await f.settle();

    expect(identical(handle.cell.value, manifest), isTrue);
    expect(handle.cell.value?.toolCount, 5);
  });

  test('ManifestCell ignores non-manifest pulses', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final handle = ManifestCell.bindTo(cell);
    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [21]));
    await f.settle();

    expect(handle.cell.value, isNull,
        reason: 'a WireResponse never updates the manifest state');
  });

  test('LedgerCell.bindTo sees ledger entries and stops cleanly', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final handle = LedgerCell.bindTo(cell, since: -1, effect: seen.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [22]));
    await f.settle();

    expect(seen.where((p) => p.payload is WireLedgerEntry), isNotEmpty,
        reason: 'the ledger stream delivers the entry');

    handle.stop();
    final before = seen.length;
    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [23]));
    await f.settle();
    expect(seen.length, before, reason: 'stop() unlinks the observer');
  });

  test('EgressCell.bindTo sees only pulses for its cell id', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final handle =
        EgressCell.bindTo(cell, 'home.living.thermostat', effect: seen.add);

    // A change on ANOTHER cell must not reach the thermostat egress.
    await f.run(() => f.light.update(0.4));
    await f.settle();
    expect(seen, isEmpty);

    await f.run(() => f.thermostat.update(19));
    await f.settle();
    expect(seen, isNotEmpty);
    expect(seen.every((p) => p.payload is WireStateChange), isTrue);

    handle.stop();
  });
}
