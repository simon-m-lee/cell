// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The durability actions a [MemoryCell] routes through its receptor chain.
///
/// One instruction per action. `apply` is the synchronous adopt; the other
/// seven are `Instruction.future` bodies that serialize on the runtime's
/// turn chain and resume the receptor continuation exactly once.
///
/// ### When to use
/// Read [MemoryAction] when inspecting a [MemoryCell]'s receptor chain to
/// understand which action a pulse selects, or when writing a custom
/// dispatcher for a memory cell variant. The public surface of a
/// [MemoryCell] has one method per action; each method tears off its own
/// command and routes it through this catalog.
///
/// ### How it works
/// The eight values are the eight durability actions a memory cell
/// performs, in roughly the order a typical call site exercises them:
/// 1. **[apply]** — adopt an incoming pulse's payload as the retained
///    value.
/// 2. **[load]** — read the store and hydrate the cell.
/// 3. **[save]** — write the current value with one compare-and-swap
///    attempt.
/// 4. **[unload]** — flush, detach, drop the in-memory value, and stop
///    emitting.
/// 5. **[attach]** — wire an upstream cell through `Cell.observe`.
/// 6. **[detach]** — stop the upstream wiring created by [attach].
/// 7. **[close]** — flush once and release the store.
/// 8. **[remove]** — delete the durable record and clear memory.
///
/// [of] classifies a pulse into one of these values; the dispatcher then
/// invokes the matching instruction.
///
/// ### Non-obvious
/// - **[apply] is the only synchronous action.** The other seven are
///   asynchronous (`Instruction.future` bodies); they serialize on the
///   runtime's turn chain and resume the receptor continuation once,
///   when their turn finishes.
/// - **A drop calls the continuation never.** An action may decide to
///   drop a pulse (a rejected adopt, a failed attach precondition, a
///   closed cell); in that case the continuation is not resumed and no
///   downstream broadcast happens.
/// - **The eight values are not a bitmask.** One pulse selects exactly
///   one action, and the catalog maps each to one instruction.
///
/// ### See also
/// - [MemoryCommand] — the pulse that carries an action.
/// - [MemoryEvent] — what a completed action reports downstream.
/// - [MemoryCell] — the cell that routes actions through this catalog.
///
/// ### AI Agent Guide
/// **Layer:** Memory — action routing. Not a Cell, not a Flow, not a
/// Tissue book.
/// **When to use:** inspect a [MemoryCell]'s receptor chain to understand
/// which action a pulse selects, or write a custom dispatcher for a memory
/// cell variant.
/// **When NOT to use:** application code — every action has a public
/// method on [MemoryCell] that routes to it.
/// **Live signature:** `enum MemoryAction` — pinned at
/// `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryEvent] (the durability event a
/// completed action reports) or [MemoryCommand] (the pulse that carries an
/// action).
/// **Guide:** see the memory HowTo for "the receptor dispatcher chain".
/// **Cross-layer:** none — memory-internal. A Cell or Flow never sees a
/// [MemoryAction] directly.
enum MemoryAction {
  /// Adopt the pulse payload as the retained value.
  ///
  /// The synchronous action. The body encodes the value, commits it as
  /// the in-memory value, marks the cell dirty when the encoded payload
  /// differs from the last stored payload, and schedules a write per the
  /// cell's policy. Emits one [MemoryPulse] of [MemoryEvent.applied] on
  /// the event stream, unless the pulse is an echo of the cell's own last
  /// emission.
  apply,

  /// Read the store and hydrate the cell.
  ///
  /// Asynchronous: serializes on the runtime's turn chain. If the store
  /// returns an envelope, decodes it, adopts its revision and generation,
  /// and emits one [MemoryPulse] of [MemoryEvent.loaded]. If the store is
  /// empty, keeps the cell's initial value and emits nothing.
  load,

  /// Write the current value with one compare-and-swap attempt.
  ///
  /// Asynchronous. No-ops when the cell is not dirty or the policy is
  /// disabled. A successful write emits [MemoryEvent.stored]; a failed
  /// write reports on the cell's error stream and leaves the cell dirty.
  save,

