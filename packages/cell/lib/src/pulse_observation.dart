// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../cell.dart';

/// A passive, one-way report about a governed [Pulse]'s execution.
///
/// Not to be confused with [PulseEphemeralPolicy]: the policy *governs*
/// the pulse's existence (TTL, hop limit, invalidation). A
/// [PulseObservation] merely *reports* what the pulse did — it never
/// decides, mutates, or retires anything. The policy owns the question
/// "does this pulse still exist?"; the observation owns the question
/// "how did this execution end?".
///
/// A governed pulse emits [PulseProgress] zero-or-more times, then
/// exactly one terminal event — either [PulseComplete] or [PulseError] —
/// per execution. Once the terminal event has been delivered, any later
/// event for the same pulse (a straggler progress report or a second
/// terminal) is dropped and reported to the ambient [Zone] instead.
///
/// The hierarchy is `sealed`, so a `switch` over a [PulseObservation] is
/// exhaustive by construction: every phase — including phases added in
/// future minor releases — must be handled by the compiler-checked
/// switch. Subclasses use identity equality, matching [ApplyOutcome]:
/// compare `.cell` / `.message` / `.error` directly when structural
/// equality is needed.
///
/// ### Lifecycle vs execution
///
/// [PulseEphemeralPolicy.onInvalidate] is a *lifecycle* event on a
/// different axis: a pulse retired by its policy emits no terminal
/// observation, and a pulse that completed may still be invalidated
/// later (for example when a downstream observer retains it past its
/// TTL).
///
/// See also:
/// - [PulseEphemeralPolicy] — the *active* lifecycle governance
///   (TTL, hop limit, invalidation) for a pulse.
/// - [Pulse.governed] — the factory that attaches `onObservation`.
///
/// {@category Pulse}
sealed class PulseObservation {
  const PulseObservation();
}

/// A non-terminal progress report for a governed [Pulse].
///
/// The framework emits one of these each time the pulse reports a
/// processing milestone at a [Cell] — for example when a receptor picks
/// the pulse up. Progress events always precede the terminal event of
/// the same execution; a progress report arriving after the terminal
/// event is dropped.
///
/// Use [message] (an optional status description) to distinguish
/// stages; the [cell] names *where* the milestone happened.
final class PulseProgress extends PulseObservation {
  /// The cell that reported the progress milestone.
  final Cell cell;

  /// Optional status description for the current stage, e.g.
  /// `"validate"` or `"persist"`.
  final String? message;

  const PulseProgress(this.cell, {this.message});

  @override
  String toString() =>
      'PulseProgress(${cell.id.isEmpty ? cell.runtimeType : cell.id}'
      '${message == null ? '' : ', $message'})';
}

/// The terminal event for a governed [Pulse] that finished successfully.
///
/// The pulse argument delivered to `onObservation` carries everything
/// else — payload, trace, source — so this event is deliberately empty
/// and flyweight.
final class PulseComplete extends PulseObservation {
  const PulseComplete();
}

/// The terminal event for a governed [Pulse] that failed.
///
/// A [PulseError] is emitted exactly once per failed execution: when a
/// receptor or instruction stage throws, or a governance check fails.
/// The framework catches the failure, drops the pulse (`Receptor.call`
/// returns `null`), and reports it through the observation channel —
/// the reactive wave is never torn down by the error itself.
final class PulseError extends PulseObservation {
  /// The error that terminated the execution.
  final Object error;

  /// The stack trace captured at the failure point. Never `null`,
  /// matching the shape of [Zone.handleUncaughtError]; a failure site
  /// without a trace substitutes [StackTrace.current].
  final StackTrace stackTrace;

  const PulseError(this.error, this.stackTrace);
}

/// Wraps the canonical `onObservation` observer with the terminal latch
/// and the resilience contract, or returns `null` when no observer is
/// attached at all.
///
/// A throwing observer is swallowed and reported through
/// [Zone.current.handleUncaughtError] — observer bookkeeping must never
/// tear down the reactive wave it is reporting on (same resilience
/// contract as [PulseEphemeralPolicy]).
///
/// The returned closure enforces the terminal latch: after a terminal
/// event has been delivered, late progress reports and second terminal
/// events are dropped and reported to the ambient zone. The latch is
/// captured here so it travels with the dispatcher in the pulse's root
/// record and is shared by every descendant of the lineage.
void Function(Pulse, PulseObservation)? _composeObservation(
  Function? onObservation, // void Function(Pulse, PulseObservation)?
) {
  if (onObservation == null) {
    return null;
  }

  final terminalLatch = Box<bool>();
  return (pulse, observation) {
    final isTerminal =
        observation is PulseComplete || observation is PulseError;
    if (terminalLatch.value ?? false) {
      // Defence-in-depth: the framework schedules terminal settlement
      // such that late events should not happen, but an asynchronous
      // continuation can still race a synchronous throw. Drop the
      // straggler and surface it to the zone instead of delivering a
      // second terminal event or a progress event after the terminal.
      Zone.current.handleUncaughtError(
        StateError(
          'Dropped ${isTerminal ? 'terminal' : 'progress'} observation '
          'after the terminal event: $observation',
        ),
        StackTrace.current,
      );
      return;
    }
    if (isTerminal) {
      terminalLatch.value = true;
    }

    // Invoked dynamically (through `Function.call`) so framework
    // extensions such as `cell_tissue` can keep their own observer
    // parameter types on top of the core record.
    try {
      onObservation.call(pulse, observation);
    } catch (e, st) {
      Zone.current.handleUncaughtError(e, st);
    }
  };
}
