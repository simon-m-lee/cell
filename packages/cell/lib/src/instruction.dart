// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../cell.dart';

// ─────────────────────────────────────────────────────────────────────
// Instruction
// ─────────────────────────────────────────────────────────────────────

/// A discrete logic unit that defines how a [Receptor] reacts to a [Pulse].
///
/// In the biological metaphor, [Instruction]s are the DNA of the [Nucleus].
/// They provide the "blueprints" for signal transformation, allowing a
/// [Receptor] to process stimuli with forensic integrity. Instructions are
/// **stateless** and **composable**, allowing complex processing logic to be
/// assembled from small, focused units.
///
/// ### When to use
/// Use [Instruction] to encapsulate reusable transformations, filters, or
/// side-effects that can be shared across multiple receptors. It is the
/// standard tool for building multi-stage processing pipelines.
///
/// - **Reusable Logic**: Defining a standard sanitization or validation rule
///   used by many cells.
/// - **Pipeline Composition**: Building complex logic by chaining simple
///   instructions with the `+` operator.
/// - **Framework Extensions**: Creating specialized signal processors that
///   hook into the core reactive fabric.
///
/// *Note: For one-off logic, you rarely need to implement [Instruction]
/// directly. Instead, pass a closure to the [Receptor] constructor.*
///
/// ### How it works
/// 1. An instruction receives the host cell, the incoming [Pulse], and
///    optional `user` metadata.
/// 2. It returns a new [Pulse] (to continue propagation) or `null` (to
///    terminate the signal).
/// 3. Instructions are chained using the `+` operator. The output of the
///    first becomes the input of the second.
/// 4. If any instruction in a chain returns `null`, the entire chain
///    short-circuits.
/// 5. Execution is **synchronous** - instructions do not return `Future`.
///    For asynchronous behavior, use the [Instruction.future] factory or
///    the [Receptor.async] execution path.
///
/// ### Example: Validation & Sanitization Pipeline
/// ```dart
/// final trim = Instruction<Cell, String, String>((pulse, {cell, user}) {
///   return Pulse(pulse.payload.trim());
/// });
///
/// final validate = Instruction<Cell, String, String>((pulse, {cell, user}) {
///   return pulse.payload.isNotEmpty ? pulse : null;
/// });
///
/// // Create a reusable pipeline
/// final pipeline = trim + validate;
/// ```
///
/// ### Type Parameters:
/// * [C]: The type of the [Cell] that serves as the host/context.
/// * [I]: The type of the incoming [Pulse] (Input).
/// * [O]: The type of the resulting [Pulse] (Output).
///
/// See also:
/// * [Receptor] – The component that utilizes instructions to process signals.
/// * [InstructionChain] – The composite implementation for sequential execution.
/// - **Example**: See `example/instruction_pipeline_walkthrough.dart` for a
///   complete executable walkthrough of pattern matching, priority ordering, and
///   multicast routing.
/// - **HowTo**: See `guide/HowTo-Instruction.md` for a guide on implementing
///   custom instructions.
///
/// {@category Instructions}
/// {@category Pipelines & Internal}
abstract interface class Instruction<C extends Cell, I extends Pulse,
O extends Pulse> {
  /// Creates an [Instruction] from a standalone transformation function.
  ///
  /// ### When to use
  /// This is the primary entry point for creating custom logic. Use it when you
  /// need a simple, single-purpose transformation or filter without the
  /// overhead of implementing the interface.
  ///
  /// ### How it works
  /// The provided closure is invoked synchronously whenever a pulse arrives.
  /// It receives the [pulse], the host [cell] (for context-aware logic), and
  /// any [user] data passed during construction. The return value determines
  /// the next state of the signal: a new [Pulse] continues propagation, while
  /// `null` drops it.
  ///
  /// ### Parameters:
  /// - [instruction]: The function that transforms an input pulse [I] to an
  ///   output pulse [O]. Returning `null` terminates the signal.
  /// - [user]: Optional default context data passed to the rule function
  ///   during execution.
  ///
  /// ### Example: Rule with Configuration
  /// ```dart
  /// final multiplier = Instruction<Cell, int, int>((pulse, {cell, user}) {
  ///   final scale = user as int? ?? 1;
  ///   return Pulse(pulse.payload * scale);
  /// }, user: 3); // Default multiplier is 3
  /// ```
  ///
  /// ### See also:
  /// - **Example**: See `example/instruction_pipeline_walkthrough.dart` for a
  ///   complete executable walkthrough of pattern matching, priority ordering, and
  ///   multicast routing.
  /// - **HowTo**: See `guide/HowTo-Instruction.md` for a guide on implementing
  ///   custom instructions (including synchronous/asynchronous) and scheduling logic..
  const factory Instruction(
      O? Function(I pulse, {C? cell, dynamic user}) instruction, {dynamic user})
  = _Instruction<C, I, O>;

  /// Creates an [Instruction] with asynchronous future propagation support.
  ///
  /// ### When to use
  /// Use this factory when a transformation depends on an asynchronous event
  /// (e.g., a Timer, Network I/O, or Database lookup). It is the primary
  /// mechanism for implementing scheduling operators like `debounce`,
  /// `throttle`, and `delay`.
  ///
  /// ### How it works
  /// 1. The instruction is invoked synchronously but returns `null` to
  ///    suspend the immediate signal propagation.
  /// 2. It receives a [future] callback and a [token].
  /// 3. When the asynchronous task completes, calling `future(result: ..., token: token)`
  ///    resumes the propagation chain from this specific instruction point.
  ///
  /// ### Design Note: Result Propagation
  /// The [future] callback mechanism handles **lifecycle synchronization**
  /// and graph stabilization rather than terminal result retrieval. Because
  /// instructions operate within a [Cell] graph, the resumed pulse is
  /// automatically broadcast to all downstream [Synapses]. To act on the
  /// final result, developers should attach observers to the host cell
  /// rather than attempting to await the instruction's completion.
  ///
  /// ### Example:
  /// ```dart
  /// final futureInstruction = Instruction<Cell, Pulse, Pulse>.future(
  ///   (pulse, {cell, future, token, user}) {
  ///     Timer(Duration(seconds: 1), () {
  ///       future(result: pulse, token: token);
  ///     });
  ///     return null; // Pulse is not immediately propagated
  ///   },
  /// );
  /// ```
  /// ### Parameters:
  /// - [instruction]: The transformation function. It receives the [pulse],
  ///   host [cell], the [future] continuation callback, and the [token].
  /// - [user]: Optional static metadata for the instruction instance.
  ///
  /// ### Returns:
  /// An [Instruction] that suspends synchronous execution and supports
  /// out-of-band asynchronous resumption.
  ///
  /// ### See Also:
  /// - [ReceptorAsync]: The component that orchestrates these instructions.
  /// - [Cell.txApply]: For wrapping async updates in atomic transactions.
  /// - **Example**: See `example/instruction_pipeline_walkthrough.dart` for a
  ///   complete executable walkthrough of pattern matching, priority ordering,
  ///   and multicast routing.
  /// - **HowTo**: See `guide/HowTo-Instruction.md` for a guide on implementing
  ///   custom asynchronous instructions and scheduling logic.
  const factory Instruction.future(
      O? Function(I pulse, {C? cell, dynamic user,
      void Function({required Pulse? result, required dynamic token})? future,
      dynamic token}) instruction,
      {dynamic user}) = _Instruction<C, I, O>.future;

  /// Creates an [InstructionChain] that orchestrates multiple instructions.
  ///
  /// ### When to use
  /// Use this when you need to compose several discrete processing steps into
  /// a single, reusable pipeline. It is the primary tool for building
  /// multi-stage transformations where logic is partitioned into small units.
  ///
  /// - **Sequential Processing**: The standard way to apply a series of
  ///   filters and transformations in a specific order.
  /// - **Custom Orchestration**: Use the [strategy] parameter when you need
  ///   non-linear execution, such as branching, parallel processing, or
  ///   conditional logic based on the current pulse state.
  ///
  /// ### How it works
  /// 1. By default, it iterates through the [instructions] collection in
  ///    insertion order.
  /// 2. The output of the first instruction is passed as the input to the
  ///    second, and so on.
  /// 3. If a [strategy] is provided, the default sequential loop is replaced
  ///    by your custom function, which receives the list of instructions and
  ///    the current context.
  /// 4. All executions are synchronous. For asynchronous orchestration,
  ///    use [Instruction.future] within individual instructions or use
  ///    [Receptor.async] for the overall pipeline.
  ///
  /// ### Parameters:
  /// - [instructions]: The ordered collection of logic units to execute.
  /// - [user]: Optional metadata passed to the [strategy] or individual
  ///   instructions.
  /// - [strategy]: A function to override the default sequential execution
  ///   logic.
  ///
  /// ### Example: Pipeline with conditional skip
  /// ```dart
  /// final pipeline = Instruction.chain(
  ///   [trim, validate, log],
  ///   strategy: (pulse, {cell, user}) {
  ///     // Example: Skip validation if 'user' flag is set
  ///     var current = trim(pulse, cell: cell);
  ///     if (user != 'skip_val') {
  ///       current = validate(current!, cell: cell);
  ///     }
  ///     return current != null ? log(current, cell: cell) : null;
  ///   },
  /// );
  /// ```
  const factory Instruction.chain(Iterable<Instruction> instructions,
      {dynamic user,
        O? Function(I pulse, {C? cell, dynamic user})? strategy}) =
  InstructionChain<C, I, O>;

  /// Executes the transformation logic of this instruction synchronously.
  ///
  /// ### When to use
  /// Typically, you do not call this method directly. The framework invokes it
  /// automatically when a pulse arrives at a [Receptor]. Manual invocation is
  /// recommended primarily for:
  /// - **Testing**: Verifying instruction logic in isolation.
  /// - **Orchestration**: Building custom execution flows within an
  ///   [Instruction.chain] strategy.
  ///
  /// ### How it works
  /// 1. The instruction takes the incoming [pulse] and the host [cell] context.
  /// 2. It applies the internal transformation function or composite chain logic.
  /// 3. It returns the resulting [Pulse] (transformed or original), or `null`
  ///    to terminate the signal.
  /// 4. The [future] callback, if provided, enables asynchronous continuation
  ///    of the pipeline.
  ///
  /// ### Parameters:
  /// - [pulse]: The incoming pulse to transform.
  /// - [cell]: The host cell context.
  /// - [future]: Optional callback for asynchronous continuation.
  /// - [token]: Optional token for identifying the instruction.
  ///
  /// ### Returns:
  /// The transformed pulse, or `null` if the signal was terminated.
  ///
  /// ### Example: Testing an Instruction
  /// ```dart
  /// final doubleValue = Instruction<Cell, int, int>((p, {cell, user}) => Pulse(p.payload * 2));
  /// final result = doubleValue.call(Pulse(10));
  /// print((result as Pulse).payload); // 20
  /// ```
  O? call(I pulse,
      {C? cell,
        void Function({required Pulse? result, required dynamic token})? future,
        dynamic token});

  /// Combines this instruction with another to create an [InstructionChain].
  ///
  /// ### When to use
  /// This is the most idiomatic and readable way to compose multiple
  /// instructions. Use it to fluently build a sequential processing pipeline
  /// without the verbosity of the [Instruction.chain] factory.
  ///
  /// ### How it works
  /// 1. It creates an [InstructionChain] where `this` instruction is executed
  ///    first.
  /// 2. The output of `this` is passed as the input to the [other] instruction.
  /// 3. The resulting chain is itself an [Instruction], allowing for
  ///    continuous, multi-stage composition.
  ///
  /// ### Parameters:
  /// - [other]: The instruction to append to the processing chain.
  ///
  /// ### Returns:
  /// A new [InstructionChain] containing both instructions.
  ///
  /// ### Example
  /// ```dart
  /// final pipeline = trim + validate + persist;
  /// ```
  Instruction<C, I, O> operator +(covariant Instruction other);
}

