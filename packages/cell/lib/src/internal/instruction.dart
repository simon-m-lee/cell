// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../cell.dart';

// ─────────────────────────────────────────────────────────────────────
// Instruction Implementation (_Instruction)
// ─────────────────────────────────────────────────────────────────────

/// The concrete implementation of [Instruction].
///
/// [_Instruction] wraps a transformation function into a formal reactive
/// contract. It is the primary workhorse for all instruction-based logic
/// in the framework.
///
/// ### When to use
/// This class is instantiated by the [Instruction] factory. You rarely need
/// to reference it directly in application code.
///
/// ### How it works
/// 1. It stores the transformation function and optional user metadata in
///    an optimized internal record.
/// 2. When [call] is invoked, it executes the function synchronously with
///    the provided parameters.
/// 3. It handles both standard and delayed/future propagation modes.
///
/// ### Type Parameters:
/// - [C]: The type of the host [Cell].
/// - [I]: The type of the incoming [Pulse].
/// - [O]: The type of the resulting [Pulse].
class _Instruction<C extends Cell, I extends Pulse, O extends Pulse>
    extends InstructionBase<C, I, O> {
  /// Creates a standard instruction from a transformation function.
  ///
  /// ### Parameters:
  /// - [instruction]: The transformation function.
  /// - [user]: Optional user metadata.
  const _Instruction(super.instruction, {super.user}) : super();

  /// Creates a delayed instruction with future propagation support.
  ///
  /// ### Parameters:
  /// - [instruction]: The transformation function with future callback.
  /// - [user]: Optional user metadata.
  /// - [future]: Optional future callback.
  /// - [token]: Optional token for identifying the instruction.
  const _Instruction.future(super.instruction, {super.user}) : super.future();
}

// ─────────────────────────────────────────────────────────────────────
// InstructionBase
// ─────────────────────────────────────────────────────────────────────

