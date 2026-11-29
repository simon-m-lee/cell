// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Framework behavior probes.
///
/// Each probe measures one framework behavior the cell design depends on.
/// The verdict lives in the test header; none of this is production code.
/// All measurements below are against the locally resolved `cell` package
/// (2.2.0) — see the test headers for the measured values.
library;

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';
import 'package:test/test.dart';

/// Probe A — does `SkinMembrane.request` install a `SkinCall` zone?
///
/// **Verdict (measured 2026-11-27):** YES. Inside the target's
/// `TestCell.action` (the membrane's apply path) `SkinCall.current` is
/// non-null; at the caller side of `membrane.request` it is null. The
/// membrane/router owns the zone; `SkinClient` must never install its
/// own.
void main() {
  setUp(CellGraphRegistry.forceReset);

  test('the membrane installs the SkinCall zone', () async {
    final gate = ZoneProbeGate();
    final target = Cell.state<int>(initial: 0, testRule: gate);
    final graph = (CellGraph.builder(graphId: 'probe-zone')
          ..register('probe-zone.t', target.cell))
        .build();
    final bindings = SkinBindingTable()
      ..register(SkinBinding.state(
        cellId: 'probe-zone.t',
        functionName: 'set',
        target: target.cell,
        nextValue: (int v) => v,
        argumentSchema: const JsonSchema(
          type: 'object',
          properties: {'v': JsonSchema(type: 'integer')},
          required: ['v'],
        ),
        positionalNames: ['v'],
      ));
    final membrane = await SkinMembrane.open(
      graph: graph,
      bindings: bindings,
      journal: RecordingJournal(),
      send: (_) {},
    );
    addTearDown(membrane.close);

    expect(SkinCall.current, isNull,
        reason: 'no zone at the caller side before the request');
    await membrane.request(
      WireRequest(
        cellId: 'probe-zone.t',
        function: 'set',
        positional: {'0': 7},
        correlationId: 'probe-zone-1',
      ),
      type: SkinPulseTypes.restApplyRequest,
      timeout: const Duration(seconds: 5),
    );

    expect(gate.sawSkinCall, isNotEmpty);
    expect(gate.sawSkinCall.every((saw) => saw), isTrue,
        reason: 'the zone is visible inside the target TestCell.action');
    expect(SkinCall.current, isNull,
        reason: 'the zone never leaks to the caller');
  });

  test('the step wrapper hides the command runtime type; pulse.type '
      'delegates', () async {
    final log = <String>[];
    final cell = _buildProbe(testRule: TestCell.allowAll, log: log);
    final seen = <Pulse<Object?>>[];
    final observer = Cell.observe<Pulse<Object?>>(source: cell, effect: seen.add);

    await cell.tick();

    expect(
      log.any((e) => e.startsWith('wrapper:') && !e.endsWith('ProbeCommand')),
      isTrue,
      reason: 'the wrapper is not the command class',
    );
    expect(log, contains('is:false'),
        reason: '`pulse is ProbeCommand` is false inside the instruction');
    expect(log, contains('typeIs:true'),
        reason: '`pulse.type is ProbeCommand` is true — classify via type');
    expect(seen, hasLength(1), reason: 'exactly one resumed broadcast');
    expect(seen.single.payload, 'resumed');

    observer.stop();
  });

  test('a Receptor<Cell> host serves an inherited framework deputy', () async {
    final log = <String>[];
    Cell? observedHost;
    final cell = _buildProbe(
      testRule: TestCell.allowAll,
      log: log,
      onHost: (host) => observedHost = host,
    );
    final principalSeen = <Pulse<Object?>>[];
    final principalObserver =
        Cell.observe<Pulse<Object?>>(source: cell, effect: principalSeen.add);

    final deputy = await cell.deputy(
      context: DeputyContext.sandbox(baseContext: Context.system),
    );
    final deputySeen = <Pulse<Object?>>[];
    final deputyObserver =
        Cell.observe<Pulse<Object?>>(source: deputy, effect: deputySeen.add);

    // Drive a command pulse through the deputy's apply gateway.
    final reply = Completer<void>();
    final command = ProbeCommand(reply);
    final outcome = deputy.apply<Object?>((function: () => command,
        arguments: (positionalArguments: null, namedArguments: null),
        compensation: null));
    expect(outcome, isA<ApplyAccepted<Object?>>(),
        reason: 'the framework deputy ran the gate and the receptor');

    expect(observedHost, same(deputy),
        reason: 'the cloned receptor activated on the deputy, not the '
            'principal — a receptor or instruction typed to a concrete cell '
            'class would have failed here (the framework catches the '
            'TypeError and drops the pulse silently)');
    expect(reply.isCompleted, isTrue);
    expect(deputySeen, hasLength(1),
        reason: 'deputy registry sees the resumed pulse once');
    expect(principalSeen, isEmpty,
        reason: 'no root-registry mirror exists yet — principal observers are '
            'blind to deputy writes');

    principalObserver.stop();
    deputyObserver.stop();
  });

  test('the dispatcher token is null inside the one-stage chain', () async {
    final log = <String>[];
    final cell = _buildProbe(testRule: TestCell.allowAll, log: log);
    await cell.tick();
    expect(log, contains('tokenNull:true'),
        reason: 'the framework passes token: null into long instructions — '
            'the dispatcher must forward the token verbatim and never depend '
            'on it');
  });

  test('an async validate.action is awaited before Function.apply', () async {
    var allow = true;
    final gateLog = <String>[];
    final asyncGate = TestCell<Cell>.chain([
      TestCell<Cell>((object, {host, arguments, user}) async {
        if (object is! Function) return true;
        gateLog.add('gate-start');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        gateLog.add('gate-end');
        return allow;
      }),
    ]);
    final log = <String>[];
    final cell = _buildProbe(testRule: asyncGate, log: log);

    await cell.tick();
    expect(gateLog, ['gate-start', 'gate-end']);
    expect(log, contains('tearOffRan:true'));
    expect(gateLog.last, 'gate-end',
        reason: 'the gate finished before the tear-off ran');

    // Rejection short-circuits: no tear-off, ApplyRejected.
    allow = false;
    gateLog.clear();
    log.clear();
    await expectLater(cell.tick(), throwsStateError);
    expect(log, isNot(contains('tearOffRan:true')),
        reason: 'a rejected action never runs the tear-off');
  });

  test('forbidden-pattern marker: returning AND resuming delivers twice',
      () async {
    // Review marker: an instruction that both returns a pulse and resumes
    // the continuation produces two broadcasts. Production never does this
    // — its dispatcher returns null and lets the continuation own the
    // single broadcast. (Measured: re-delivering the SAME pulse instance to
    // one registry is masked by the cycle checker, so the marker uses two
    // distinct instances — the pattern is real regardless.)
    final seen = <Pulse<Object?>>[];
    final cell = _buildForbiddenCell();
    final observer =
        Cell.observe<Pulse<Object?>>(source: cell, effect: seen.add);

    final reply = Completer<void>();
    final command = ProbeCommand(reply);
    cell.apply<Object?>((function: () => command,
        arguments: (positionalArguments: null, namedArguments: null),
        compensation: null));

    expect(seen, hasLength(2),
        reason: 'one event, two broadcasts — the forbidden pattern');
    expect(seen[0].payload, 'resumed');
    expect(seen[1].payload, 'returned');

    observer.stop();
  });
}

