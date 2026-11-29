// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// A Cell-shaped SkinClient — the cell-framework citizen of the skin layer.
///
/// `SkinClient` drives a [SkinMembrane] through the standard cell
/// machinery: it constructs through `CellBase.fromNucleus`, keeps its
/// immutable configuration on a slots record, keeps all mutable state in one
/// runtime holder, and exposes the former [SkinClient] surface (`invoke`
/// (formerly `apply`), `manifest`, `verify`, `events`, `observe`, `ledger`)
/// plus a live runtime cache.
library;

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:meta/meta.dart' show visibleForTesting;

import '../binding/skin_binding.dart';
import '../binding/skin_whitelist.dart';
import '../wire/idempotency_store.dart';
import '../cells/router_cell.dart';
import '../cells/skin_membrane.dart';
import '../manifest/skin_manifest.dart';
import '../security/context_bridge.dart';
import '../security/skin_auth.dart';
import '../security/skin_call.dart';
import '../wire/correlation_id.dart';
import '../wire/wire_message.dart';
import 'skin_command.dart';
import 'skin_error.dart';

part 'remote_cell.dart';
part 'skin_client_cell_deputy.dart';

/// The mutable state holder of one opened [SkinClient].
///
/// Exactly one instance exists per `open`; every cell-side mutable field is a
/// forwarding getter over this holder. The turn chain is created in the
/// **constructor** — a lazy getter with `..` would build a new chain per read
/// and serialize nothing.
final class SkinClientRuntime {
  SkinClientRuntime() : turn = Future<void>.value();

  /// The live outcome of the last membrane apply, or `null`.
  ApplyOutcome<Object?>? lastOutcome;

  /// The last manifest the membrane returned, or `null`.
  SkinManifest? lastManifest;

  /// The last boundary failure, or `null`.
  SkinError? lastError;

  /// How many membrane applies this cell has performed (success or failure).
  int applyCount = 0;

  /// Latched synchronously by `close()`; idempotent.
  bool closed = false;

  /// Whether the most recent `verify()` succeeded.
  bool verifySucceeded = false;

  /// The single-slot serial chain: every command enqueues its membrane work
  /// on this future so overlapping applies complete in issue order.
  Future<void> turn;

  /// Reply completers of in-flight commands, flushed exactly once by
  /// `close()` with `SkinError('closed', ...)`.
  final List<Completer<Object?>> pendingReplies = [];
}

/// The immutable per-open configuration of a [SkinClient].
///
/// Records are immutable and `NucleusBase.record` is final, so mutable state
/// can never be a record field — the record points at the one
/// [SkinClientRuntime] instead.
typedef SkinClientSlots = ({
  SkinMembrane membrane,
  SkinClientRuntime runtime,
});

/// The blueprint of one opened [SkinClient].
///
/// Follows the same shape as the framework's own nucleus subclasses: slots in
/// the `others` overflow slot, a principal walk for `runtime` and `slots`, a
/// cached `synapses` materialization, a `clone` that allocates no runtime,
/// and a named-constructor `evolve`.
class SkinClientNucleus extends NucleusBase {
  SkinClientNucleus._(super.record) : super.fromRecord();

  /// Creates the blueprint of one opened skin client cell.
  ///
  /// The defaults mirror the constructor posture of the framework cells
  /// (`forceLock`, `context`, `testRule`, `synapses`, `ephemeralPolicy`,
  /// `bind`).
  SkinClientNucleus({
    required SkinClientSlots slots,
    Cell? bind,
    Context context = Context.system,
    Receptor receptor = Receptor.passThrough,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
    EphemeralPolicy? ephemeralPolicy,
    bool forceLock = true,
  }) : this._((
          local: NucleusBase.mask(
            bind: bind,
            context: context,
            receptor: receptor,
            testRule: testRule,
            synapses: synapses,
            ephemeralPolicy: ephemeralPolicy,
            forceLock: forceLock,
            others: (slots: slots),
          ),
        ));

  /// Default-enabled records store the [Synapses.enabled] flyweight; the real
  /// set is materialized once on first access.
  ///
  /// Repeated reads must never rebuild the registry — a fresh [Synapses] per
  /// read would silently drop every observer linked before the read.
  @override
  late final Synapses synapses = _resolveSynapses();