/// The foundational implementation and architectural base for all [Instruction]
/// variants.
///
/// [InstructionBase] provides the common infrastructure for defining,
/// composing, and executing transformation logic within the reactive graph.
/// It is engineered for **High-Performance Composition**, allowing complex
/// processing pipelines to be built from simple, discrete functional units.
///
/// ### When to use
/// Use [InstructionBase] as the foundational class when implementing custom
/// [Instruction] variants that require shared infrastructure for execution,
/// composition, and memory optimization. It serves as the architectural
/// anchor for all logic units within the reactive fabric.
///
/// ### How it works
/// 1. **Encapsulation**: It wraps transformation functions into a formal
///    reactive contract, providing the necessary signatures to interact
///    with a [Cell] and its [Pulse] stream.
/// 2. **Composition Engine**: It implements the `+` operator, enabling the
///    sequential linking of logic units into an [InstructionChain].
/// 3. **Memory Optimization**: It utilizes a **Flyweight Strategy** by
///    packing configuration data into compact, internal records to minimize
///    heap footprint.
/// 4. **Resilient Execution**: It provides a safety boundary during
///    synchronous invocation; exceptions are caught and logged, while the
///    signal recovers using a fallback strategy to prevent graph-wide failures.
/// 5. **Future Propagation**: It supports asynchronous continuation via the
///    [future] callback mechanism.
///
/// ### Type Parameters:
/// * [C]: The type of the host [Cell] (the transformation target).
/// * [I]: The type of the incoming [Pulse] (the input).
/// * [O]: The type of the resulting [Pulse] (the output).
abstract class InstructionBase<C extends Cell, I extends Pulse, O extends Pulse>
    implements Instruction<C, I, O> {
  /// The internal configuration record storing the instruction logic.
  ///
  /// This record is optimized to only contain the fields actually used by
  /// the instruction, minimizing memory overhead.
  ///
  /// ### Fields:
  /// - [instruction]: The primary transformation function.
  /// - [long]: The delayed/future propagation function.
  /// - [user]: Optional user metadata.
  // ignore: prefer_typing_uninitialized_variables, strict_top_level_inference
  final _record;

  /// Retrieves the primary instruction function from the record.
  ///
  /// Returns `null` if no instruction is stored.
  ///
  /// ### Returns:
  /// The instruction function, or `null`.
  Function? get _instruction {
    return get<Function?>(() => _record.instruction, orElse: null);
  }

  /// Retrieves the delayed/future propagation function from the record.
  ///
  /// Returns `null` if no delayed function is stored.
  ///
  /// ### Returns:
  /// The delayed propagation function, or `null`.
  Function? get _long {
    return get<Function?>(() => _record.long, orElse: null);
  }

  /// Optional user-defined data that can be accessed within the instruction.
  ///
  /// This data is passed to the instruction function during execution.
  ///
  /// ### Returns:
  /// The user metadata, or `null` if not set.
  dynamic get _user => get<dynamic>(() => _record.user, orElse: null);

  /// Creates a synchronous logic unit that establishes the primary **Causal
  /// Contract** for a signal transformation.
  ///
  /// The default [InstructionBase] constructor is the architectural anchor for
  /// standard, discrete processing steps within the reactive fabric.
  ///
  /// ### When to use
  /// Use this constructor for standard signal processing tasks that can be
  /// completed immediately without awaiting asynchronous results.
  /// - **Data Mapping**: Transforming payloads (e.g., `pulse.map((v) => v + 1)`).
  /// - **Integrity Checks**: Validating signal metadata before propagation.
  /// - **Contextual Tagging**: Attaching or modifying forensic metadata.
  ///
  /// ### How it works
  /// 1. **Encapsulation**: It wraps the provided [instruction] function into
  ///    a formal [Instruction] interface.
  /// 2. **Context Injection**: During execution, the host [Cell] and optional
  ///    [user] metadata are automatically passed to the logic block.
  /// 3. **Record Optimization**: The logic and metadata are stored in a
  ///    compact record to minimize memory footprint.
  ///
  /// ### Example
  /// ```dart
  /// final increment = InstructionBase<CounterCell, Pulse<int>, Pulse<int>>(
  ///   (pulse, {cell, user}) => pulse.map((v) => v + 1)
  /// );
  /// ```
  ///
  /// ### Parameters:
  /// * [instruction]: **The Logic Gateway.** A synchronous function that
  ///   defines how the input [Pulse] is transformed. Returning `null`
  ///   effectively terminates the signal path.
  /// * [user]: **Operational Context.** Optional metadata passed to the
  ///   instruction at runtime to guide its behavior.
  ///
  /// ### Returns:
  /// An [Instruction] instance representing a **Synchronous Transformation Gate**.
  ///
  /// ### See Also:
  /// * [InstructionBase.future]: For logic units requiring asynchronous deferral.
  /// * [InstructionChain]: For linking multiple logic gates into a pipeline.
  const InstructionBase(
      O? Function(I pulse, {C? cell, dynamic user}) instruction,
      {dynamic user})
      : _record = user != null
      ? (instruction: instruction, user: user)
      : (instruction: instruction);

  /// Creates a base rule with future propagation support.
  ///
  /// ### When to use
  /// Use this constructor when the instruction needs to control when
  /// propagation continues after an asynchronous operation, such as for
  /// implementing delays, debouncing, or conditional propagation.
  ///
  /// ### How it works
  /// 1. The [instruction] function receives a [future] callback.
  /// 2. The [token] parameter identifies which instruction is being processed.
  /// 3. The callback must be called to continue propagation.
  /// 4. The instruction itself returns `null` immediately, deferring the
  ///    actual propagation to the callback.
  ///
  /// ### Parameters:
  /// - [instruction]: The function with access to the [future] callback.
  /// - [user]: Optional user metadata.
  const InstructionBase.future(
      O? Function(I pulse,
          {C? cell,
          dynamic user,
          void Function({required Pulse? result, required dynamic token})?
          future,
          dynamic token})
      instruction,
      {dynamic user})
      : _record = user != null
      ? (long: instruction, user: user)
      : (long: instruction);

  /// Creates a base rule directly from a property record.
  ///
  /// This constructor is intended for internal use and advanced extension patterns,
  /// allowing for direct assignment of the configuration record.
  ///
  /// ### Parameters:
  /// - [record]: The pre-configured record containing instruction logic.
  const InstructionBase.fromRecord(dynamic record) : _record = record;

  /// Executes the transformation logic of this instruction with built-in
  /// resilience.
  ///
  /// ### When to use
  /// This is the primary internal execution engine for instructions. It is
  /// typically invoked by a host receptor or a parent chain. Manual
  /// invocation is primarily useful for:
  /// - **Unit Testing**: Verifying transformation logic in isolation.
  /// - **Logic Integration**: Manually processing a signal within a
  ///   specialized reactive context.
  ///
  /// ### How it works
  /// 1. It resolves the logic and metadata from the internal optimized
  ///    configuration.
  /// 2. It invokes the instruction function synchronously with the provided
  ///    pulse, cell context, and user metadata.
  /// 3. It enforces **Type Integrity** by validating that the result matches
  ///    the expected output type.
  /// 4. If the instruction was created with [Instruction.future], the
  ///    [future] callback is provided to enable asynchronous continuation.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to transform.
  /// - [cell]: The host cell context.
  /// - [future]: Optional callback for asynchronous continuation.
  /// - [token]: Optional token for identifying the instruction.
  /// - [user]: Optional user metadata (overrides the stored user).
  ///
  /// ### Returns:
  /// The transformed pulse, or `null` if the signal was terminated.
  @override
  O? call(I pulse,
      {C? cell,
        void Function({required Pulse? result, required dynamic token})? future,
        dynamic token}) {
    void future_({required Pulse? result, required dynamic token}) {
      if (future != null) {
        future(result: result, token: token);
      }
      // When no external continuation is attached, the result is dropped
      // silently — this is the normal unit-testing / terminal-cell path.
    }

    try {
      Pulse? result;
      final instruction = _instruction;
      if (instruction != null) {
        result = instruction(pulse, cell: cell, user: _user);
      } else {
        final long = _long;
        if (long != null) {
          result = long(pulse,
              cell: cell, user: _user, future: future_, token: null);
        }
      }

      if (result == null) return null;
      return result as dynamic;
    } catch (e, stackTrace) {
      (pulse as PulseBase)._fail(e, stackTrace: stackTrace);
    }
    return null;
  }

  /// Combines this rule with another to create a [InstructionChain].
  ///
  /// This operator returns a new [InstructionChain] where `this` rule will be
  /// executed first, followed by the [other] rule, creating a sequential
  /// synchronous pipeline.
  ///
  /// ### Parameters:
  /// - [other]: The `Instruction` to append to the processing chain.
  ///
  /// ### Returns:
  /// A new [InstructionChain] containing both rules.
  @override
  Instruction<C, I, O> operator +(covariant Instruction other) {
    return InstructionChain<C, I, O>([this, other]);
  }
}

