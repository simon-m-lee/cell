// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../cell.dart';

// ─────────────────────────────────────────────────────────────────────
// Receptor
// ─────────────────────────────────────────────────────────────────────

/// The transformation pipeline that decides how a [Cell] responds to an
/// incoming [Pulse].
///
/// [Receptor] is a functional wrapper around one or more instructions that
/// defines the behavior of a cell when it receives a signal. When a pulse
/// arrives, the receptor executes its pipeline and returns the resulting
/// pulse or `null`.
///
/// ### When to use
/// Use a custom receptor when you need to transform, filter, or react to
/// pulses arriving at a cell. While most cells use the default pass-through
/// behavior, you define a receptor for any custom logic such as validation,
/// mapping, or state updates.
///
/// - **Identity Relay**: Use [Receptor.passThrough] (the default) to forward
///   pulses unchanged.
/// - **Single Transformation**: Use the primary constructor for simple
///   logic steps.
/// - **Multi-Stage Pipelines**: Use [Receptor.pipeline] to separate
///   pre-processing (sanitization), core logic, and post-processing
///   (validation).
/// - **Reusable Logic**: Use [Receptor.instruction] to apply pre-defined
///   [Instruction] objects.
///
/// ### How it works
/// 1. **Pipeline Order**: Sanitization → Core Logic → Commitment/Validation.
/// 2. **Filtering**: If any stage returns `null`, the pipeline stops
///    immediately.
/// 3. **Synchronous Pipeline**: Instructions execute synchronously. For
///    asynchronous processing, use [Receptor.async].
/// 4. **Resilience**: Exceptions are caught and reported via the pulse's
///    forensic metadata.
/// 5. **Activation**: A receptor is a stateless template until bound to a
///    specific cell via [activate].
///
/// ### Type Parameters:
/// * [C]: The type of the host [Cell] that this receptor serves.
///
/// ### Example: Validated Pipeline
/// ```dart
/// final doubleAndCap = Receptor.pipeline(
///   preProcess: Instruction((pulse, {cell, user}) => Pulse(pulse.payload.trim())),
///   instruction: Instruction((pulse, {cell, user}) => Pulse(pulse.payload * 2)),
///   postProcess: Instruction((pulse, {cell, user}) => pulse.payload < 100 ? pulse : null),
/// );
/// ```
///
/// See also:
/// * [Instruction] – The individual logic units.
/// * [InstructionChain] – For composing multiple instructions.
/// * [ReceptorAsync] – For asynchronous pulse injection.
/// - **HowTo**: See `guide/HowTo-Receptor.md` for a guide on designing
///   and implementing custom receptors.
///
/// {@category Pipelines & Internal}
abstract interface class Receptor<C extends Cell> {
  /// A canonical, stateless [Receptor] that performs an **Identity
  /// Transformation** on all incoming signals.
  ///
  /// This is the framework's default "Open Gate." It implements the simplest
  /// reactive behavior: every pulse received is immediately and
  /// transparently broadcast downstream.
  ///
  /// ### When to use
  /// You typically don't need to specify this – it's the default if no
  /// custom receptor is provided. Use it explicitly for relay nodes that
  /// just forward signals without modification.
  ///
  /// ### How it works
  /// The receptor returns the input pulse unchanged. It performs no
  /// validation or transformation.
  ///
  static const passThrough = _PassThroughReceptor._singleton;

