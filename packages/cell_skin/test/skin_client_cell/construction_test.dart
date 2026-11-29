// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Construction seam: `SkinClient` constructs through
/// `CellBase.fromNucleus` via the `open()` factory.
library;

import 'package:cell/cell.dart';
import 'package:cell_skin/src/client/skin_client_cell.dart';
import 'package:test/test.dart';

import '../support/tiny_membrane.dart';

void main() {
  setUp(CellGraphRegistry.forceReset);

  test('SkinClient.open constructs a live cell through fromNucleus',
      () async {
    final membrane = await openTinyMembrane('construction-open');
    addTearDown(membrane.close);

    final cell = SkinClient.open(membrane: membrane);

    expect(cell, isA<Cell>());
    // The framework activated the nucleus and the inherited surface works.
    expect(cell.id, isNotEmpty);
    expect(cell.context, Context.system);
    expect(cell.membrane, same(membrane));
  });

  test('a fresh nucleus is stored as-is; an activated one is silently '
      'swapped by the framework', () async {
    final membrane = await openTinyMembrane('construction-swap');
    addTearDown(membrane.close);
    final nucleus = SkinClientNucleus(
      slots: (membrane: membrane, runtime: SkinClientRuntime()),
    );

    // First construction activates the nucleus and stores it as-is.
    final first = SkinClient.fromNucleus(nucleus);
    expect(identical(first.nucleusForTest, nucleus), isTrue);

    // Second construction with the SAME (now activated) nucleus: the
    // framework stores a clone, while the typed shadow still points at the
    // original — the two diverge. The framework-side clone is observable
    // through the inherited `lock` (a clone mints its own lock).
    final second = SkinClient.fromNucleus(nucleus);
    expect(identical(second.nucleusForTest, nucleus), isTrue,
        reason: 'the typed shadow keeps the original — the divergence is the '
            'trap');
    expect(identical(second.lock, nucleus.lock), isFalse,
        reason: 'the framework stored a clone with its own lock');
    expect(identical(second.runtimeForTest, nucleus.runtime), isTrue,
        reason: 'the clone still walks the same runtime');

    // The production factory never hits this path: it always builds fresh
    // nuclei, so the shadow and the stored nucleus are the same object.
    final opened = SkinClient.open(membrane: membrane);
    expect(identical(opened.nucleusForTest, opened.nucleusForTest), isTrue);
    expect(identical(opened.lock, opened.nucleusForTest.lock), isTrue,
        reason: 'open() stored the fresh nucleus as-is — no silent swap');
  });
}
