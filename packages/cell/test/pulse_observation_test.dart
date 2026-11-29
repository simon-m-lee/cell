// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The sealed `PulseObservation` execution-report hierarchy and the
// canonical `onObservation` channel of `Pulse.governed` / `Pulse.batch`:
// terminal uniqueness (latch), progress semantics, zone routing for
// dropped and throwing observations, the `PulseEphemeralPolicy`
// orthogonality contract, and the legacy callback shims.

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:test/test.dart';

/// Binds [receptor] to a fresh host cell so [Receptor.call] is legal.
Receptor bindReceptor(Receptor receptor, {Cell? host}) {
  final bound = host ?? Cell();
  expect(receptor.activate(bound), isTrue);
  return receptor;
}

/// A pass-through reaction bound to a fresh host [Cell].
Cell passThroughCell() =>
    Cell(receptor: Receptor((cell, pulse, {user}) => pulse));

/// The exhaustive-switch caller: because [PulseObservation] is `sealed`,
/// this switch needs no `default` arm and the compiler rejects a switch
/// that misses a phase.
String describeObservation(PulseObservation observation) =>
    switch (observation) {
      PulseProgress(:final cell, :final message) =>
        'progress@$cell${message == null ? '' : ':$message'}',
      PulseComplete() => 'complete',
      PulseError(:final error) => 'error:$error',
    };

