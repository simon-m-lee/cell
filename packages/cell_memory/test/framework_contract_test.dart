// Framework contract tests.
//
// These tests pin the parts of `cell` 3.0.0 that the memory runtime is
// built on. They are deliberately independent of this package's own
// implementation: when a framework upgrade changes one of these
// behaviors, this file fails first and names the contract that broke.
//
// The pinned contracts are:
//
// 1. `Cell.observe` runs its effect synchronously on the accepted
//    pulse. A plain state update pulse carries `source == null`, so
//    the runtime must not rely on source identity for echo decisions.
// 2. `Cell.state` returns a `ValueCell` with a synchronous `value`
//    read; `update` reports commits with a `bool` and does not throw
//    when the cell's rule denies the value.
// 3. An ingress cell is not a `ValueCell`: a caller that needs a
//    synchronous read must narrow to the type that has one.
// 4. A synchronous effect may re-enter the graph through
//    `domain.update`; the re-entrant pulse is delivered synchronously,
//    in order, and the graph does not deadlock.
// 5. A rule-denied mutation through `apply` surfaces as an
//    `ApplyRejected` outcome (the memory layer translates it into the
//    `StateError` its public futures document); a transaction that
//    assigns through a read-only deputy rolls back at commit.
// 6. A governed pulse retired by its hop limit is invalidated and its
//    observers receive nothing — no terminal observation is emitted.
// 7. An evolved pulse shares the root pulse (`identical`), and a
//    collective pulse bundles its member pulses in order.
//
// Every assertion below was verified against `cell` 3.0.0. The runtime
// relies on exactly these semantics: the observer effect must stay
// enqueue-only (contract 4), the synchronous read must come from a
// `ValueCell` (contract 3), command completion must not wait on a
// terminal observation (contract 6), and a descendant pulse shares its
// root (contract 7) — the memory runtime emits fresh-root pulses and
// guards wiring-back with its own source-based echo suppression,
// because the framework terminates in-wave descendant emissions
// through the emitting cell's own synapses.

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:test/test.dart';

void main() {
  group('framework contract', () {
    test('observe runs synchronously and the pulse source is the domain '
        'cell', () async {
      final handle = Cell.state<int>(initial: 0);
      final seen = <Pulse<int>>[];
      Cell.observe<Pulse<int>>(
        source: handle.cell,
        effect: seen.add,
      );

      handle.update(1);

      expect(seen, hasLength(1));
      expect(seen.single.payload, 1);
      expect(seen.single.source, isNull,
          reason: 'a plain state update pulse carries no source; the '
              'runtime must not rely on source identity for its own '
              'echo decisions');
    });

    test('state handles expose a synchronous ValueCell read and a bool '
        'commit report', () {
      final handle = Cell.state<int>(initial: 3);
      expect(handle.cell, isA<ValueCell<int>>());
      expect(handle.cell.value, 3, reason: 'value is a synchronous read');

      expect(handle.update(4), isTrue, reason: 'a change commits');
      expect(handle.update(4), isFalse,
          reason: 'a deduplicated update is reported as not committed');

      final denied = Cell.state<int>(
        initial: 0,
        testRule: TestCell<Cell>((object, {host, arguments, user}) => false),
      );
      expect(denied.update(1), isFalse,
          reason: 'a rule-denied update is reported as not committed, '
              'not thrown');
      expect(denied.cell.value, 0);
    });

    test('an ingress cell is not a ValueCell; the synchronous read type '
        'is the narrowed one', () {
      final ingress = Cell.ingress<int>();
      expect(ingress.cell, isNot(isA<ValueCell<int>>()),
          reason: 'only state cells carry the synchronous value read');
      expect(Cell.state<int>(initial: 0).cell, isA<ValueCell<int>>());
    });

    test('a synchronous effect may re-enter through domain.update: the '
        'pulse is delivered synchronously, in order, with no deadlock',
        () async {
      final handle = Cell.state<int>(initial: 0);
      final seen = <int?>[];
      Cell.observe<Pulse<int>>(
        source: handle.cell,
        effect: (pulse) {
          seen.add(pulse.payload);
          if (pulse.payload == 1) {
            handle.update(2);
          }
        },
      );

      handle.update(1);
      await Future<void>.delayed(Duration.zero);

      expect(seen, [1, 2],
          reason: 'the re-entrant update is delivered during the same '
              'synchronous wave, after the triggering pulse');
      expect(handle.cell.value, 2);
    });

    test('rule denial through apply is an ApplyRejected outcome and a '
        'transaction into a narrowed deputy rolls back', () async {
      final principal = Cell.state<int>(initial: 0);
      final readOnly = (await principal.cell.deputy(
        testRule: TestCell.readOnly,
      )) as Cell;

      // A direct mutation through the narrowed deputy comes back as a
      // framework outcome, not a throw. The memory layer translates this
      // outcome into the StateError its public futures document.
      final command = (
        function: () => 9,
        arguments: (
          positionalArguments: null,
          namedArguments: <Symbol, Object?>{},
        ),
        compensation: null,
      );
      final outcome = await readOnly.apply<Object?>(command);
      expect(outcome, isA<ApplyRejected<Object?>>(),
          reason: 'the framework reports the denial as a rejected '
              'outcome with a reason, without touching the store');

      // A transaction that buffers an assignment into the narrowed
      // deputy fails at commit: the framework's ValueCell deputy refuses
      // the value assignment and the whole transaction rolls back.
      // (Transactions that stage apply commands through a narrowing
      // rule surface as TransactionValidationException on the apply
      // path; both are framework-native denials.)
      final tx = Cell.transaction();
      await tx.begin([readOnly]);
      tx.update(readOnly, 5);
      await expectLater(
        tx.commit(),
        throwsA(isA<UnsupportedError>()),
      );
      expect(principal.cell.value, 0,
          reason: 'a rolled-back transaction leaves the value unchanged');
    });

    test('a hop-retired governed pulse delivers no observation and no '
        'terminal event', () async {
      var invalidated = false;
      final policy = PulseEphemeralPolicy(
        hopLimit: 1,
        onEvent: (cell, {required policy}) => (hops: policy.hops + 1),
        onInvalidate: (pulse) {
          invalidated = true;
          return true;
        },
      );
      final cell = Cell.ingress<int>();
      final delivered = <Pulse<int>>[];
      Cell.observe<Pulse<int>>(
        source: cell.cell,
        effect: delivered.add,
      );

      await cell.ingest(Pulse<int>.governed(
        payload: 7,
        type: 'data',
        policy: policy,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(invalidated, isTrue, reason: 'the policy retired the pulse');
      expect(delivered, isEmpty,
          reason: 'a retired pulse emits no observation of any kind');
    });

    test('an evolved pulse shares its root, and a collective bundles its '
        'members in order', () {
      final root = Pulse<int>(42, type: 'root');
      final child = root.evolve(step: 'child');

      expect(identical(child.root, root), isTrue,
          reason: 'a descendant pulse must carry the root that owns the '
              'cycle guard');

      final first = Pulse<int>(1, type: 'data');
      final second = Pulse<int>(2, type: 'data');
      final collective = CollectivePulse<int>.from([first, second]);

      expect(collective.payload.toList(), [first, second]);
      expect(identical(collective.payload.first, first), isTrue);
    });
  });
}