  /// The primary factory for creating a functional pulse processor for a [Cell].
  ///
  /// ### When to use
  /// This is the most common way to define custom cell behavior. Use it when
  /// you need a single, concise logic step to transform or filter incoming
  /// signals.
  ///
  /// - **One-off Logic**: Best for anonymous functions that don't need
  ///   to be reused elsewhere.
  /// - **Simple Mapping**: Ideal for basic data transformations (e.g.,
  ///   scaling a number or formatting a string).
  /// - **Basic Filtering**: Perfect for dropping invalid inputs by
  ///   returning `null`.
  ///
  /// ### How it works
  /// 1. You provide an [instruction] function that receives the host [cell],
  ///    the incoming [pulse], and optional `user` metadata.
  /// 2. The function is automatically wrapped into an internal logic unit.
  /// 3. If the function returns a [Pulse], the signal continues downstream.
  /// 4. If the function returns `null`, the signal is dropped.
  /// 5. The function executes synchronously.
  ///
  /// ### Parameters:
  /// - [instruction]: The transformation or filtering function. Returning
  ///   `null` stops the pulse from propagating further.
  ///
  /// ### Example: Input Doubler
  /// ```dart
  /// final doubleReceptor = Receptor((cell, pulse, {user}) {
  ///   final value = pulse.payload as int;
  ///   return Pulse(value * 2);
  /// });
  /// ```
  factory Receptor(Pulse? Function(C cell, Pulse pulse, {dynamic user}) instruction) {
    return _Receptor<C>(instruction: Instruction<C, Pulse, Pulse>((pulse, {C? cell, future, token, dynamic user}) {
      return instruction.call(cell!, pulse, user: user);
    }));
  }

  /// Creates a [Receptor] from a pre-defined [Instruction].
  ///
  /// ### When to use
  /// Use this factory when you have reusable logic already encapsulated in
  /// an [Instruction] object. It is the best choice for:
  /// - **Shared Logic**: Applying the same transformation (e.g., sanitization)
  ///   across multiple cells.
  /// - **Rule Composition**: Using complex pipelines built with the `+`
  ///   operator.
  /// - **Modular Design**: Separating the definition of business rules from
  ///   the cell architecture.
  ///
  /// ### How it works
  /// 1. It wraps the provided [instruction] into the receptor's execution
  ///    path.
  /// 2. If [user] metadata is provided, it is stored at the receptor level
  ///    and passed to the instruction during every invocation.
  /// 3. The receptor inherits the transformation, filtering, and error
  ///    handling behavior defined in the instruction.
  ///
  /// ### Parameters:
  /// - [instruction]: The logic unit to use for pulse processing.
  /// - [user]: Optional metadata to be passed to the instruction during
  ///   execution.
  ///
  /// ### Example: Reusable Auditor
  /// ```dart
  /// // Define a reusable instruction
  /// final auditor = Instruction<Cell, Pulse, Pulse>((p, {cell, user}) {
  ///   print('Audit [${user}]: ${p.payload}');
  ///   return p;
  /// });
  ///
  /// // Bind it to a receptor
  /// final receptor = Receptor.instruction(auditor, user: 'SecurityLog');
  /// ```
  factory Receptor.instruction(Instruction<C, Pulse, Pulse> instruction, {dynamic user}) {
    return _Receptor<C>(instruction: instruction, user: user);
  }

