// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../cell.dart';

/// A passive, read-only report describing the execution status of a governed [Pulse].
///
/// Unlike [PulseEphemeralPolicy], which actively controls a signal's lifecycle (TTL,
/// hop limits, and invalidation), [PulseObservation] is purely informational. It
/// provides a record of what happened during processing without influencing or
/// mutating the signal's path.
///
/// ### Execution Lifecycle
/// A signal in the framework follows a strict observation sequence:
/// 1. **Progress**: Zero or more [PulseProgress] reports emitted during processing.
/// 2. **Termination**: Exactly one terminal event—either [PulseComplete]
///    or [PulseError].
///
/// Once a terminal event is delivered, the observation channel is closed. Any
/// subsequent events for that specific execution are considered "stragglers" and
/// are redirected to the ambient [Zone] error handler to prevent duplicate
/// terminal processing.
///
/// ### When to use
/// - **Telemetry**: Use this to monitor the health and throughput of signals
///   moving through the graph.
/// - **Audit Trails**: Capture observations to build a forensic history of how
///   specific requests were handled.
/// - **User Feedback**: Map terminal observations back to UI states to notify
///   users of success or failure.
///
/// ### How it works
/// The framework uses a "Terminal Latch" mechanism. When a pulse is initiated
/// with an `onObservation` callback, a internal coordinator tracks the status.
/// When a [PulseComplete] or [PulseError] is received, the latch is set to
/// prevented further updates from that specific causal lineage.
///
/// ### See also
/// - [PulseEphemeralPolicy]: The active governance layer for signals.
/// - [Pulse.governed]: The factory method used to attach observers.
///
/// {@category Pulse}
sealed class PulseObservation {
  const PulseObservation();
}


/// A non-terminal report indicating a milestone in a signal's processing journey.
///
/// ### When to use
/// - **Tracing**: Use this to identify which specific [Cell] is currently
///   processing a signal.
/// - **Status Updates**: Provide granular feedback for long-running operations
///   (e.g., "validating", "persisting").
///
/// ### How it works
/// A [PulseProgress] is emitted by the framework whenever a signal reaches a
/// significant architectural point, such as entering a receptor. These events
/// are only valid before a terminal event has been reached.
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

/// The terminal observation indicating that a signal finished successfully.
///
/// ### How it works
/// This is a flyweight event emitted when a signal's execution path completes
/// without throwing an exception or violating governance policies. Because
/// the associated [Pulse] carries the full trace and payload, this class
/// contains no additional data.
final class PulseComplete extends PulseObservation {
  const PulseComplete();
}


/// The terminal observation indicating that a signal failed during processing.
///
/// ### When to use
/// - **Error Recovery**: Use the [error] and [stackTrace] to trigger retry
///   logic or log system failures.
/// - **Debugging**: Inspect the failure point within the reactive graph.
///
/// ### How it works
/// A [PulseError] is emitted if a receptor throws an exception or if a
/// governance check (like a TTL expiration) fails during an active execution
/// step. The framework catches the error, prevents it from crashing the
/// reactive wave, and delivers it through this event.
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