  /// Flush, detach, drop the in-memory value, and stop emitting.
  ///
  /// Asynchronous. Waits for any in-flight write, issues one final write
  /// if still dirty, emits [MemoryEvent.unloaded], detaches the upstream,
  /// and closes the cell. The durable record remains; `unload` is not
  /// [remove].
  unload,

  /// Wire an upstream cell through `Cell.observe`.
  ///
  /// Asynchronous. Installs an observer on the upstream cell; every
  /// accepted upstream pulse is projected and adopted. Throws when the
  /// cell is already attached; call [detach] first.
  attach,

  /// Stop the upstream wiring created by `attach`.
  ///
  /// Asynchronous. Idempotent — detaching a cell that is not attached is
  /// a no-op.
  detach,

  /// Flush once and release the store.
  ///
  /// Asynchronous. Flushes if the cell is loaded, detaches, closes the
  /// cell's error stream, and closes the store when the cell owns it.
  /// Idempotent, including two calls made before the first one runs.
  close,

  /// Delete the durable record and clear memory.
  ///
  /// Asynchronous. Drains in-flight writes, fences them, deletes the
  /// store's record, clears the in-memory value, and emits
  /// [MemoryEvent.removed]. Does not close the cell — [load] may hydrate
  /// it again.
  remove;

  /// The action an incoming pulse selects.
  ///
  /// The framework's receptor pipeline wraps every non-composite pulse in
  /// a step wrapper before the chain runs, so `pulse is MemoryCommand` is
  /// false inside the dispatcher. The wrapper delegates [Pulse.type], and
  /// a [MemoryCommand] reports itself as its own type tag — that is the
  /// classification seam. A governed pulse (the `Cell.transaction` commit
  /// path) and everything else, including a domain [MemoryPulse], select
  /// [apply]; the adopt body already drops removed and unloaded memory
  /// events and echoes.
  ///
  /// ### Parameters:
  /// * [pulse]: The pulse to classify. Required. A [MemoryCommand] selects
  ///   its own action; everything else selects [apply].
  ///
  /// ### Returns:
  /// The [MemoryAction] the dispatcher should invoke for [pulse].
  ///
  /// ### Non-obvious
  /// - **The step wrapper is why this method reads `pulse.type`.** A
  ///   direct `pulse is MemoryCommand` check would be false inside the
  ///   dispatcher for a command the caller submitted, because the
  ///   framework wrapped it. Reading [Pulse.type] crosses the wrapper.
  /// - **Everything that is not a command selects [apply].** A transaction
  ///   commit, a domain [MemoryPulse] from a chained memory cell, and any
  ///   other pulse all fall into the adopt path. The adopt body's own
  ///   guards (echo suppression, memory-event filtering) do the rest.
  static MemoryAction of(Pulse pulse) {
    final tag = pulse.type;
    if (tag is MemoryCommand) return tag.action;
    return MemoryAction.apply;
  }
}