// ─────────────────────────────────────────────────────────────────────
// InstructionChain
// ─────────────────────────────────────────────────────────────────────

/// A composite [Instruction] that orchestrates a sequence of processing units.
///
/// [InstructionChain] is the implementation behind the `+` operator and the
/// [Instruction.chain] factory. It enables the creation of complex processing
/// pipelines by linking discrete [Instruction]s together, where the output
/// of one stage serves as the input to the next.
///
/// ### When to use
/// Use a chain when you need to perform multiple, sequential operations on a
/// signal, such as:
/// - **Pipeline Processing**: Building a `Trim` -> `Sanitize` -> `Validate` sequence.
/// - **Signal Branching**: Using a custom strategy to choose which instruction
///   to run next based on the pulse's payload.
/// - **Reusable Middleware**: Grouping common logging and validation rules
///   into a single, shareable instruction.
///
/// *Note: You rarely need to instantiate this class directly. Use the `+`
/// operator for standard sequences.*
///
/// ### How it works
/// 1. **Sequential Execution**: By default, it iterates through its internal
///    collection of instructions in order.
/// 2. **Data Flow**: Each instruction's result becomes the input for the next
///    in the chain.
/// 3. **Synchronous Processing**: All instructions execute synchronously in
///    sequence. Each must complete before the next begins.
/// 4. **Strategic Control**: If a custom strategy is provided, it replaces
///    the default loop, giving you full control over how instructions are
///    invoked.
/// 5. **Future Propagation**: The chain supports asynchronous continuation
///    via the [future] callback mechanism.
///
/// ### Type Parameters:
/// * [C]: The type of the host [Cell].
/// * [I]: The type of the incoming [Pulse].
/// * [O]: The type of the resulting [Pulse].
///
/// ### Example: Sequential Pipeline
/// ```dart
/// final pipeline = trimInstruction + validateInstruction + logInstruction;
/// ```
///
/// See also:
/// * [Instruction] – The individual building blocks.
/// * [Instruction.chain] – The factory for creating chains with custom logic.
class InstructionChain<C extends Cell, I extends Pulse, O extends Pulse>
    extends InstructionBase<C, I, O> {
  /// Internal constructor for creating an [InstructionChain].
  ///
  /// ### When to use
  /// This constructor is typically called by the [Instruction.chain] factory
  /// or the `+` operator. It is not intended for general use.
  ///
  /// ### Parameters:
  /// - [instructions]: The ordered collection of instructions to be orchestrated.
  /// - [user]: Optional metadata passed to the [strategy] or individual instructions.
  /// - [strategy]: An optional function to override the default sequential
  ///   execution.
  ///
  /// ### Example: Custom Strategy
  /// ```dart
  /// final customChain = Instruction.chain(
  ///   [rule1, rule2],
  ///   strategy: (pulse, {cell, user}) {
  ///     // custom orchestration logic here
  ///     final r1 = rule1(pulse, cell: cell);
  ///     return r1 != null ? rule2(r1, cell: cell) : null;
  ///   },
  /// );
  /// ```
  const InstructionChain(Iterable<Instruction> instructions,
      {dynamic user, O? Function(I pulse, {C? cell, dynamic user})? strategy})
      : super.fromRecord(user != null
      ? strategy != null
      ? (
  instructions: instructions,
  user: user,
  instruction: strategy
  )
      : (instructions: instructions, user: user)
      : strategy != null
      ? (instructions: instructions, instruction: strategy)
      : (instructions: instructions));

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