  /// The advanced compositional factory for [Receptor], enabling the creation
  /// of structured, three-stage pulse processing pipelines.
  ///
  /// ### When to use
  /// Use this factory when you need to enforce a clear separation of concerns
  /// within a cell's transformation logic. It is the standard tool for
  /// building robust signal processing chains that require:
  ///
  /// - **Sanitization**: Cleaning or normalizing data in [preProcess] before
  ///   it reaches core logic.
  /// - **Business Logic**: Performing the primary transformation in the
  ///   central [instruction].
  /// - **Validation**: Enforcing invariants or "Test Rules" in [postProcess]
  ///   before the state is committed.
  ///
  /// ### How it works
  /// 1. The receptor executes the stages in strict sequential order:
  ///    `preProcess` → `instruction` → `postProcess`.
  /// 2. **Data Flow**: The output of one stage becomes the input of the next.
  /// 3. **Filtering**: If any stage returns `null`, the pipeline
  ///    short-circuits immediately and the pulse is dropped.
  /// 4. **Resilience**: Each stage is independently shielded; an error in one
  ///    stage is logged, and the pipeline recovers to the last valid state.
  /// 5. **Synchronous Pipeline**: All stages execute synchronously.
  ///
  /// ### Parameters:
  /// - [instruction]: The core transformation logic (the "Reasoning" phase).
  /// - [preProcess]: Logic executed before the core (e.g., sanitization).
  /// - [postProcess]: Logic executed after the core (e.g., final validation).
  /// - [reaction]: A simplified transform used instead of an instruction chain.
  /// - [init]: Runs once when the receptor is activated on a cell.
  /// - [user]: Factory for per-invocation metadata passed to pipeline stages.
  ///
  /// ### Example: Secure Multi-Stage Processor
  /// ```dart
  /// final secureReceptor = Receptor.pipeline(
  ///   preProcess: Instruction((p, {cell, user}) => Pulse(p.payload.trim())),
  ///   instruction: Instruction((p, {cell, user}) => Pulse(p.payload.toUpperCase())),
  ///   postProcess: Instruction((p, {cell, user}) => p.payload.length > 5 ? p : null),
  /// );
  /// ```
  factory Receptor.pipeline(
      {Instruction? instruction,
      Instruction? preProcess,
      Instruction? postProcess,
      Pulse? Function(Pulse pulse, C host, {dynamic user})? reaction,
      void Function()? init,
      dynamic Function()? user}) {
    return _Receptor<C>(
        instruction: instruction,
        preProcess: preProcess,
        postProcess: postProcess,
        reaction: reaction,
        init: init,
        user: user);
  }

  /// Returns a shallow, unactivated copy of the current [Receptor].
  ///
  /// ### When to use
  /// Use this when you need to duplicate a receptor's transformation logic for
  /// a different cell. While the framework handles this automatically during
  /// cell creation, manual cloning is useful for:
  ///
  /// - **Graph Prototyping**: Creating variations of a signal path from a
  ///   common base template.
  /// - **Dynamic Receptors**: Replicating a complex pipeline to be bound to
  ///   multiple ephemeral cells.
  ///
  /// ### How it works
  /// 1. It creates a new receptor instance that shares the same underlying
  ///    instruction set and user metadata.
  /// 2. The resulting object is a **Stateless Template** – it is not bound
  ///    to any cell, and [isActivated] returns `false`.
  /// 3. Activating the clone binds it to a specific [Cell] instance without
  ///    affecting the original receptor's state.
  ///
  /// ### Returns:
  /// A new unactivated [Receptor] instance with the same logic.
  Receptor<C> get clone;

  /// A specialized static factory that creates a type-safe [Receptor] for
  /// explicit signal transformations between specific [Pulse] types.
  ///
  /// ### When to use
  /// Use this when you need to bridge two distinct pulse types (e.g., converting
  /// a `Pulse<String>` into a `Pulse<int>`) with full static analysis support.
  /// It is the preferred tool for:
  ///
  /// - **Type Bridging**: Explicitly mapping data from one domain type to
  ///   another.
  /// - **Strongly-Typed Boundaries**: Ensuring that a receptor only accepts
  ///   and produces specific pulse payloads.
  /// - **Library Development**: Providing clear, type-safe APIs for custom
  ///   signal processors.
  ///
  /// *Note: While [Receptor.instruction] handles generic pulses, this method
  /// enforces the [I] and [O] types at compile time.*
  ///
  /// ### How it works
  /// 1. It takes an [Instruction] that is strictly typed for the input [I]
  ///    and output [O].
  /// 2. It wraps this logic into a [Receptor] instance bound to cell type [C].
  /// 3. The resulting receptor performs the transformation while maintaining
  ///    the internal type integrity of the signal.
  ///
  /// ### Type Parameters:
  /// - [C]: The concrete [Cell] type that will host this receptor.
  /// - [I]: The expected type of the incoming [Pulse] (Input).
  /// - [O]: The type of the resulting [Pulse] (Output).
  ///
  /// ### Parameters:
  /// - [instruction]: The type-safe logic unit to use for the transformation.
  ///
  /// ### Example: String to Length Transformer
  /// ```dart
  /// final lengthReceptor = Receptor.typed<MyCell, Pulse<String>, Pulse<int>>(
  ///   Instruction((p, {cell, user}) => Pulse(p.payload.length))
  /// );
  /// ```
  static Receptor<C> typed<C extends Cell, I extends Pulse, O extends Pulse>(
      Instruction<C, I, O> instruction) {
    return _Receptor<C>(instruction: instruction);
  }

