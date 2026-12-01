// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../../cell.dart';

// ─────────────────────────────────────────────────────────────
// factory - asyncMap
// ─────────────────────────────────────────────────────────────

/// Maps each upstream payload through an async function and emits results.
///
/// ### Journal requirement
/// asyncMap is effectful, so the mapper takes a **required named
/// `journal` parameter** and the factory takes a `journal:` argument —
/// its I/O must go through the journal. The
/// mapper runs inside `JournalScope.run(journal, …)`, so both the
/// parameter and `EffectJournal.current` are the same journal.
///
/// ### Mapper contract
///
/// The mapper must **await** every `journal.io(...)`/`journal.clock(...)`
/// call before returning. A mapper that spawns a detached task must pass
/// its `journal` parameter into that task explicitly — `JournalScope.run`
/// covers the mapper call itself, not work spawned from it.
///
/// ### Error contract (unified)
///
/// A mapper failure emits `Pulse<Object>(type: 'error')` on the output
/// cell, in **completion order** — the same emission and supersession
/// rules as value pulses. In `latestOnly` mode a superseded generation's
/// failure never emits (the future still runs to the end; only its result
/// is dropped). The failure is retained for late subscribers until a later
/// pulse replaces it. The source pulse still fails (`_fail`), so the causal
/// chain records the failure and later values still map. Error pulses are
/// **not** journalled as effect records — journaling mapper errors for
/// replay is deferred to a later revision (error-pulse reconstruction),
/// the same limitation as `fromFuture` / `fromStream`.
///
/// ### Concurrency modes
/// * [concurrency] `0` (default) – unlimited in-flight (mergeMap-style)
/// * [concurrency] `1` – sequential (concatMap-style)
/// * [concurrency] `n` – at most *n* concurrent futures
/// * [latestOnly] `true` – drop results from older generations (switchMap-style)
/// * [exhaust] `true` – **ignore new upstream values while any work is in flight**
///   (exhaustMap-style). Takes precedence over queueing when busy.
///
/// [latestOnly] and [exhaust] are mutually exclusive in intent:
/// * switch → cancel interest in in-flight when a newer value arrives
/// * exhaust → refuse new values until the current in-flight work finishes
///
/// ### Ledger attribution (hardening)
///
/// Concurrent mapper invocations share one [EffectJournal]; a positional
/// `recordsSince(before)` window over that shared sequence cannot tell
/// which invocation wrote which record. Under an active `LedgerScope`,
/// `concurrency > 1` and `latestOnly` therefore throw a loud
/// [StateError] instead of silently cross-contaminating ledger entries.
/// Pulse-tagged effect windows (the correct attribution) are the
/// deferred a later revision item; the default `concurrency: 0` remains
/// available, and attributes correctly when emissions wait for their
/// async work to settle.
Cell _asyncMap<S, T>(
  Cell source,
  Future<T> Function(S value, {required EffectJournal journal}) mapper, {
  required EffectJournal journal,
  int concurrency = 0,
  bool latestOnly = false,
  bool exhaust = false,
  EphemeralPolicy? ephemeralPolicy,
  Context context = Context.system,
  TestCell testRule = TestCell.allowAll,
  Synapses synapses = Synapses.enabled,
  bool forceLock = false,
}) {
  if (latestOnly && exhaust) {
    throw ArgumentError(
      'asyncMap: use either latestOnly or exhaust, not both',
    );
  }

  // Hardening (review): the ONLY ledger-attributable mode is
  // serial execution. The default `concurrency: 0` means unlimited
  // in-flight — exactly the overlapping case the positional
  // recordsSince window cannot attribute. Refuse loudly wherever the
  // ledger path is visible: here (construction already inside a
  // ledgered run) and in `enqueue` (construction predates the ledger;
  // the scope is poisoned and `LedgerScope.run` rethrows at the
  // `graph.run` boundary, since errors inside the receptor pipeline are
  // swallowed by the framework's error contract).
  if ((concurrency != 1 || latestOnly) && LedgerScope.current != null) {
    throw StateError(
      'asyncMap: under a ledgered graph, only serial execution is '
      'attributable (concurrency: 1, latestOnly: false). Got '
      'concurrency: $concurrency (0 = unlimited), latestOnly: '
      '$latestOnly. Concurrent mapper invocations share one journal '
      'and their effects would cross-contaminate ledger entries; '
      'pulse-tagged effect windows are the deferred a later revision fix. '
      'Use concurrency: 1, or record without a ledger.',
    );
  }

  final state = _AsyncMapState<S, T>(
    mapper: mapper,
    journal: journal,
    concurrency: concurrency <= 0 ? 0 : concurrency,
    latestOnly: latestOnly,
    exhaust: exhaust,
  );

  final outputCell = Cell.governed(
    ephemeralPolicy: ephemeralPolicy,
    context: context,
    receptor: _EffectfulPassThroughReceptor(),
    testRule: testRule,
    synapses: synapses,
    forceLock: forceLock,
  );

  final outputRef = WeakReference<Cell>(outputCell);

  void emitResult(T value) {
    final host = outputRef.target;
    if (host == null || host.isInvalidated) return;
    final pulse = Pulse<T>.governed(payload: value, source: host);
    _retainLatest(host, pulse);
    host._nucleus.receptor.call(pulse);
  }

  final bridge = Cell.governed(
    bind: source,
    context: context,
    testRule: TestCell.allowAll,
    synapses: Synapses.disabled,
    receptor: Receptor(
      (cell, pulse, {user}) {
        final host = outputRef.target;
        if (host == null || host.isInvalidated) return null;
        final payload = pulse.payload;
        if (payload is! S) return null;

        state.enqueue(
          payload,
          pulse: pulse as PulseBase,
          onResult: emitResult,
          // Mapper failures emit an error pulse on the output cell (the
          // unified error-pulse contract), in completion order. The source
          // pulse also fails so the causal chain records the failure.
          onError: (error, stackTrace) {
            final host = outputRef.target;
            if (host == null || host.isInvalidated) return;
            final failure = Pulse<Object>.governed(
              payload: error,
              type: 'error',
              source: host,
            );
            _retainLatest(host, failure);
            host._nucleus.receptor.call(failure);
          },
        );
        return null; // do not forward source pulse
      },
    ),
  );

  state.retain(bridge);
  // The bridge closes over [outputRef], not [outputCell]. When the caller
  // drops the output, this finalizer unlinks the bridge so the source
  // does not retain it for the rest of the source's life.
  void unlinkBridge() {
    source._nucleus.synapses.unlink(source, downstreamCell: bridge);
  }

  _cellDetach.attach(outputCell, unlinkBridge, detach: outputCell);
  return outputCell;
}