// ─────────────────────────────────────────────────────────────────────
// InstructionChainMixin
// ─────────────────────────────────────────────────────────────────────

/// A mixin that provides the core execution engine for composite instructions.
///
/// [InstructionChainMixin] encapsulates the logic required to orchestrate a
/// sequence of instructions, managing the data flow between stages and
/// providing automated error resilience.
///
/// ### When to use
/// This mixin is intended for use by composite instruction implementations
/// that need to execute multiple logic units. It handles both default
/// sequential execution and custom orchestration strategies.
///
/// ### How it works
/// 1. **Entry Point**: The [call] method resolves the execution logic from
///    the underlying configuration.
/// 2. **Sequential Evaluation**: It iterates through the instruction set,
///    passing the output of one stage as the input to the next.
/// 3. **Synchronous Processing**: All instructions execute synchronously.
///    Each instruction's result is immediately passed to the next.
/// 4. **Result Normalization**: It performs dynamic type checking to ensure
///    the signal conforms to the expected output type.
/// 5. **Future Propagation**: It manages the [future] callback chain for
///    asynchronous continuation.
///
/// ### Type Parameters:
/// * [C]: The type of the host [Cell].
/// * [I]: The type of the incoming [Pulse].
/// * [O]: The type of the resulting [Pulse].
mixin InstructionChainMixin<C extends Cell, I extends Pulse, O extends Pulse>
on InstructionBase<C, I, O> {
  /// Retrieves the custom strategy or default chain rule.
  ///
  /// ### Returns:
  /// The instruction function to execute, or the default chain rule if no
  /// custom strategy is provided.
  @override
  Function? get _instruction {
    return get<Function?>(() => _record.instruction, orElse: _chainRule);
  }

  /// Retrieves the list of instructions in the chain.
  ///
  /// ### Returns:
  /// An iterable of [Instruction] objects in execution order, or `null`
  /// if no instructions are stored.
  Iterable<Instruction>? get _instructions =>
      get<Iterable<Instruction>?>(() => _record.instructions, orElse: null);

  /// Executes the transformation chain synchronously with future propagation support.
  ///
  /// ### When to use
  /// This is the primary implementation of the [Instruction.call] contract
  /// for composite instructions. It is invoked automatically when a pulse
  /// enters a receptor or a nested chain.
  ///
  /// ### How it works
  /// 1. **Strategy Resolution**: It first checks for a custom orchestration
  ///    strategy provided during construction.
  /// 2. **Execution**:
  ///    - If a strategy exists, it is executed synchronously with the
  ///      current pulse and context.
  ///    - Otherwise, it falls back to the default sequential evaluation.
  /// 3. **Safety Boundary**: The entire call is wrapped in a safety
  ///    boundary. Orchestration errors are caught, logged to the pulse's
  ///    trace, and the signal is terminated to protect the graph.
  /// 4. **Normalization**: The result is validated to ensure type
  ///    consistency.
  /// 5. **Future Propagation**: The [future] callback is passed through
  ///    to enable asynchronous continuation.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to transform.
  /// - [cell]: The host cell context.
  /// - [future]: Optional callback for asynchronous continuation.
  /// - [token]: Optional token for identifying the instruction.
  /// - [user]: Optional user metadata.
  ///
  /// ### Returns:
  /// The final transformed pulse, or `null` if terminated.
  @override
  O? call(
      I pulse, {
        C? cell,
        void Function({required Pulse? result, required dynamic token})? future,
        dynamic token,
      }) {
    void future_({required Pulse? result, required dynamic token}) {
      future?.call(result: result, token: token);
    }

    try {
      Pulse? result;
      final custom =
      get<Function?>(() => _record.instruction, orElse: null);
      if (custom != null) {
        // User-provided strategy: its documented type is
        // `O? Function(I, {cell, user})` — it has no `future` parameter.
        // Invoke it exactly once; a throwing strategy is contained below,
        // never re-run (re-running would execute side effects twice).
        result = custom(pulse, cell: cell, user: _user);
      } else {
        // Default sequential rule: it accepts the `future` continuation.
        result = _chainRule(pulse, cell: cell, user: _user, future: future_);
      }

      if (result == null) return null;
      return result as dynamic;
    } catch (e, stackTrace) {
      (pulse as PulseBase)._fail(e, stackTrace: stackTrace);
    }
    return null;
  }

  /// Executes the transformation chain synchronously.
  ///
  /// ### How it works
  /// 1. It iterates through the instruction list in order.
  /// 2. Each instruction's result becomes the input for the next.
  /// 3. If an instruction supports future propagation, it handles the
  ///    callback chain.
  /// 4. If any instruction returns `null`, the chain short-circuits.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to transform.
  /// - [cell]: The host cell context.
  /// - [user]: Optional user metadata.
  /// - [future]: Optional callback for asynchronous continuation.
  ///
  /// ### Returns:
  /// The final transformed pulse, or `null` if terminated.
  O? _chainRule(I pulse,
      {C? cell,
        dynamic user,
        void Function({required Pulse? result, required dynamic token})?
        future}) {
    final instructions = _instructions;
    if (instructions != null) {
      void future_({required Pulse? result, required dynamic token}) {
        if (token is Function || token is Instruction) {
          Instruction instruction;
          for (int i = 0; i < instructions.length; i++) {
            instruction = instructions.elementAt(i);

            if (!identical(token, instruction)) {
              continue;
            }

            try {
              if (result == null) return;
              result = instruction.call(result,
                  cell: cell,
                  future: future_,
                  token: (i + 1) < instructions.length
                      ? instructions.elementAt(i + 1)
                      : null);
            } catch (e, stackTrace) {
              (pulse as PulseBase)._fail(e, stackTrace: stackTrace);
              result = null;
            }

            if (result == null) {
              return;
            }
          }
        } else if (future != null) {
          future(result: result, token: token);
        }
      }

      Pulse? result = pulse;
      Instruction instruction;

      for (int i = 0; i < instructions.length; i++) {
        instruction = instructions.elementAt(i);
        try {
          result = instruction.call(result as Pulse,
              cell: cell,
              future: future_,
              token: (i + 1) < instructions.length
                  ? instructions.elementAt(i + 1)
                  : null);
        } catch (e, stackTrace) {
          // Every [Instruction] accepts the same `call` signature — do not
          // re-run the stage. Re-invoking after a failure would execute
          // side effects twice.
          (pulse as PulseBase)._fail(e, stackTrace: stackTrace);
          result = null;
        }
        if (result == null) return null;
      }

      if (result == null) return null;
      return result as dynamic;
    }
    return pulse as dynamic;
  }
}