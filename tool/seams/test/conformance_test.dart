// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.1 + 4.2:
// - `implements Cell` compiles against every public member the analyzer
//   demanded; the compile-time probe records are in the README.
// - `extends Cell` does not compile (`no_generative_constructors_in_superclass`).
// - `Cell.id` on a `Cell.state` is framework-assigned and differs per cell.

import 'package:cell/cell.dart';
import 'package:cell_memory_seams/stub_cell.dart';
import 'package:cell_memory_seams/stub_pulse.dart';
import 'package:test/test.dart';

void main() {
  group('implements / extends', () {
    test('a class built with `implements Cell` is a Cell', () {
      final stub = StubCell();
      expect(stub, isA<Cell>());
      print('SEAM|implements-Cell|pass|StubCell implements the 11 public '
          'members the analyzer demanded');
    });

    test('a class built with `implements Pulse` is a Pulse', () {
      final pulse = StubPulse<int>(1);
      expect(pulse, isA<Pulse<int>>());
      print('SEAM|implements-Pulse|pass|StubPulse implements the 50 members '
          'the analyzer demanded');
    });

    test('the framework extension seam is `extends CellBase`', () {
      final recorder = RecorderCell();
      expect(recorder, isA<Cell>());
      print('SEAM|extends-CellBase|pass|CellBase is public, has a public '
          'constructor, and is what the framework test fixtures extend');
    });
  });

  group('Cell.id', () {
    test('is framework-assigned and differs between two Cell.state cells', () {
      final a = Cell.state<int>(initial: 0);
      final b = Cell.state<int>(initial: 0);
      expect(a.cell.id, isNotEmpty);
      expect(b.cell.id, isNotEmpty);
      expect(a.cell.id, isNot(equals(b.cell.id)));
      print('SEAM|Cell.id|framework-assigned|'
          'a=${a.cell.id} b=${b.cell.id}; memory id stays an explicit '
          'open argument');
    });

    test('Cell.state has no id parameter (compile-time fact, recorded)',
        () {
      // `Cell.state<int>(id: ...)` does not compile at cell 2.2.0.
      // This runtime probe only documents the observation path.
      print('SEAM|Cell.state-id-parameter|absent|the caller cannot pass id');
    });
  });
}
