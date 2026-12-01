// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// RFC-001 ordering-contract enforcement: when concurrent `asyncMap`
// operations are in flight, error pulses follow the same emission and
// supersession rules as value pulses — completion order, with
// `latestOnly`-superseded generations' failures suppressed.

import 'package:cell_flutter/testing.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> _after(int ms, int value) =>
    Future<void>.delayed(Duration(milliseconds: ms)).then((_) => value);

Future<int> _failAfter(int ms, Object error) =>
    Future<void>.delayed(Duration(milliseconds: ms)).then((_) => throw error);

void main() {
  group('concurrent asyncMap error ordering (RFC-001 contract)', () {
    test('early failure beats late success: error pulse first', () async {
      final src = Cell.ingress<int>();
      final mapped = Cell.asyncMap<int, int>(src.cell, (
        value, {
        required journal,
      }) {
        if (value == 1) return _failAfter(10, StateError('fast fail'));
        return _after(50, value * 2);
      }, journal: RecordingJournal());
      final recorder = mapped.recordPulses();
      addTearDown(recorder.stop);

      src.emit(1);
      src.emit(2);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final pulses = recorder.pulses;
      expect(pulses, hasLength(2));
      expect(pulses[0].type, 'error');
      expect(pulses[0].payload, isA<StateError>());
      expect(pulses[1].type, isNot('error'));
      expect(pulses[1].payload, 4);
    });

    test('late failure after early success: data pulse first', () async {
      final src = Cell.ingress<int>();
      final mapped = Cell.asyncMap<int, int>(src.cell, (
        value, {
        required journal,
      }) {
        if (value == 1) return _after(10, value * 2); // early success
        return _failAfter(50, StateError('late fail')); // late failure
      }, journal: RecordingJournal());
      final recorder = mapped.recordPulses();
      addTearDown(recorder.stop);

      src.emit(1);
      src.emit(2);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final pulses = recorder.pulses;
      expect(pulses, hasLength(2));
      expect(pulses[0].type, isNot('error'));
      expect(pulses[0].payload, 2);
      expect(pulses[1].type, 'error');
      expect(pulses[1].payload, isA<StateError>());
    });

    test('dual failure emits two error pulses in completion order', () async {
      final src = Cell.ingress<int>();
      final mapped = Cell.asyncMap<int, int>(src.cell, (
        value, {
        required journal,
      }) {
        if (value == 1) return _failAfter(10, StateError('first fail'));
        return _failAfter(50, StateError('second fail'));
      }, journal: RecordingJournal());
      final recorder = mapped.recordPulses();
      addTearDown(recorder.stop);

      src.emit(1);
      src.emit(2);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final pulses = recorder.pulses;
      expect(pulses, hasLength(2));
      expect(pulses.every((p) => p.type == 'error'), isTrue);
      expect(
        pulses.map((p) => (p.payload as StateError).message),
        ['first fail', 'second fail'],
      );
    });

    test(
      'latestOnly suppresses a superseded generation failure',
      () async {
        final src = Cell.ingress<int>();
        final mapped = Cell.asyncMap<int, int>(
          src.cell,
          (value, {required journal}) {
            if (value == 1) return _failAfter(30, StateError('superseded'));
            return _after(10, value * 2);
          },
          journal: RecordingJournal(),
          latestOnly: true,
        );
        final recorder = mapped.recordPulses();
        addTearDown(recorder.stop);

        src.emit(1);
        src.emit(2);
        await Future<void>.delayed(const Duration(milliseconds: 60));

        // The newer generation owns the output; the older failure never
        // emits (the future still runs to the end — only its result is
        // dropped).
        final pulses = recorder.pulses;
        expect(pulses, hasLength(1));
        expect(pulses.single.type, isNot('error'));
        expect(pulses.single.payload, 4);
      },
    );

    test('the latest error is retained for late subscribers', () async {
      final src = Cell.ingress<int>();
      final mapped = Cell.asyncMap<int, int>(src.cell, (
        value, {
        required journal,
      }) => _failAfter(10, StateError('boom $value')), journal: RecordingJournal());
      src.emit(7);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final latest = Cell.latestPulse(mapped);
      expect(latest, isNotNull);
      expect(latest!.type, 'error');
      expect((latest.payload as StateError).message, 'boom 7');
    });
  });
}