  Synapses _resolveSynapses() {
    final stored =
        get<Synapses>(() => record.local.synapses, orElse: Synapses.disabled);
    if (stored != Synapses.enabled) return stored;
    return Synapses();
  }

  /// The mutable holder.
  ///
  /// Walks to [principal] when the local record has no slots. A clone or an
  /// evolve therefore returns its principal's runtime; a primary nucleus
  /// returns its own — this is what makes a deputy's writes visible to the
  /// principal.
  SkinClientRuntime get runtime => get<SkinClientRuntime>(
        () => record.local.others.slots.runtime,
        fallback: () => principal!.runtime,
      );

  /// The immutable per-open configuration.
  ///
  /// Same principal walk as [runtime]: a clone or an evolve has no local
  /// slots, so the getter returns its principal's — the intended aliasing.
  SkinClientSlots get slots => get<SkinClientSlots>(
        () => record.local.others.slots,
        fallback: () => principal!.slots,
      );

  /// The membrane collaborator held in the slots — a plain collaborator, not
  /// a cell.
  SkinMembrane get membrane => slots.membrane;

  @override
  SkinClientNucleus? get principal =>
      super.principal as SkinClientNucleus?;

  /// A peer blueprint sharing this nucleus's runtime: new local record,
  /// cloned (unactivated) receptor, a real registry unless the principal is
  /// disabled, and **no** local `others` — a local `others` would allocate a
  /// second runtime.
  @override
  SkinClientNucleus get clone {
    final handle = inheritable;
    return SkinClientNucleus._((
      local: NucleusBase.mask(
        bind: handle.bind,
        context: handle.context,
        receptor: handle.receptor.clone,
        testRule: handle.testRule,
        ephemeralPolicy: handle.ephemeralPolicy,
        synapses:
            synapses != Synapses.disabled ? Synapses() : Synapses.disabled,
        forceLock: lock != null,
      ),
      principal: this,
    ));
  }

  /// A derivative blueprint sharing [principal]'s runtime and slots.
  ///
  /// A **named constructor**, never a redirecting method — Dart parses a
  /// redirecting method that returns the class type as a constructor
  /// declaration. Omits `others` and `forceLock` — deputies inherit the
  /// principal's lock. `synapses` defaults to [Synapses.enabled]: a `null`
  /// falls through the mask to [Synapses.disabled], silently orphaning
  /// observers.
  SkinClientNucleus.evolve({
    Cell? bind,
    Context? context,
    Receptor? receptor,
    TestCell? testRule,
    Synapses? synapses,
    EphemeralPolicy? ephemeralPolicy,
    required SkinClientNucleus principal,
  }) : this._((
          local: NucleusBase.mask(
            bind: bind,
            context: context,
            receptor: receptor,
            testRule: testRule,
            synapses: synapses ?? Synapses.enabled,
            ephemeralPolicy: ephemeralPolicy,
          ),
          principal: principal,
        ));
}

/// The cell-shaped successor of [SkinClient].
///
/// A live [Cell] constructed through `CellBase.fromNucleus` that preserves
/// the `SkinClient` public surface (`invoke` (formerly `apply`), `manifest`,
/// `verify`, `events`, `observe`, `ledger`) and adds the runtime cache
/// (`lastOutcome`, `lastManifest`, `lastError`, `applyCount`, `isClosed`).
class SkinClient extends CellBase {
  SkinClient._(SkinClientNucleus super.nucleus)
      : _nucleus = nucleus,
        super.fromNucleus();

  /// The typed shadow of the framework's library-private `_nucleus`:
  /// initializer list, never `late` — the framework's super body runs first
  /// and a `late` field would still be uninitialized there.
  final SkinClientNucleus _nucleus;