/// The command pulse a public method's tear-off builds.
///
/// A [Pulse] subclass, not a [MemoryPulse]: observers must never see the
/// `Completer`. The command carries its [action], the public method's
/// [reply] channel, and the `attach` arguments. The dispatcher reaches the
/// command through [Pulse.type] — the framework hands instructions a step
/// wrapper whose runtime type is not this class, but whose `type` getter
/// delegates to the wrapped pulse.
///
/// ### When to use
/// Read [MemoryCommand] when inspecting a pulse to decide whether it is an
/// action command (for debugging the receptor chain, or for building a
/// custom dispatcher). Application code does not construct one; every
/// command originates from a [MemoryCell] public method's tear-off.
///
/// ### Non-obvious
/// - **A [MemoryCommand] is not a [MemoryPulse].** Observers on a memory
///   cell's synapses see the *result* of an action (a [MemoryPulse]) or
///   nothing at all; they never see the command itself. The `Completer`
///   on [reply] is the action body's reply channel to the caller.
/// - **`type` returns `this`, not a string.** The framework's routing
///   reads [Pulse.type]; a command reports itself so [MemoryAction.of]
///   can classify it through the step wrapper. Do not rely on `type`'s
///   runtime value elsewhere; it is a classification seam, not a label.
/// - **The [reply] completer is not optional for a caller waiting on the
///   result.** When a public method submits a command, it waits on
///   [reply]. A command built without a [reply] (which the package's own
///   code does not do) would be fire-and-forget: the action runs, but no
///   one can observe its completion.
///
/// ### See also
/// - [MemoryAction] — the action a command selects.
/// - [MemoryPulse] — the durability signal a completed action emits.
/// - [Pulse] — the framework base this narrows.
///
/// ### AI Agent Guide
/// **Layer:** Memory — action carrier. Not a Cell, not a Flow, not a
/// Tissue book.
/// **When to use:** inspect a memory pulse to check if it is an action
/// command (rare); observe the receptor chain during debugging.
/// **When NOT to use:** application code — commands are created by
/// [MemoryCell]'s public method tear-offs; never construct one directly.
/// **Live signature:** `final class MemoryCommand<T> extends
/// PulseBase<T?>` — pinned at `cell_memory: 1.1.0`.
/// **Do NOT confuse with:** [MemoryPulse] (the durability signal a
/// completed action emits) or [MemoryEvent] (the completed-action
/// report). A command carries a request; a pulse carries the result.
/// **Guide:** see the memory HowTo for "the command pulse".
/// **Cross-layer:** none — memory-internal. A Cell or Flow never sees a
/// [MemoryCommand] directly.
final class MemoryCommand<T> extends PulseBase<T?> {
  /// Builds the command for [action].
  ///
  /// The [reply] completer is the public method's return channel;
  /// [source] and [project] are the `attach` arguments; [detach] is the
  /// `remove({bool detach})` flag.
  ///
  /// ### Parameters:
  /// * [action]: The [MemoryAction] this command runs. Required.
  /// * [reply]: The caller's reply channel. Optional; a command built
  ///   without one runs fire-and-forget (the package itself never does
  ///   this).
  /// * [source]: The upstream cell for [MemoryAction.attach]. Optional.
  /// * [project]: The projector for [MemoryAction.attach]. Optional.
  /// * [detach]: The `detach` flag for [MemoryAction.remove]. Defaults to
  ///   `true`.
  /// * [saveOnUpdate]: Whether an accepted upstream pulse should call
  ///   [MemoryCell.save]. Defaults to `false`. Ignored by every action
  ///   except [MemoryAction.attach].
  MemoryCommand(
      this.action, {
        this.reply,
        this.source,
        this.project,
        this.detach = true,
        this.saveOnUpdate = false,
      }) : super(payload: null);

  /// The durability action this command runs.
  final MemoryAction action;

  /// The public method's reply channel.
  ///
  /// Completed by the action body with the method's return value, or with
  /// [MemoryCorrupt], [MemoryConflict], or [StateError] on failure. Null
  /// when the caller chose not to receive a result; the action still
  /// runs.
  final Completer<Object?>? reply;

  /// The upstream cell for [MemoryAction.attach].
  ///
  /// `null` for every other action, and for an [MemoryAction.attach]
  /// command built without a source (which the package's own code does
  /// not do).
  @override
  final Cell? source;

  /// The projector for [MemoryAction.attach].
  ///
  /// `null` means "use the default projection" — adopt the pulse payload
  /// as `T?`. Ignored by every action except [MemoryAction.attach].
  final T? Function(Pulse pulse)? project;

  /// Whether [MemoryAction.remove] detaches the upstream wiring.
  ///
  /// Ignored by every action except [MemoryAction.remove].
  final bool detach;

  /// Whether [MemoryAction.attach] should call [MemoryCell.save] after an
  /// upstream pulse passes the [TestCell] gate and the payload validates.
  ///
  /// Ignored by every action except [MemoryAction.attach].
  final bool saveOnUpdate;

  /// Reports itself as its own type tag so [MemoryAction.of] can classify
  /// it through the step wrapper.
  ///
  /// The framework hands instructions a step wrapper whose runtime type
  /// is not this class; the wrapper delegates [Pulse.type], so returning
  /// `this` from [type] is what lets [MemoryAction.of] identify the
  /// command underneath the wrapper.
  @override
  dynamic get type => this;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;
}