class _AsyncMapState<S, T> {
  _AsyncMapState({
    required this.mapper,
    required this.journal,
    required this.concurrency,
    required this.latestOnly,
    required this.exhaust,
  });

  final Future<T> Function(S value, {required EffectJournal journal}) mapper;
  final EffectJournal journal;
  final int concurrency; // 0 = unlimited
  final bool latestOnly;
  final bool exhaust;

  final List<({S snapshot, PulseBase pulse})> _queue = [];
  int _inFlight = 0;
  int _generation = 0;
  // ignore: unused_field
  Object? _pin;

  void retain(Object pin) => _pin = pin;

  bool get _busy => _inFlight > 0;

  void enqueue(
    S value, {
    required PulseBase pulse,
    required void Function(T value) onResult,
    required void Function(Object error, StackTrace stackTrace) onError,
  }) {
    // ── exhaustMap: drop upstream while busy ─────────────────
    if (exhaust && _busy) {
      return; // ignore new values until idle
    }

    // Hardening (review): same refusal as the factory, for
    // operators constructed before the ledger was bound. Throwing here
    // would be swallowed by the receptor pipeline (`pulse._fail`); the
    // scope is poisoned instead and `LedgerScope.run` rethrows at the
    // `graph.run` boundary. The mapper is not started.
    if ((concurrency != 1 || latestOnly) && LedgerScope.current != null) {
      LedgerScope.current!.poison(StateError(
        'asyncMap: under a ledgered graph, only serial execution is '
        'attributable (concurrency: 1, latestOnly: false). Got '
        'concurrency: $concurrency (0 = unlimited), latestOnly: '
        '$latestOnly. Concurrent mapper invocations share one journal '
        'and their effects would cross-contaminate ledger entries; '
        'pulse-tagged effect windows are the deferred a later revision fix. '
        'Use concurrency: 1, or record without a ledger.',
      ));
      return; // refuse: do not start the mapper under this ledger
    }

    if (latestOnly) {
      // Dart futures cannot be cancelled. A newer generation drops the
      // queued value and ignores the in-flight result (and its error)
      // when it completes; the future itself runs to the end.
      _generation++;
      _queue
        ..clear()
        ..add((snapshot: value, pulse: pulse));
      _pump(onResult, onError, generation: _generation);
      return;
    }

    _queue.add((snapshot: value, pulse: pulse));
    _pump(onResult, onError, generation: _generation);
  }