  /// Orchestrates the formal transition of a signal from **Perception** to
  /// **Reasoning** by executing the transformation pipeline.
  ///
  /// ### When to use
  /// This is the central execution entry point for receptor logic. You rarely
  /// call this method directly in application code, as the framework invokes
  /// it automatically when a [Pulse] arrives at the cell's boundary.
  ///
  /// Manual invocation is primarily used for:
  /// - **Testing**: Verifying a receptor's transformation or filtering logic
  ///   in isolation.
  /// - **Middleware**: Manually triggering cell updates from specialized
  ///   event sources.
  ///
  /// ### How it works
  /// 1. **Handshake**: It performs an authorization handshake if the incoming
  ///    pulse is a defensive proxy (shell).
  /// 2. **Validation**: It validates the pulse against the host cell's
  ///    governance policies and invariants.
  /// 3. **Pipeline Execution**: It sequentially executes the internal stages
  ///    (e.g., `preProcess` → `instruction` → `postProcess`).
  /// 4. **Result**: It returns the final transformed [Pulse] to be committed
  ///    to state, or `null` if the signal was dropped/filtered.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to process.
  ///
  /// ### Returns:
  /// The transformed pulse, or `null` if the signal was terminated.
  FutureOr<Pulse?> call(Pulse pulse);

  /// Returns an asynchronous execution adapter for this receptor.
  ///
  /// ### When to use
  /// Use this when you need to interact with the receptor from an
  /// asynchronous context or require precise control over the signal's
  /// propagation lifecycle.
  ///
  /// - **Asynchronous Entry**: Triggering pulses from `Future`-returning
  ///   functions, network responses, or stream listeners.
  /// - **Deterministic Completion**: When you need to ensure that the
  ///   entire reactive wave is finished before proceeding (e.g., in tests
  ///   or complex multi-step updates).
  ///
  /// ### How it works
  /// 1. The getter provides a [ReceptorAsync] proxy that wraps the receptor's
  ///    core transformation logic.
  /// 2. It converts the synchronous pipeline execution into an asynchronous
  ///    [Future]-based API.
  /// 3. It exposes advanced synchronization options, such as waiting for
  ///    serialized completion across the entire downstream graph.
  ///
  /// ### Returns:
  /// A [ReceptorAsync] handle for asynchronous pulse injection.
  ///
  /// ### Example: Waiting for Full Propagation
  /// ```dart
  /// // Trigger a pulse and wait for the entire graph to settle
  /// await receptor.async.call(myPulse, serializedCompletion: true);
  /// ```
  ReceptorAsync<C> get async;

  /// Formally activates the receptor by binding its transformation logic to
  /// a concrete [cell] instance.
  ///
  /// ### When to use
  /// You never call this method directly in application code. The framework
  /// invokes it automatically during the cell construction process (e.g.,
  /// via [Cell.fromNucleus]).
  ///
  /// ### How it works
  /// 1. It links the receptor to its host [cell], providing the necessary
  ///    operational context.
  /// 2. It enables the [cell] getter, allowing instructions to access the
  ///    host's state.
  /// 3. It transitions the receptor's state so that [isActivated] returns `true`.
  ///
  /// ### Parameters:
  /// - [cell]: The cell to bind this receptor to.
  ///
  /// ### Returns:
  /// `true` if activation was successful, `false` otherwise.
  bool activate(C cell);