/// Records whether `SkinCall.current` is visible inside `action`.
final class ZoneProbeGate extends TestCell<Cell> {
  ZoneProbeGate() : super((object, {host, arguments, user}) => true);

  final List<bool> sawSkinCall = [];

  @override
  FutureOr<bool> action(
    Function action, {
    required Cell host,
    Arguments? arguments,
    ApplyCommand? command,
  }) {
    sawSkinCall.add(SkinCall.current != null);
    return super
        .action(action, host: host, arguments: arguments, command: command);
  }
}

/// A minimal command pulse: payload null, reports itself as its `type`.
final class ProbeCommand extends PulseBase<Object?> {
  ProbeCommand(this.reply) : super(payload: null);

  final Completer<void> reply;

  @override
  dynamic get type => this;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;
}

/// A minimal adopt-style probe cell with one tick command.
final class _ProbeCell extends CellBase {
  _ProbeCell._(super.nucleus, this.log) : super.fromNucleus();

  final List<String> log;

  late final Pulse Function({required Completer<void> reply}) _tick =
      _tickCommand;

  Pulse _tickCommand({required Completer<void> reply}) {
    log.add('tearOffRan:true');
    return ProbeCommand(reply);
  }

  @override
  Iterable<Function> get modifiable => {apply<dynamic>, _tick};

  Future<void> tick() {
    final reply = Completer<void>();
    final ApplyCommand command = (
      function: _tick,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{#reply: reply},
      ),
      compensation: null,
    );
    final outcome = apply<Object?>(command);
    if (outcome is Future<ApplyOutcome<Object?>>) {
      return outcome.then((next) {
        if (next is ApplyRejected) {
          throw StateError('tick rejected');
        }
        return reply.future;
      });
    }
    if (outcome is ApplyRejected) {
      return Future<void>.error(StateError('tick rejected'));
    }
    return reply.future;
  }
}

_ProbeCell _buildProbe({
  required TestCell testRule,
  required List<String> log,
  void Function(Cell host)? onHost,
}) {
  // Host type Cell (NOT _ProbeCell): a typed instruction's covariant `cell`
  // parameter throws a TypeError for an inherited framework deputy, which
  // the chain rule swallows as a silent drop (measured above).
  final dispatcher = Instruction<Cell, Pulse, Pulse>.future(
    (pulse, {cell, user, future, token}) {
      final host = cell!;
      log.add('wrapper:${pulse.runtimeType}');
      log.add('is:${pulse is ProbeCommand}');
      log.add('typeIs:${pulse.type is ProbeCommand}');
      log.add('tokenNull:${token == null}');
      onHost?.call(host);
      final tag = pulse.type;
      if (tag is ProbeCommand) {
        tag.reply.complete();
        future?.call(result: Pulse<Object?>('resumed'), token: token);
      }
      return null;
    },
  );
  final receptor = Receptor<Cell>.instruction(
    Instruction<Cell, Pulse, Pulse>.chain([dispatcher]),
  );
  return _ProbeCell._(
    Nucleus(
      context: Context.system,
      receptor: receptor,
      testRule: testRule,
      synapses: Synapses.enabled,
      forceLock: true,
    ),
    log,
  );
}

/// A cell whose instruction performs the forbidden double delivery:
/// returns one pulse AND resumes the continuation with another.
_ProbeCell _buildForbiddenCell() {
  final forbidden = Instruction<Cell, Pulse, Pulse>.future(
    (pulse, {cell, user, future, token}) {
      future?.call(result: Pulse<Object?>('resumed'), token: token);
      return Pulse<Object?>('returned');
    },
  );
  final receptor = Receptor<Cell>.instruction(
    Instruction<Cell, Pulse, Pulse>.chain([forbidden]),
  );
  return _ProbeCell._(
    Nucleus(
      context: Context.system,
      receptor: receptor,
      testRule: TestCell.allowAll,
      synapses: Synapses.enabled,
      forceLock: true,
    ),
    <String>[],
  );
}
