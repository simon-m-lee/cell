// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The apply gateway: every mutation goes through `apply` →
/// `validate.action`; the capability manifest lists the stable tear-offs;
/// the narrowing rule gates by action and tolerates foreign hosts.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('every mutating tear-off is in modifiable and maps to its action',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final actions = cell.modifiable
        .map((fn) => cell.actionOf(fn))
        .whereType<SkinAction>()
        .toSet();
    expect(actions,
        {SkinAction.apply, SkinAction.manifest, SkinAction.verify});

    // Exactly one manifest member is the framework's own `apply<dynamic>`,
    // which is not one of the cell's action tear-offs.
    final frameworkOnly = cell.modifiable
        .where((fn) => cell.actionOf(fn) == null)
        .toList();
    expect(frameworkOnly, hasLength(1));
  });

  test('a rejected tear-off surfaces as policy_rejected with zero I/O',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(
      membrane: f.membrane,
      testRule: SkinClient.allow(const {}),
    );

    final before = f.thermostat.cell.value;
    await expectLater(
      cell.invoke('home.living.thermostat', 'setTarget', positional: [21]),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );

    expect(cell.applyCount, 0,
        reason: 'the tear-off never entered the instruction — no membrane '
            'call');
    expect(f.thermostat.cell.value, before,
        reason: 'no I/O happened through the membrane');
    expect(cell.lastOutcome, isNull);
  });

  test('an allowed tear-off runs the membrane and resolves the reply',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(
      membrane: f.membrane,
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );

    final accepted = await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [21]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
    expect(f.thermostat.cell.value, 21);
    expect(cell.applyCount, 1);
    expect(cell.lastOutcome, same(accepted));
  });

  test('instruction failures keep their original types', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    await expectLater(
      cell.invoke('home.front.door', 'explode'),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'unknown_tool')
          .having((e) => e.code, 'code', isNot('policy_rejected'))),
    );
    expect(cell.applyCount, 1, reason: 'the membrane round-trip happened');
    expect(cell.lastError, isA<SkinError>());
  });

  test('the narrowing rule tolerates a foreign host', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);
    final rule = SkinClient.allow(const {SkinAction.apply});

    // An observer terminal inherits the source's rule through its bind and
    // validates with ITSELF as host — the rule must not cast the host.
    final foreign = Cell.state<int>(initial: 0).cell;
    final tearOff =
        cell.modifiable.firstWhere((fn) => cell.actionOf(fn) != null);

    expect(
      rule.action(tearOff, host: foreign),
      isFalse,
      reason: 'a foreign host never vets a SkinClient tear-off',
    );
    expect(rule.action((_) {}, host: foreign), isFalse,
        reason: 'a bare Function is not a command');
    expect(rule.call('a plain argument', host: foreign), isTrue,
        reason: 'non-function objects pass through');
  });

  test('observers only ever see event pulses — never commands', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final seen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: seen.add);

    await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [22]));
    await f.run(cell.manifest);

    expect(seen, isNotEmpty);
    expect(seen.every((p) => p.type is! SkinCommand), isTrue,
        reason: 'the command is not the signal');
    expect(seen.every((p) => p.payload is! SkinCommand), isTrue);

    observer.stop();
  });

  test('manifest and verify go through the same gate', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(
      membrane: f.membrane,
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );

    await expectLater(
      cell.manifest(),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );
    await expectLater(
      cell.verify(),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );

    // With the full set they pass.
    final open = SkinClient.open(
      membrane: f.membrane,
      testRule: SkinClient.allow(
        const {SkinAction.apply, SkinAction.manifest, SkinAction.verify},
      ),
    );
    final manifest = await f.run(open.manifest);
    expect(manifest.toolCount, 5);
    await f.run(open.verify);
    expect(open.verifySucceededForTest, isTrue);
  });
}