  /// Indicates whether this receptor has transitioned from a stateless template
  /// to a functional, cell-bound instance.
  ///
  /// ### When to use
  /// This is primarily used for **Internal Diagnostics** and **Lifecycle
  /// Management**. It allows framework extensions or custom monitoring tools
  /// to verify if a receptor is ready to process signals.
  ///
  /// ### How it works
  /// A receptor starts its life as a stateless template (blueprint). This
  /// getter returns `true` only after the [activate] method has been
  /// successfully invoked by the host [Cell] during its initialization.
  ///
  /// ### Returns:
  /// `true` if the receptor is activated and bound to a cell.
  bool get isActivated;

  /// The host [Cell] instance that this receptor is currently serving.
  ///
  /// ### When to use
  /// This is the primary way for transformation logic to access **Host
  /// Context**. Use it inside custom instructions to read the current
  /// state of the cell or to access its metadata.
  ///
  /// ### How it works
  /// It returns a reference to the [Cell] that successfully called
  /// [activate] on this receptor.
  ///
  /// ### Returns:
  /// The host cell instance.
  C get cell;

  /// The receptor's effect footprint.
  ///
  /// Defaults to [Purity.pure]. Custom receptors that perform external I/O
  /// must override this (see `Effectful`).
  ///
  /// The graph uses this in [CellGraph.purityOf] to decide whether a cell
  /// is exactly replayable, journal-replayable, or not replayable at all.
  Purity get purity;

  /// A stable version string identifying this receptor's implementation.
  ///
  /// Used by the replay engine to dispatch to the correct receptor
  /// when the ledger's recorded version differs from the current one. The
  /// default is `'0.0.0'`, which is treated as "unversioned" — a receptor
  /// with an unversioned implementation cannot be replayed across
  /// implementation changes, and the replay engine will refuse to do so.
  String get version;

  /// The underlying [Instruction] used for pass-through transformations.
  ///
  /// This is an internal constant used by the framework to optimize
  /// pass-through behavior. Human developers should use [Receptor.passThrough]
  /// directly.
  ///
  /// ### Returns:
  /// A pass-through instruction that forwards pulses unchanged.
  static Instruction<Cell, Pulse, Pulse> get passThroughRule =>
      const _PulseRulePassThrough();
}

// ─────────────────────────────────────────────────────────────────────
// _PulseRulePassThrough
// ─────────────────────────────────────────────────────────────────────

/// A pass-through instruction that forwards pulses unchanged.
///
/// [_PulseRulePassThrough] performs an identity transformation, returning the
/// input pulse unchanged. It is used internally for the default
/// [Receptor.passThrough] behavior.
///
/// ### When to use
/// This is an internal implementation detail. Use [Receptor.passThrough]
/// for pass-through behavior in application code.
///
/// ### How it works
/// The [call] method returns the input pulse unchanged.
///
class _PulseRulePassThrough implements Instruction<Cell, Pulse, Pulse> {
  /// Creates a pass-through instruction.
  ///
  /// This constructor is typically used to create a singleton instance.
  const _PulseRulePassThrough();

  /// Combines this instruction with another.
  ///
  /// Since this is a pass-through instruction, combining it with another
  /// instruction returns the other instruction (the pass-through is a no-op).
  ///
  /// ### Parameters:
  /// - [other]: The instruction to combine with.
  ///
  /// ### Returns:
  /// The [other] instruction, as the pass-through has no effect.
  @override
  Instruction<Cell, Pulse, Pulse> operator +(
      covariant Instruction<Cell, Pulse<dynamic>, Pulse<dynamic>> other) {
    return other;
  }

  /// Executes the pass-through transformation.
  ///
  /// This method returns the input pulse unchanged.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to forward.
  /// - [cell]: The host cell context (ignored for pass-through).
  /// - [future]: Optional callback for asynchronous continuation (ignored).
  /// - [token]: Optional token (ignored).
  ///
  /// ### Returns:
  /// The input pulse unchanged.
  @override
  Pulse<dynamic>? call(Pulse<dynamic> pulse,
      {Cell? cell,
      void Function({required Pulse<dynamic>? result, required dynamic token})?
          future,
      dynamic token}) {
    return pulse;
  }
}
