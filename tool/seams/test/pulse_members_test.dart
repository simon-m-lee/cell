// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.9 — Pulse member list and payload/source types.

import 'package:cell/cell.dart';
import 'package:cell_memory_seams/stub_cell.dart';
import 'package:cell_memory_seams/stub_pulse.dart';
import 'package:test/test.dart';

void main() {
  group('Pulse conformance', () {
    test('the 50-member stub satisfies Pulse', () {
      expect(StubPulse<String>('x'), isA<Pulse<String>>());
      print('SEAM|Pulse-members|50|Iterable (30) + Comparable (1) + '
          'Pulse own (19); full list in README');
    });

    test('payload is P? and source is Cell?', () {
      final state = Cell.state<int>(initial: 1);
      final pulse = Pulse<int>(5, source: state.cell);
      expect(pulse.payload, isA<int>());
      expect(pulse.source, same(state.cell));
      expect(pulse.source, isA<Cell>());
      final bare = Pulse<int>(null);
      expect(bare.payload, isNull);
      expect(bare.source, isNull);
      print('SEAM|Pulse-types|payload:P? source:Cell?|payload null on a '
          'null-valued pulse');
    });

    test('a narrower source override compiles and is legal', () {
      // NarrowSourceStubPulse overrides `Cell? get source` with
      // `StubCell? get source`. Compiling at all is the record; the
      // covariant getter narrowing is legal Dart.
      final narrow = NarrowSourceStubPulse<int>(1);
      expect(narrow, isA<Pulse<int>>());
      print('SEAM|Pulse-source-narrowing|legal|MemoryPulse may override '
          'source as MemoryCell<T>?');
    });

    test('a real emitted pulse payload is the retained value, not a wrapper',
        () async {
      final synapses = Synapses();
      final host = Cell(synapses: synapses);
      final recorder = RecorderCell();
      await synapses.link(host, downstreamCell: recorder);

      synapses.call(Pulse<int>(3));
      expect(recorder.receivedPayloads.single, 3);
      expect(recorder.receivedPayloads.single.runtimeType, int);
      print('SEAM|payload-shape|retained value|payload is int, not a '
          'wrapper envelope');
    });
  });
}