void main() {
  group('PulseObservation hierarchy', () {
    test('the sealed switch is exhaustive without a default arm', () {
      expect(describeObservation(const PulseComplete()), 'complete');
      expect(
        describeObservation(
          PulseProgress(Cell(), message: 'validate'),
        ),
        startsWith('progress@'),
      );
      expect(
        describeObservation(PulseError('boom', StackTrace.current)),
        startsWith('error:'),
      );
    });

    test('PulseProgress carries the reporting cell and message', () {
      final host = Cell();
      final progress = PulseProgress(host, message: 'validate');
      expect(progress.cell, same(host));
      expect(progress.message, 'validate');
      expect(progress.toString(), contains('validate'));
    });

    test('PulseError always carries a non-null stack trace', () {
      final error = PulseError(StateError('boom'), StackTrace.current);
      expect(error.error, isA<StateError>());
      expect(error.stackTrace, isA<StackTrace>());
    });

    test('subclasses use identity equality (no structural ==)', () {
      // Distinct allocations, like ApplyOutcome subclasses: compare
      // fields directly when structural equality is needed.
      expect(PulseComplete() == PulseComplete(), isFalse);
      expect(
        identical(PulseProgress(Cell()), PulseProgress(Cell())),
        isFalse,
      );
      expect(
          PulseError('x', StackTrace.current),
          isNot(
            PulseError('x', StackTrace.current),
          ));
    });
  });

  group('terminal emission through settlement', () {
    test('complete fires exactly once on the sync terminal path', () {
      final observations = <PulseObservation>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );
      Synapses().call(pulse);
      expect(
        observations.whereType<PulseComplete>(),
        hasLength(1),
      );
      expect(observations.whereType<PulseError>(), isEmpty);
      expect(observations.whereType<PulseProgress>(), isEmpty);
    });

    test('complete fires exactly once on the async terminal path', () async {
      final observations = <PulseObservation>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );
      await Synapses().async.call(pulse as PulseBase);
      expect(
        observations.whereType<PulseComplete>(),
        hasLength(1),
      );
      expect(observations.whereType<PulseError>(), isEmpty);
    });

    test('an erroring receptor fires exactly one PulseError, no complete',
        () async {
      final zoneErrors = <Object>[];
      final observations = <PulseObservation>[];
      await runZonedGuarded(() {
        final pulse = Pulse.governed(
          payload: 1,
          onObservation: (p, o) => observations.add(o),
        );
        final receptor = bindReceptor(
          Receptor((cell, pulse, {user}) => throw StateError('boom')),
        );
        receptor.call(pulse);
      }, (e, st) => zoneErrors.add(e));

      expect(observations.whereType<PulseProgress>(), hasLength(1));
      expect(observations.whereType<PulseError>(), hasLength(1));
      expect(observations.whereType<PulseComplete>(), isEmpty);
      expect(zoneErrors, hasLength(1),
          reason: 'the settlement completion racing the throw is dropped '
              'and reported to the zone');
      expect(zoneErrors.single, isA<StateError>());
    });

    test('progress precedes exactly one complete on a pass-through wave', () {
      final observations = <PulseObservation>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );
      Synapses(downstreams: [passThroughCell()]).call(pulse);

      final progresses = observations.whereType<PulseProgress>().toList();
      final completes = observations.whereType<PulseComplete>().toList();
      expect(progresses, hasLength(1),
          reason: 'the downstream receptor reports one progress milestone');
      expect(completes, hasLength(1));
      expect(
        observations.indexOf(progresses.single) <
            observations.indexOf(completes.single),
        isTrue,
        reason: 'progress must precede the terminal event',
      );
    });

    test('observations fire synchronously on the caller zone', () {
      final zone = Zone.current;
      Zone? observerZone;
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observerZone = Zone.current,
      );
      Synapses().call(pulse);
      expect(identical(observerZone, zone), isTrue,
          reason: 'the observation is delivered on the same serialized '
              'thread that produced the settlement');
    });
  });

  group('terminal latch', () {
    test('late progress after the terminal is dropped and zone-routed',
        () async {
      final observations = <PulseObservation>[];
      final zoneErrors = <Object>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );

      Synapses().call(pulse);
      expect(observations.whereType<PulseComplete>(), hasLength(1));

      // Re-driving the settled pulse through a receptor reports a late
      // progress milestone — a straggler for the pulse's single terminal
      // execution. It must be dropped, never delivered. (The dropped
      // terminal event path is covered by the erroring-receptor test,
      // where the settlement completion races the synchronous throw.)
      await runZonedGuarded(() {
        final receptor = bindReceptor(
          Receptor((cell, pulse, {user}) => pulse),
        );
        receptor.call(pulse);
      }, (e, st) => zoneErrors.add(e));

      expect(observations, hasLength(1),
          reason: 'no observation may be delivered after the terminal');
      expect(zoneErrors, hasLength(1));
      expect(zoneErrors.single, isA<StateError>());
      expect(zoneErrors.single.toString(), contains('Dropped progress'));
    });
  });

  group('observer resilience', () {
    test('a throwing observer does not tear down the wave', () async {
      final zoneErrors = <Object>[];
      final observations = <PulseObservation>[];
      await runZonedGuarded(() {
        final pulse = Pulse.governed(
          payload: 1,
          onObservation: (p, o) {
            observations.add(o);
            throw StateError('observer boom');
          },
        );
        Synapses().call(pulse);
      }, (e, st) => zoneErrors.add(e));

      expect(observations.whereType<PulseComplete>(), hasLength(1),
          reason: 'the observer still saw the terminal event before it '
              'threw');
      expect(zoneErrors, hasLength(1));
      expect(zoneErrors.single, isA<StateError>());
    });
  });

  group('PulseEphemeralPolicy orthogonality', () {
    test('a hop-limit retirement emits no terminal observation', () {
      final observations = <PulseObservation>[];
      var invalidations = 0;
      final pulse = Pulse.governed(
        payload: 1,
        policy: PulseEphemeralPolicy(
          hopLimit: 1,
          onEvent: (cell, {required policy}) => (hops: 1),
          onInvalidate: (p) {
            invalidations++;
            return true;
          },
        ),
        onObservation: (p, o) => observations.add(o),
      );
      final receptor = bindReceptor(
        Receptor((cell, pulse, {user}) => pulse),
      );
      receptor.call(pulse);

      expect(invalidations, 1);
      expect(observations, isEmpty,
          reason: 'the pulse was retired mid-flight: no PulseProgress, '
              'no PulseComplete, no PulseError');
    });

    test('a TTL retirement after completion adds no second terminal', () async {
      final observations = <PulseObservation>[];
      var invalidations = 0;
      final pulse = Pulse.governed(
        payload: 1,
        policy: PulseEphemeralPolicy(
          duration: const Duration(milliseconds: 10),
          onEvent: (cell, {required policy}) => (hops: 0),
          onInvalidate: (p) {
            invalidations++;
            return true;
          },
        ),
        onObservation: (p, o) => observations.add(o),
      );
      // The TTL inactivity timer arms on the pulse's first cell visit;
      // the pass-through host both arms it and lets the wave settle.
      Synapses(downstreams: [passThroughCell()]).call(pulse);
      expect(observations.whereType<PulseComplete>(), hasLength(1),
          reason: 'the execution settled before the TTL retired the pulse');

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(invalidations, 1);
      expect(observations.whereType<PulseComplete>(), hasLength(1));
      expect(observations.whereType<PulseError>(), isEmpty,
          reason: 'invalidation is a lifecycle event, not a second '
              'terminal observation');
    });
  });

  group('settlement regression (_acceptExecuted)', () {
    test('a sync apply settlement fires exactly one PulseComplete', () async {
      final source = passThroughCell();
      Cell.observe(source: source, effect: (_) {});
      final observations = <PulseObservation>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );
      await source.apply((
        function: (Pulse p) => p,
        arguments: (
          positionalArguments: [pulse],
          namedArguments: <Symbol, Object?>{},
        ),
        compensation: null,
      ));
      expect(observations.whereType<PulseComplete>(), hasLength(1));
      expect(observations.whereType<PulseError>(), isEmpty);
    });

    test('an async apply settlement fires exactly one PulseComplete', () async {
      final source = passThroughCell();
      Cell.observe(source: source, effect: (_) {});
      final observations = <PulseObservation>[];
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) => observations.add(o),
      );
      await source.async.apply<dynamic>((
        function: (Pulse p) => p,
        arguments: (
          positionalArguments: [pulse],
          namedArguments: <Symbol, Object?>{},
        ),
        compensation: null,
      ));
      await Future<void>.delayed(Duration.zero);
      expect(observations.whereType<PulseComplete>(), hasLength(1));
      expect(observations.whereType<PulseError>(), isEmpty);
    });

    test('a governed batch completes sub-pulses before the collective', () {
      final order = <String>[];
      final sub = Pulse.governed(
        payload: 1,
        onObservation: (p, o) {
          if (o is PulseComplete) order.add('sub');
        },
      );
      final batch = Pulse.batch<int>(
        [sub],
        onObservation: (p, o) {
          if (o is PulseComplete) order.add('batch');
        },
      );
      Synapses().call(batch);
      expect(order, ['sub', 'batch'],
          reason: 'depth-first settlement: governed sub-pulses complete '
              'before the collective observes the settled batch');
    });
  });

  group('serialisation', () {
    test('an onObservation pulse is not serialisable and names the field', () {
      final pulse = Pulse.governed(
        payload: 1,
        onObservation: (p, o) {},
      );
      expect(
        () => pulse.toJson(),
        throwsA(isA<PulseNotSerializable>()
            .having((e) => e.field, 'field', 'onObservation')),
      );
      final lenient = pulse.toJson(lenient: true);
      expect(lenient['__skipped__'], contains('onObservation'));
    });

    test('Pulse.fromJson accepts an onObservation override', () {
      final observations = <PulseObservation>[];
      final decoded = Pulse.fromJson(
        Pulse<int>(7).toJson(),
        onObservation: (p, o) => observations.add(o),
      );
      Synapses().call(decoded);
      expect(observations.whereType<PulseComplete>(), hasLength(1));
    });
  });
}