  void _pump(
    void Function(T value) onResult,
    void Function(Object error, StackTrace stackTrace) onError, {
    required int generation,
  }) {
    while (_queue.isNotEmpty) {
      if (concurrency > 0 && _inFlight >= concurrency) break;
      // exhaust uses concurrency effectively as 1 when in flight via enqueue gate;
      // still respect explicit concurrency for non-exhaust modes.

      final next = _queue.removeAt(0);
      _inFlight++;
      final gen = generation;

      Future<void>(() async {
        try {
          // The mapper runs inside JournalScope.run so that its I/O is
          // journalled — and so `EffectJournal.current` inside the mapper
          // resolves to the same journal as its `journal:` parameter.
          // the replay engine: the ambient journal wins when an outer scope has
          // pushed one (ReplayEngine's per-entry ReplayJournal); the
          // construction-time journal is the fallback for recording.
          final effective = JournalScope.effectiveJournal(journal);
          final before =
              effective is RecordingJournal ? effective.consumed : 0;
          final result = await JournalScope.run(
            effective,
            () => mapper(next.snapshot, journal: effective),
          );
          // the replay engine cooperative ledger capture: hand the just-recorded
          // effects to the active LedgerScope so the entry for the pulse
          // that caused this mapping carries them — every effect the
          // mapper invocation produced, not only the last one. Only for
          // RecordingJournal-backed runs (replays have no ledger scope).
          //
          // a later revision caveat: this positional window is only sound while
          // invocations do not overlap; overlapping configurations are
          // refused loudly at enqueue time (see above).
          final ledgerScope = LedgerScope.current;
          if (ledgerScope != null && effective is RecordingJournal) {
            for (final record in effective.recordsSince(before)) {
              LedgerScope.captureEffect(record);
            }
          }
          if (latestOnly && gen != _generation) return; // superseded
          onResult(result);
        } catch (e, st) {
          // Superseded work must not emit. A newer latestOnly generation
          // already owns the output; surfacing this failure would clobber it.
          // The future itself cannot be cancelled.
          if (latestOnly && gen != _generation) return;
          // Source-pulse onError keeps the failure on the causal chain;
          // the output cell must not emit (the "no emission" contract).
          next.pulse._fail(e, stackTrace: st);
          onError(e, st);
        } finally {
          _inFlight--;
          // Always drain. In `latestOnly` mode `enqueue` has already cleared
          // stale entries, so the remaining head is the latest generation.
          // Without this unconditional pump, a `latestOnly + concurrency > 0`
          // configuration leaves the queued latest value stranded when the
          // superseded future finishes (its `gen` no longer matches
          // `_generation`).
          _pump(onResult, onError, generation: _generation);
        }
      });
    }
  }
}