  /// Opens a skin client cell over [membrane].
  ///
  /// Always builds a **fresh, unactivated** nucleus — `CellBase.fromNucleus`
  /// silently clones an already-activated one, which would make the typed
  /// shadow and the framework's stored nucleus diverge.
  ///
  /// The receptor is the cell's one-stage dispatcher chain: host type `Cell`
  /// (a typed receptor or instruction would fail on an inherited framework
  /// deputy), one `Instruction.future` stage, no strategy. The chain returns
  /// `null` always — the continuation owns the single broadcast.
  static SkinClient open({
    required SkinMembrane membrane,
    Cell? bind,
    Context context = Context.system,
    TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
    EphemeralPolicy? ephemeralPolicy,
    bool forceLock = true,
  }) {
    final runtime = SkinClientRuntime();
    final SkinClientSlots slots = (membrane: membrane, runtime: runtime);
    return SkinClient._(SkinClientNucleus(
      slots: slots,
      bind: bind,
      context: context,
      testRule: testRule,
      synapses: synapses,
      ephemeralPolicy: ephemeralPolicy,
      forceLock: forceLock,
      receptor: Receptor<Cell>.instruction(
        Instruction<Cell, Pulse, Pulse>.chain([_dispatcher()]),
      ),
    ));
  }

  /// Test seam: the cell's nucleus.
  @visibleForTesting
  SkinClientNucleus get nucleusForTest => _nucleus;

  /// Test seam: the cell's mutable runtime.
  @visibleForTesting
  SkinClientRuntime get runtimeForTest => _nucleus.runtime;

  /// Test seam: whether the most recent `verify()` succeeded.
  @visibleForTesting
  bool get verifySucceededForTest => _nucleus.runtime.verifySucceeded;

  /// Test seam: constructs from an arbitrary (possibly already-activated)
  /// nucleus. Production always goes through [open], which builds fresh
  /// nuclei. Not part of the public API surface (never exported from a
  /// barrel).
  @visibleForTesting
  factory SkinClient.fromNucleus(SkinClientNucleus nucleus) =>
      SkinClient._(nucleus);

  /// The membrane collaborator (a plain slot value, not a cell).
  SkinMembrane get membrane => _nucleus.membrane;

  /// The live outcome of the last apply, or `null`.
  ApplyOutcome<Object?>? get lastOutcome => _nucleus.runtime.lastOutcome;

  /// The last manifest, or `null`.
  SkinManifest? get lastManifest => _nucleus.runtime.lastManifest;

  /// The last boundary failure, or `null`.
  SkinError? get lastError => _nucleus.runtime.lastError;

  /// How many membrane applies this cell has performed.
  int get applyCount => _nucleus.runtime.applyCount;

  /// Whether `close()` has latched ingress.
  bool get isClosed => _nucleus.runtime.closed;

  /// Closes the **cell** (not the membrane — the membrane is a shared
  /// collaborator owned by its opener).
  ///
  /// - Latches ingress synchronously: `isClosed` becomes `true` before the
  ///   call returns.
  /// - Flushes every pending reply completer exactly once with
  ///   `SkinError('closed', ...)`.
  /// - Releases nothing: the cell owns no external references.
  /// - Is idempotent: a second call is a no-op.
  /// - Never sets `isInvalidated` — invalidation is the `EphemeralPolicy`'s
  ///   flag, not the close contract.
  void close() {
    final runtime = _nucleus.runtime;
    if (runtime.closed) return;
    runtime.closed = true;
    final pending = List<Completer<Object?>>.of(runtime.pendingReplies);
    runtime.pendingReplies.clear();
    for (final reply in pending) {
      if (!reply.isCompleted) {
        reply.completeError(
          const SkinError('closed', 'the skin client cell is closed'),
        );
      }
    }
  }

  // ── capability manifest ───────────────────────────────────────────────────
  //
  // Stable tear-offs, one per action. Each tear-off only builds a command
  // pulse and returns it — no I/O. `CellBase.apply` runs the gate, invokes
  // the tear-off, and hands the returned command to the receptor, whose
  // instruction does the I/O exactly once.

  late final Pulse Function({
    required Completer<ApplyOutcome<Object?>?> reply,
    required String cellId,
    required String function,
    List<Object?>? positional,
    Map<String, Object?>? named,
    int? lastSeenSeq,
    required String type,
    PulseContext? context,
    SkinPrincipal? principal,
  }) _applyCmd = _makeApply;

