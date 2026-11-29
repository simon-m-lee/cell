// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Nucleus and runtime holder behavior: blueprint immutable, mutable state
/// in exactly one holder per open.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/src/client/skin_client_cell.dart';
import 'package:test/test.dart';

import '../support/tiny_membrane.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('two constructions with different membranes have distinct runtimes '
      'and no shared mutable state', () async {
    final membraneA = await openTinyMembrane('nucleus-a');
    final membraneB = await openTinyMembrane('nucleus-b');
    addTearDown(membraneA.close);
    addTearDown(membraneB.close);

    final nucleusA = SkinClientNucleus(
      slots: (membrane: membraneA, runtime: SkinClientRuntime()),
    );
    final nucleusB = SkinClientNucleus(
      slots: (membrane: membraneB, runtime: SkinClientRuntime()),
    );

    expect(identical(nucleusA.runtime, nucleusB.runtime), isFalse,
        reason: 'one holder per construction');
    expect(identical(nucleusA.membrane, membraneA), isTrue);
    expect(identical(nucleusB.membrane, membraneB), isTrue);

    // Mutable state written through one holder is invisible to the other.
    nucleusA.runtime.applyCount = 3;
    nucleusA.runtime.closed = true;
    expect(nucleusB.runtime.applyCount, 0);
    expect(nucleusB.runtime.closed, isFalse);
  });

  test('clone shares the principal runtime and membrane but allocates its '
      'own synapses', () async {
    final membrane = await openTinyMembrane('nucleus-clone');
    addTearDown(membrane.close);
    final nucleus = SkinClientNucleus(
      slots: (membrane: membrane, runtime: SkinClientRuntime()),
    );

    final clone = nucleus.clone;

    expect(identical(clone.runtime, nucleus.runtime), isTrue,
        reason: 'clone allocates no runtime — deputy writes stay visible to '
            'the principal');
    expect(identical(clone.membrane, membrane), isTrue);
    expect(identical(clone.slots, nucleus.slots), isTrue);
    expect(identical(clone.synapses, nucleus.synapses), isFalse,
        reason: 'clone materializes a distinct Synapses registry');
    expect(identical(clone.synapses, clone.synapses), isTrue,
        reason: 'the cached materialization is stable per read');
  });

  test('evolve shares the principal runtime; synapses defaults to enabled '
      'when null', () async {
    final membrane = await openTinyMembrane('nucleus-evolve');
    addTearDown(membrane.close);
    final nucleus = SkinClientNucleus(
      slots: (membrane: membrane, runtime: SkinClientRuntime()),
    );

    final evolved = SkinClientNucleus.evolve(principal: nucleus);

    expect(identical(evolved.runtime, nucleus.runtime), isTrue,
        reason: 'evolve has no local others — the runtime walks to the '
            'principal');
    expect(identical(evolved.membrane, membrane), isTrue);
    expect(identical(evolved.synapses, evolved.synapses), isTrue);
    expect(identical(evolved.synapses, Synapses.disabled), isFalse,
        reason: 'a null synapses falls through to enabled, never disabled');
    expect(identical(evolved.synapses, nucleus.synapses), isFalse,
        reason: 'the derivative gets its own working registry');
  });

  test('SkinClientNucleus.evolve is a named constructor', () async {
    final membrane = await openTinyMembrane('nucleus-evolve-named');
    addTearDown(membrane.close);
    final nucleus = SkinClientNucleus(
      slots: (membrane: membrane, runtime: SkinClientRuntime()),
    );

    // Compile-time proof: the named-constructor call form resolves. A
    // redirecting *method* (`SkinClientNucleus evolve(...) : this._()`) is
    // parsed by Dart as a constructor declaration and would not exist as an
    // instance member — this line would not compile.
    final SkinClientNucleus evolved = SkinClientNucleus.evolve(
      principal: nucleus,
    );
    expect(identical(evolved.runtime, nucleus.runtime), isTrue);
  });

  test('the runtime turn chain is created once, in the constructor',
      () async {
    final membrane = await openTinyMembrane('nucleus-turn');
    addTearDown(membrane.close);
    final nucleus = SkinClientNucleus(
      slots: (membrane: membrane, runtime: SkinClientRuntime()),
    );

    final runtime = nucleus.runtime;
    expect(runtime.turn, isA<Future<void>>(),
        reason: 'the chain exists immediately — never lazily null at first '
            'enqueue');

    // Enqueue one tick and drain it; repeated reads keep the same holder and
    // the same chain reference (a per-read `..` getter would rebuild it).
    runtime.turn = runtime.turn.then((_) {});
    await runtime.turn;

    expect(identical(nucleus.runtime, runtime), isTrue);
    expect(identical(nucleus.runtime.turn, runtime.turn), isTrue);
  });
}
