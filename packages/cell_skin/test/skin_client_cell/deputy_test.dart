// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Deputies narrow (never widen), share the principal's runtime, adopt
/// without binding, mirror their writes to the root registry, and the
/// read-only view seals every mutating method before the gate.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

import '../skin_fixture.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('default-argument deputy returns the receiver, on the principal and '
      'on a deputy', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final fromPrincipal = await cell.deputy();
    expect(identical(fromPrincipal, cell), isTrue);

    final narrowed = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );
    final fromDeputy = await narrowed.deputy();
    expect(identical(fromDeputy, narrowed), isTrue,
        reason: 'a no-op deputy is never allocated');
  });

  test('a non-descendant DeputyContext throws StateError and creates no '
      'cell', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final baseContext = Context(type: 'base', identity: 'base-1');
    final principalContext =
        DeputyContext.sandbox(baseContext: baseContext, role: 'principal');
    final cell = SkinClient.open(
      membrane: f.membrane,
      context: principalContext,
    );

    // A descendant mandate passes.
    final narrowed = await cell.deputy(
      context: DeputyContext.sandbox(
        baseContext: principalContext,
        role: 'child',
      ),
    );
    expect(narrowed, isA<SkinClient>());

    // An unrelated mandate (different base identity lineage) violates
    // causality — the check throws synchronously.
    expect(
      () => cell.deputy(
        context: DeputyContext.sandbox(
          baseContext: Context(type: 'base', identity: 'unrelated'),
          role: 'intruder',
        ),
      ),
      throwsStateError,
    );
  });

  test('a narrowed deputy shares the principal identity and runtime; the '
      'disallowed action rejects and writes nothing', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final narrowed = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );

    // Allowed: the membrane runs.
    final accepted = await f.run(() => narrowed
        .invoke('home.living.thermostat', 'setTarget', positional: [20]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
    expect(f.thermostat.cell.value, 20);

    // Disallowed: gate rejects, no membrane write, no I/O.
    final before = f.thermostat.cell.value;
    await expectLater(
      narrowed.manifest(),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );
    expect(f.thermostat.cell.value, before);

    // Law 1 + law 2: identity and state resolve to the root principal.
    expect(identical(narrowed.runtimeForTest, cell.runtimeForTest), isTrue,
        reason: 'no deputy allocates its own runtime');
    expect(narrowed == cell, isTrue);
    expect(narrowed.hashCode, cell.hashCode);
    expect(narrowed.id, cell.id);
    expect(narrowed.nucleusForTest.bind, isNull,
        reason: 'an adopt-cell deputy never binds its principal');
  });

  test('deputy of a deputy only shrinks — a wider set stays rejected',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final first = await cell.deputy(
      testRule: SkinClient.allow(const {SkinAction.apply}),
    );
    final second = await first.deputy(
      testRule: SkinClient.allow(
        const {SkinAction.apply, SkinAction.manifest},
      ),
    );

    await expectLater(
      second.manifest(),
      throwsA(isA<SkinError>()
          .having((e) => e.code, 'code', 'policy_rejected')),
    );
    final accepted = await f.run(() => second
        .invoke('home.living.thermostat', 'setTarget', positional: [21]));
    expect(accepted, isA<ApplyAccepted<Object?>>());
  });

  test('a deputy action writes once and reaches both registries exactly '
      'once', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);

    final principalSeen = <Pulse<WireMessage>>[];
    final principalObserver =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: principalSeen.add);

    // Context-only deputy: its rule stays the principal's. (Measured: a
    // rule-narrowed deputy without `adopt` gates the resumed event pulses at
    // its own observer terminals, because terminals inherit the source rule
    // through their bind — observation and narrowing are orthogonal.)
    final narrowed = await cell.deputy(
      context: DeputyContext.sandbox(baseContext: Context.system),
    );
    final deputySeen = <Pulse<WireMessage>>[];
    final deputyObserver = Cell.observe<Pulse<WireMessage>>(
        source: narrowed, effect: deputySeen.add);

    await f.run(() => narrowed
        .invoke('home.living.thermostat', 'setTarget', positional: [21]));

    expect(f.thermostat.cell.value, 21, reason: 'exactly one write');
    expect(principalSeen, hasLength(1),
        reason: 'the root mirror delivers once to the principal registry');
    expect(deputySeen, hasLength(1),
        reason: 'the continuation delivers once to the deputy registry');

    // The same observer linked to both registries hears both deliveries.
    final both = <Pulse<WireMessage>>[];
    final bothPrincipal =
        Cell.observe<Pulse<WireMessage>>(source: cell, effect: both.add);
    final bothDeputy =
        Cell.observe<Pulse<WireMessage>>(source: narrowed, effect: both.add);
    await f.run(() => narrowed
        .invoke('home.living.thermostat', 'setTarget', positional: [22]));
    expect(both, hasLength(2));

    principalObserver.stop();
    deputyObserver.stop();
    bothPrincipal.stop();
    bothDeputy.stop();
  });

  test('the unmodifiable view seals every mutating method before the gate',
      () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);
    final view = cell.unmodifiable;

    expect(identical(cell.unmodifiable, view), isTrue,
        reason: 'the view is cached on the principal');

    final before = f.thermostat.cell.value;
    final applyCountBefore = cell.applyCount;

    expect(
      () => view.invoke(
          'home.living.thermostat', 'setTarget', positional: [99]),
      throwsUnsupportedError,
    );
    expect(() => view.manifest(), throwsUnsupportedError);
    expect(() => view.verify(), throwsUnsupportedError);

    expect(f.thermostat.cell.value, before, reason: 'no membrane call');
    expect(cell.applyCount, applyCountBefore);

    // The view's escape hatches return the view itself.
    expect(identical(view.unmodifiable, view), isTrue);
    final fromView = await view.deputy(
      context: DeputyContext.sandbox(baseContext: Context.system),
    );
    expect(identical(fromView, view), isTrue,
        reason: 'a mutable deputy around the view would be a write-through '
            'hole');
  });

  test('the view reads the shared runtime and its registry never hears '
      'principal emissions', () async {
    final f = await SkinFixture.build();
    addTearDown(f.membrane.close);
    addTearDown(f.ledger.close);
    final cell = SkinClient.open(membrane: f.membrane);
    final view = cell.unmodifiable;

    final viewSeen = <Pulse<WireMessage>>[];
    final observer =
        Cell.observe<Pulse<WireMessage>>(source: view, effect: viewSeen.add);

    final outcome = await f.run(() =>
        cell.invoke('home.living.thermostat', 'setTarget', positional: [23]));

    expect(identical(view.lastOutcome, outcome), isTrue,
        reason: 'the view reads the principal runtime through the walk');
    expect(view.applyCount, cell.applyCount);
    expect(viewSeen, isEmpty,
        reason: 'the view registry is its own; principal emissions do not '
            'reach it');

    observer.stop();
  });
}