  Pulse _makeApply({
    required Completer<ApplyOutcome<Object?>?> reply,
    required String cellId,
    required String function,
    List<Object?>? positional,
    Map<String, Object?>? named,
    int? lastSeenSeq,
    required String type,
    PulseContext? context,
    SkinPrincipal? principal,
  }) {
    final request = WireRequest(
      cellId: cellId,
      function: function,
      positional: positional == null
          ? null
          : {for (var i = 0; i < positional.length; i++) '$i': positional[i]},
      named: named,
      correlationId: _nextCorrelationId(),
      lastSeenSeq: lastSeenSeq,
    );
    final requestContext = context ??
        (principal == null
            ? null
            : skinPulseContext(
                principal: principal,
                baseContext: const DescribeContextBridge().resolve(principal),
                reason: 'skin apply $cellId.$function',
              ));
    return SkinApplyCommand(
      request: request,
      reply: reply,
      wireType: type,
      requestContext: requestContext,
      principal: principal,
    );
  }

  late final Pulse Function({required Completer<SkinManifest> reply})
      _manifestCmd = _makeManifest;

  Pulse _makeManifest({required Completer<SkinManifest> reply}) =>
      SkinManifestCommand(reply: reply);

  late final Pulse Function({required Completer<void> reply}) _verifyCmd =
      _makeVerify;

  Pulse _makeVerify({required Completer<void> reply}) =>
      SkinVerifyCommand(reply: reply);

  @override
  Iterable<Function> get modifiable =>
      {apply<dynamic>, _applyCmd, _manifestCmd, _verifyCmd};

  /// Maps a capability back to its action through **this instance's**
  /// tear-offs — narrowing rules never compare across instances.
  SkinAction? actionOf(Function fn) {
    if (identical(fn, _applyCmd)) return SkinAction.apply;
    if (identical(fn, _manifestCmd)) return SkinAction.manifest;
    if (identical(fn, _verifyCmd)) return SkinAction.verify;
    return null;
  }

  /// The narrowing rule factory: only the given actions (plus commands that
  /// were already vetted by the gate) pass.
  ///
  /// Host-tolerant: observer terminals inherit a source cell's rule through
  /// their bind and validate with **themselves** as host, so the rule must
  /// not cast the host to `SkinClient` unconditionally.
  static TestCell<Cell> allow(Set<SkinAction> allowed) =>
      TestCell<Cell>.chain([
        TestCell<Cell>((object, {host, arguments, user}) {
          if (object is SkinCommand) return true; // the tear-off was gated
          if (object is Pulse) return allowed.contains(SkinAction.adopt);
          if (object is Function) {
            final h = host;
            if (h is SkinClient) {
              final action = h.actionOf(object);
              if (action != null) return allowed.contains(action);
            }
            return false;
          }
          return true;
        }),
      ]);

  /// Submits [command] through `CellBase.apply` and returns the reply
  /// channel of the public method that built it.
  ///
  /// [ApplyRejected] is the integrity gate: the tear-off never entered the
  /// instruction and no I/O happened — it surfaces as a `policy_rejected`
  /// [SkinError]. The instruction's own failures (`SkinError`,
  /// `TimeoutException`, …) travel on the reply untouched.
  Future<R> _submit<R>(ApplyCommand command, Completer<R> reply, String name) {
    final outcome = apply(command);
    if (outcome is ApplyRejected) {
      return Future.error(
        SkinError('policy_rejected', '$name rejected by the integrity gate'),
      );
    }
    if (outcome is Future<ApplyOutcome>) {
      return outcome.then((next) {
        if (next is ApplyRejected) {
          throw SkinError(
            'policy_rejected',
            '$name rejected by the integrity gate',
          );
        }
        return reply.future;
      });
    }
    return reply.future;
  }

  String _nextCorrelationId() => nextCorrelationId('skin');

