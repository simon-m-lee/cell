// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_memory/cell_memory.dart';

/// A fixed, well-formed generation shared by the test envelopes. One life:
/// [seed] writes revisions 1..n with this same generation, never one per
/// revision.
const String testGeneration = '0123456789abcdef0123456789abcdef';

/// Delivers [value] into [cell] through the framework's receptor path — the
/// same path `Cell.transaction` commit uses for non-ValueCell participants
/// (recorded in the README "Verified against" block).
Future<void> deliverValue<T>(MemoryCell<T> cell, T? value) async {
  final tx = Cell.transaction();
  await tx.begin([cell]);
  tx.update(cell, value);
  await tx.commit();
}

/// Seeds [store] with [revision] envelopes for [id], the last one
/// carrying [payload], by writing revisions 1..revision sequentially.
/// The store's compare-and-swap only accepts the previous version.
Future<void> seed(
  MemoryStore store,
  String id, {
  required int revision,
  required Object? payload,
  String generation = testGeneration,
  String codec = 'json',
}) async {
  for (var r = 1; r <= revision; r++) {
    final previous = r == 1 ? null : (revision: r - 1, generation: generation);
    await store.write(
      MemoryDraft(
        id: id,
        generation: generation,
        codec: codec,
        codecVersion: 1,
        payload: r == revision ? payload : 0,
      ),
      expected: previous,
    );
  }
}

/// A downstream listener that records every pulse it observes.
class PulseRecorder extends CellBase {
  /// Creates a recorder.
  PulseRecorder() : super(receptor: Receptor((cell, pulse, {user}) {
    (cell as PulseRecorder).pulses.add(pulse);
    return null;
  }));

  /// Pulses observed, in order.
  final pulses = <Pulse>[];

  /// The observation handle installed by [linkRecorder]; retained so the
  /// link outlives the call.
  EgressHandle? link;

  /// Memory pulses observed, in order.
  List<MemoryPulse<T>> memory<T>() =>
      pulses.whereType<MemoryPulse<T>>().toList();
}

/// Links [recorder] downstream of [cell] through [Cell.observe], which
/// registers on the cell's egress registry.
Future<void> linkRecorder(MemoryCell<Object?> cell, PulseRecorder recorder) async {
  recorder.link = Cell.observe<Pulse<dynamic>>(
    source: cell,
    effect: (pulse) => recorder.pulses.add(pulse),
  );
}
