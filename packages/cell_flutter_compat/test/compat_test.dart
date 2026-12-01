// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The compat shim restores the 1.x import shape (main barrel + DevTools
// symbols) and must not cause double-registration when imported together
// with the core barrel: it is pure re-export, so the declarations are the
// same objects.

import 'package:cell_flutter/cell_flutter.dart';
import 'package:cell_flutter/devtools.dart';
import 'package:cell_flutter_compat/cell_flutter_compat.dart'
    // The library-level deprecation is intentional; the dual import is
    // exactly what this test verifies.
    // ignore: deprecated_member_use_from_same_package
    as compat;
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    compat.CellFlutterDevTools.resetForTesting();
  });

  test('the shim restores the 1.x DevTools import shape', () {
    // Same declaration, two import routes: no ambiguity, no duplication.
    expect(compat.CellRegistry, same(CellRegistry));
    expect(compat.CellInspectorOverlay, same(CellInspectorOverlay));
    expect(compat.CellPulseRecord, same(CellPulseRecord));

    compat.CellFlutterDevTools.enable();
    final cell = Cell.state<int>(initial: 7);
    compat.CellFlutterDevTools.register('demo', cell.cell);

    final entries = CellFlutterDevTools.registry.entries;
    expect(entries, hasLength(1));
    expect(entries['demo']!.cell, same(cell.cell));
  });

  test('dual import causes no double registration', () {
    compat.CellFlutterDevTools.enable();
    final cell = Cell.state<int>(initial: 42);

    // Registering through the compat route and reading through the core
    // route hits the same registry instance — there is no second registry,
    // no duplicated cell graph entry.
    compat.CellFlutterDevTools.register('dual', cell.cell);
    expect(CellFlutterDevTools.registry.entries, hasLength(1));

    // Clearing through the core route releases the compat-route
    // registration: both names are one implementation.
    CellFlutterDevTools.clear();
    expect(CellFlutterDevTools.registry.entries, isEmpty);
  });

  test('the shim re-exports the core barrel wholesale', () {
    // The 1.x single-import convenience: CellBuilder and friends resolve
    // through the shim exactly as through the core barrel.
    expect(compat.CellBuilder, same(CellBuilder));
    expect(compat.CellListView, same(CellListView));
    expect(compat.CellAsyncBuilder, same(CellAsyncBuilder));
    expect(compat.Cell.fromStream, same(Cell.fromStream));
  });
}