  /// Invokes `(cellId, function)` through the membrane and returns the
  /// target's real [ApplyOutcome].
  ///
  /// This is the former `SkinClient.apply` surface, renamed because `Cell`
  /// already owns `apply` (the framework's command gateway) and Dart has no
  /// overloading.
  ///
  /// Returns `null` when the response was `pendingReceipt` (the state
  /// change was observed but its ledger entry had not landed — the
  /// authoritative receipt arrives on the ledger stream).
  ///
  /// Throws [SkinError] for exposure-gate misses, cursor conflicts, and
  /// bad arguments; those rejections produced no receipt.
  ///
  /// A governed deputy whose `EphemeralPolicy` has already invalidated it
  /// drops the command before the dispatcher runs: the returned future
  /// **never completes**. Check `isInvalidated` before driving a governed
  /// handle.
  ///
  /// [context] stamps this request's provenance on the emitted pulse.
  /// [principal] is the in-process caller: without a [context] the
  /// request context is built through `skinPulseContext` (a
  /// `DescribeContextBridge` base plus `skin:<id>` actor and a JSON
  /// snapshot the router reads back into `SkinCall.principal`); with a
  /// [context] that context is used as-is and the snapshot inside its
  /// `others` (when present) wins.
  Future<ApplyOutcome<Object?>?> invoke(
    String cellId,
    String function, {
    List<Object?>? positional,
    Map<String, Object?>? named,
    int? lastSeenSeq,
    String type = SkinPulseTypes.restApplyRequest,
    PulseContext? context,
    SkinPrincipal? principal,
  }) {
    final reply = Completer<ApplyOutcome<Object?>?>();
    final ApplyCommand command = (
      function: _applyCmd,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{
          #reply: reply,
          #cellId: cellId,
          #function: function,
          #positional: positional,
          #named: named,
          #lastSeenSeq: lastSeenSeq,
          #type: type,
          #context: context,
          #principal: principal,
        },
      ),
      compensation: null,
    );
    return _submit(command, reply, 'invoke');
  }

  /// The live outcome a [WireResponse] carries, with honest `null` and
  /// error handling.
  ///
  /// `null` is returned only for `pendingReceipt` — the state change was
  /// observed but its ledger entry had not landed. A replay from a
  /// durable idempotency store may carry only [WireResponse.outcomeJson]
  /// (the live object cannot survive a restart); returning `null` for
  /// that would masquerade as `pendingReceipt`, so it throws instead.
  /// Fabricating a live outcome from JSON would invent a receipt, which
  /// the skin never does — use [SkinMembrane.request] to read
  /// `outcomeJson` when only the wire form exists.
  static ApplyOutcome<Object?>? outcomeOf(WireResponse response) {
    if (response.outcome != null) return response.outcome;
    if (response.pendingReceipt || response.outcomeJson == null) return null;
    throw SkinError(
      'outcome_json_only',
      'the stored outcome survived only as wire JSON (a durable '
      'idempotency store replay); use SkinMembrane.request to read '
      'outcomeJson',
    );
  }

  /// Fetches the current tool catalogue.
  Future<SkinManifest> manifest() {
    final reply = Completer<SkinManifest>();
    final ApplyCommand command = (
      function: _manifestCmd,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{#reply: reply},
      ),
      compensation: null,
    );
    return _submit(command, reply, 'manifest');
  }

  /// Verifies the membrane's ledger (requires a bound ledger).
  Future<void> verify() {
    final reply = Completer<void>();
    final ApplyCommand command = (
      function: _verifyCmd,
      arguments: (
        positionalArguments: null,
        namedArguments: <Symbol, Object?>{#reply: reply},
      ),
      compensation: null,
    );
    return _submit(command, reply, 'verify');
  }

  /// The full outbound pulse stream (responses, egress, ledger, errors).
  Stream<Pulse<WireMessage>> get events => membrane.responses;

  /// State-change pulses for one cell (`skin.egress.<cellId>` carrying
  /// [WireStateChange]).
  Stream<Pulse<WireMessage>> observe(String cellId) =>
      membrane.responses.where((pulse) =>
          pulse.type == '${SkinPulseTypes.egressPrefix}$cellId' &&
          pulse.payload is WireStateChange);

  /// Ledger entries after [since] (inclusive of nothing older).
  Stream<Pulse<WireMessage>> ledger({int since = -1}) =>
      membrane.responses.where((pulse) =>
          pulse.payload is WireLedgerEntry &&
          (pulse.payload as WireLedgerEntry).entry.seq > since);

  // ── receptor: one-stage dispatcher ────────────────────────────────────────
  //
  // One `Instruction.future` stage, no strategy (a custom strategy never
  // receives the continuation; a multi-stage chain never resumes stage 2
  // from an async stage). The dispatcher returns `null` always — a non-null
  // return would be broadcast by the framework AND by the continuation, the
  // forbidden double delivery.

  /// Builds the one-stage dispatcher chain.
  static Instruction<Cell, Pulse, Pulse> _dispatcher() {
    final catalog = _catalog();
    final dispatcher = Instruction<Cell, Pulse, Pulse>.future(
      (pulse, {cell, user, future, token}) {
        final host = cell!;
        final isCommand = pulse.type is SkinCommand;
        if (!isCommand) {
          // Echo suppression, keyed on the payload vocabulary: this cell's
          // own emitted event pulses carry `WireMessage` payloads and must
          // not re-enter. Transaction commits carry domain values
          // (`ApplyOutcome`, `SkinManifest`, `SkinError`) with `source ==
          // this` and adopt — never dropped. (Measured at cell 2.2.0:
          // `Pulse.governed(payload: v, source: this)` reports
          // `isGoverned == false` — governed-ness derives from a policy or
          // context — so the guard cannot use `isGoverned`.)
          if (identical(pulse.source, host) && pulse.payload is WireMessage) {
            return null;
          }
          final out = catalog[SkinAction.adopt]!.call(pulse, cell: host);
          if (out != null) _resume(host, out, future, token);
          return null;
        }
        final action = SkinCommand.of(pulse);
        final chosen = catalog[action]!;
        final out = chosen.call(
          pulse,
          cell: host,
          future: ({required result, required token}) {
            _resume(host, result, future, token);
          },
          token: token,
        );
        if (out != null) _resume(host, out, future, token);
        return null;
      },
    );
    return Instruction<Cell, Pulse, Pulse>.chain([dispatcher]);
  }

  /// The continuation wrapper: mirrors to the root registry once when the
  /// acting host is a deputy (so principal observers hear deputy writes),
  /// then hands the single broadcast to the framework continuation.
  static void _resume(
    Cell host,
    Pulse? result,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    if (result == null) return;
    if (host is SkinClient) {
      final root = host._rootCell();
      if (!identical(host, root)) root._nucleus.synapses.call(result);
    }
    future?.call(result: result, token: token);
  }

  /// The action catalog. Every body resolves its host through the
  /// framework's `cell` argument — nothing is captured from a specific cell
  /// instance, so the same catalog serves the principal and every deputy.
  static Map<SkinAction, Instruction<Cell, Pulse, Pulse>> _catalog() => {
        SkinAction.apply: Instruction<Cell, Pulse, Pulse>.future(
          (pulse, {cell, user, future, token}) {
            if (cell is! SkinClient) return null;
            cell._applyAction(pulse, future, token);
            return null;
          },
        ),
        SkinAction.manifest: Instruction<Cell, Pulse, Pulse>.future(
          (pulse, {cell, user, future, token}) {
            if (cell is! SkinClient) return null;
            cell._manifestAction(pulse);
            return null;
          },
        ),
        SkinAction.verify: Instruction<Cell, Pulse, Pulse>.future(
          (pulse, {cell, user, future, token}) {
            if (cell is! SkinClient) return null;
            cell._verifyAction(pulse);
            return null;
          },
        ),
        SkinAction.adopt: Instruction<Cell, Pulse, Pulse>(
          (pulse, {cell, user}) {
            if (cell is! SkinClient) return pulse;
            return cell._adoptAction(pulse);
          },
        ),
      };

  /// Enqueues [turn] on the runtime's single-slot serial chain. The chain
  /// itself never errors — the returned completer carries any failure — so a
  /// failed turn cannot poison the turns queued after it. When the nucleus
  /// carries a lock, the chain runs inside it (reentrant, so the apply path
  /// can wait on the same chain without deadlocking).
  Future<void> _enqueue(Future<void> Function() turn) {
    final completer = Completer<void>();
    final runtime = _nucleus.runtime;
    Future<void> run() async {
      try {
        await turn();
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      }
    }

    // Capture the previous chain link BEFORE reassigning `turn`: the
    // `synchronized` closure executes later, when `runtime.turn` already
    // points at the new link — reading it then would chain onto itself and
    // deadlock.
    final previous = runtime.turn;
    final lock = _nucleus.lock;
    if (lock != null) {
      runtime.turn = lock.synchronized(() => previous.then((_) => run()));
    } else {
      runtime.turn = previous.then((_) => run());
    }
    return completer.future;
  }

  /// The apply action: the former `invoke` membrane call, moved. On success
  /// the reply resolves with the mapped outcome and the continuation resumes
  /// exactly once with a `Pulse<WireMessage>` carrying the wire response. On
  /// failure the reply completes with the original error and the
  /// continuation is **not** called (drop).
  void _applyAction(
    Pulse pulse,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  ) {
    final command = pulse.type as SkinApplyCommand;
    final reply = command.reply;
    unawaited(_enqueue(() async {
      final runtime = _nucleus.runtime;
      if (runtime.closed) {
        reply.completeError(
            const SkinError('closed', 'the skin client cell is closed'));
        return;
      }
      runtime.pendingReplies.add(reply);
      final WireMessage message;
      try {
        message = await membrane.request(
          command.request,
          type: command.wireType,
          context: command.requestContext,
          principal: command.principal,
        );
      } catch (e, st) {
        runtime.applyCount++;
        runtime.lastError = e is SkinError ? e : null;
        runtime.pendingReplies.remove(reply);
        reply.completeError(e, st);
        return;
      }
      runtime.applyCount++;
      runtime.pendingReplies.remove(reply);
      if (runtime.closed) {
        reply.completeError(
            const SkinError('closed', 'the skin client cell is closed'));
        return;
      }
      switch (message) {
        case WireResponse response:
          final outcome = outcomeOf(response);
          runtime.lastOutcome = outcome;
          reply.complete(outcome);
          future?.call(
            result: Pulse<WireMessage>(response, source: this),
            token: token,
          );
        case WireError error:
          final failure = SkinError(error.code, error.message);
          runtime.lastError = failure;
          reply.completeError(failure);
        default:
          final failure = SkinError('unexpected_response', '$message');
          runtime.lastError = failure;
          reply.completeError(failure);
      }
    }));
  }

  /// The manifest action. The reply resolves with the manifest; the
  /// continuation is **dropped** (no primary resumed event) and a secondary
  /// `Pulse<WireMessage>` carrying the manifest response is emitted through
  /// [_emit] after the reply resolves.
  void _manifestAction(Pulse pulse) {
    final command = pulse.type as SkinManifestCommand;
    final reply = command.reply;
    unawaited(_enqueue(() async {
      final runtime = _nucleus.runtime;
      if (runtime.closed) {
        reply.completeError(
            const SkinError('closed', 'the skin client cell is closed'));
        return;
      }
      runtime.pendingReplies.add(reply);
      final WireMessage message;
      try {
        message = await membrane.request(
          const WireManifestRequest(),
          type: SkinPulseTypes.manifestRequest,
        );
      } catch (e, st) {
        runtime.lastError = e is SkinError ? e : null;
        runtime.pendingReplies.remove(reply);
        reply.completeError(e, st);
        return;
      }
      runtime.pendingReplies.remove(reply);
      if (runtime.closed) {
        reply.completeError(
            const SkinError('closed', 'the skin client cell is closed'));
        return;
      }
      switch (message) {
        case WireManifestResponse response:
          runtime.lastManifest = response.manifest;
          reply.complete(response.manifest);
          _emit(Pulse<WireMessage>(response, source: this));
        case WireError error:
          final failure = SkinError(error.code, error.message);
          runtime.lastError = failure;
          reply.completeError(failure);
        default:
          final failure = SkinError('unexpected_response', '$message');
          runtime.lastError = failure;
          reply.completeError(failure);
      }
    }));
  }

  /// The verify action. No wire message exists to broadcast: the reply
  /// resolves with `null` (or the original error) and the continuation is
  /// dropped; `verifySucceeded` records the verdict.
  void _verifyAction(Pulse pulse) {
    final command = pulse.type as SkinVerifyCommand;
    final reply = command.reply;
    unawaited(_enqueue(() async {
      final runtime = _nucleus.runtime;
      if (runtime.closed) {
        reply.completeError(
            const SkinError('closed', 'the skin client cell is closed'));
        return;
      }
      runtime.pendingReplies.add(reply);
      final ledger = membrane.ledger;
      if (ledger == null) {
        const failure =
            SkinError('no_ledger', 'the membrane has no bound ledger');
        runtime.lastError = failure;
        runtime.pendingReplies.remove(reply);
        reply.completeError(failure);
        return;
      }
      try {
        await ledger.verify();
        runtime.verifySucceeded = true;
        runtime.pendingReplies.remove(reply);
        reply.complete();
      } catch (e, st) {
        runtime.lastError = e is SkinError ? e : null;
        runtime.pendingReplies.remove(reply);
        reply.completeError(e, st);
      }
    }));
  }

  /// The adopt action: a governed commit (or any non-command domain pulse)
  /// writes its payload into the runtime cache by kind and resumes the
  /// payload as the event pulse. Anything else is an accepted no-op.
  Pulse? _adoptAction(Pulse pulse) {
    final payload = pulse.payload;
    final runtime = _nucleus.runtime;
    if (payload is ApplyOutcome) {
      runtime.lastOutcome = payload;
    } else if (payload is SkinManifest) {
      runtime.lastManifest = payload;
    } else if (payload is SkinError) {
      runtime.lastError = payload;
    }
    return Pulse<Object?>(payload, source: this);
  }

  /// The non-dispatcher emission path: broadcasts a secondary event to the
  /// acting host's registry, mirrored once to the root registry when the
  /// host is a deputy. Never used for a primary resumed pulse.
  void _emit(Pulse<WireMessage> pulse) {
    _nucleus.synapses.call(pulse);
    final root = _rootCell();
    if (!identical(this, root)) root._nucleus.synapses.call(pulse);
  }

  /// The root principal cell of this cell's nucleus chain.
  SkinClient _rootCell() {
    SkinClientNucleus cursor = _nucleus;
    while (cursor.principal != null) {
      cursor = cursor.principal!;
    }
    return cursor.cell as SkinClient;
  }

  // ── deputies and the read-only view ───────────────────────────────────────

  /// Returns `this` when no attenuation is requested, otherwise a typed
  /// deputy sharing the principal's runtime and membrane.
  ///
  /// 1. **Causal check** — a new [DeputyContext] must be a descendant of
  ///    the current one, otherwise the call throws a [StateError]. The
  ///    framework's own ancestry check reads a private field that
  ///    cross-package code cannot reach; the published surface exposes
  ///    ancestry only through `lineage`, so this check compares the
  ///    identity lineages and documents the approximation.
  /// 2. **Identity preservation** — all-default arguments return `this`.
  /// 3. **Narrowing construction** — the deputy evolves the nucleus with
  ///    `bind: null` (an adopt-cell deputy must not re-adopt every
  ///    principal emission), an unactivated receptor clone, and the
  ///    caller's rule chained **additively** on the principal's.
  @override
  FutureOr<SkinClient> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) {
    if (!identical(context, DeputyContext.system) &&
        !identical(this.context, DeputyContext.system) &&
        !_isDirectDescendant(context, this.context)) {
      throw StateError(
        'Causal Integrity Violation: The new DeputyContext must be a direct '
        'descendant of the current context.',
      );
    }

    final bool isAttenuationRequested = ephemeralPolicy != null ||
        !identical(context, DeputyContext.system) ||
        !identical(testRule, TestCell.allowAll) ||
        !identical(synapses, Synapses.enabled);

    if (!isAttenuationRequested) return this;

    return _SkinClientDeputy(
      this,
      context: context,
      testRule: testRule,
      ephemeralPolicy: ephemeralPolicy,
      synapses: synapses,
    );
  }

  /// The cached read-only view. Its public mutating methods are sealed
  /// before the gate, so a caller cannot write through the view even by
  /// forgetting `apply`.
  @override
  late final SkinClient unmodifiable =
      UnmodifiableSkinClient._(this);

  /// Whether [child] descends from [base], using the published lineage
  /// surface. A descendant shares the base's identity lineage exactly; an
  /// unrelated mandate built on a differently-identified base diverges.
  /// Depth is not observable from outside the framework package, so the
  /// check guards lineage membership — the escalation risk the [StateError]
  /// exists to stop — while the additive rule chain keeps permissions
  /// narrowing-only.
  bool _isDirectDescendant(DeputyContext child, Context base) {
    final childIdentity = child.lineage(Ontology.identity);
    final baseIdentity = base.lineage(Ontology.identity);
    if (baseIdentity.isEmpty) return true;
    if (childIdentity.length != baseIdentity.length) return false;
    for (var i = 0; i < baseIdentity.length; i++) {
      if (childIdentity[i] != baseIdentity[i]) return false;
    }
    return true;
  }
}