/// The one-stage dispatcher chain a [MemoryCell] stores as its receptor.
///
/// Fork Dispatcher, as measured by the Phase 1 spike: a single
/// `Instruction.future` stage — no `strategy`, because a strategy never
/// sees the receptor continuation. The dispatcher selects exactly one
/// action from the catalog and forwards the continuation it was given; it
/// always returns `null` so the framework's receptor pipeline never
/// broadcasts a second time. A synchronous action's non-null result is
/// forwarded through the same continuation; an asynchronous action calls
/// it once when its turn finishes. A drop calls it never.
///
/// When the host is a deputy, the resumed pulse is mirrored to the root
/// cell's registry first — the continuation then delivers it to the
/// deputy's own registry. Principal observers therefore hear actions
/// performed through a context-only deputy, and each registry still
/// receives exactly one callback.
///
/// ### Non-obvious
/// - **Returning `null` is the whole point.** The dispatcher has already
///   forwarded the continuation to the chosen action; if it also returned
///   a non-null result, the framework would broadcast the pulse a second
///   time from the dispatcher's return path.
/// - **The deputy mirror happens before the continuation.** A pulse
///   resumed on a deputy reaches the principal's registry first, then the
///   deputy's. Without the mirror, an observer on the principal would
///   never see actions performed through a context-only deputy; with it,
///   each registry still receives exactly one callback.
/// - **`catalog` is captured, not looked up.** The map is closed over at
///   construction; the dispatcher does not read any cell field to find
///   the chosen action. That is why the same dispatcher chain is safe to
///   share across the deputy chain — the choice is a function of the
///   pulse, not of the cell.
Instruction<MemoryCell<T>, Pulse, Pulse> _memoryDispatcherChain<T>(
    Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>> catalog,
    ) {
  final dispatcher = Instruction<MemoryCell<T>, Pulse, Pulse>.future(
        (pulse, {cell, user, future, token}) {
      final host = cell!;
      final chosen = catalog[MemoryAction.of(pulse)]!;
      void resume({required Pulse? result, required dynamic token}) {
        if (result != null) {
          final root = host._rootCell;
          if (!identical(host, root)) {
            // The continuation owns the deputy's broadcast; the mirror
            // owns the principal's. Not the S5 double delivery.
            root.synapses.call(result);
          }
          future?.call(result: result, token: token);
        }
      }

      final out = chosen.call(pulse, cell: host, future: resume, token: token);
      if (out != null) {
        // The continuation owns the single broadcast.
        resume(result: out, token: token);
      }
      return null;
    },
  );
  return Instruction<MemoryCell<T>, Pulse, Pulse>.chain([dispatcher]);
}

/// The eight library-private action instructions of a [MemoryCell].
///
/// The bodies are the cell's instance action methods, moved from the old
/// public method bodies. Every instruction resolves its host through the
/// framework's `cell` argument — nothing is captured — so a deputy or clone
/// runs the action on its own nucleus.
///
/// ### Non-obvious
/// - **The catalog maps actions to instructions, not to method names.**
///   Each instruction is a `Pulse` → `Pulse` (or `Pulse` → `Future`) body
///   that the dispatcher calls with the current host. A custom catalog can
///   replace any entry without changing the dispatcher.
/// - **`apply` is the only synchronous body in the catalog.** The other
///   seven are `.future` instructions that return `null` and resume the
///   continuation themselves. The dispatcher does not distinguish the two
///   cases; it simply forwards the continuation and returns `null`.
/// - **Nothing is captured from a specific cell instance.** Every body
///   reads its host from the framework-supplied `cell` argument, so the
///   same catalog can serve the principal and every deputy in its chain.
Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>> _memoryCatalog<T>() =>
    {
      MemoryAction.apply: Instruction<MemoryCell<T>, Pulse, Pulse>(
            (pulse, {cell, user}) => cell!._applyAction(pulse),
      ),
      MemoryAction.load: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._loadAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.save: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._saveAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.unload: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._unloadAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.attach: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._attachAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.detach: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._detachAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.close: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._closeAction(pulse, future, token);
          return null;
        },
      ),
      MemoryAction.remove: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._removeAction(pulse, future, token);
          return null;
        },
      ),
    };