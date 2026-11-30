// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The durability actions a [MemoryCell] routes through its receptor chain.
///
/// One instruction per action. `apply` is the synchronous adopt; the
/// other eight are `Instruction.future` bodies that serialize on the
/// runtime's mailbox and resume the receptor continuation exactly once.
///
/// ### How it works
/// The nine values are the nine durability actions a memory cell
/// performs, in roughly the order a typical call site exercises them:
/// [apply], [load], [save], [resolve], [unload], [attach], [detach],
/// [close], [remove].
///
/// [of] classifies a pulse into one of these values; the dispatcher then
/// invokes the matching instruction.
///
/// ### Non-obvious
/// - **[apply] is the only synchronous action.** The other eight are
///   asynchronous (`Instruction.future` bodies); they serialize on the
///   runtime's mailbox and resume the receptor continuation once.
/// - **A drop calls the continuation never.**
enum MemoryAction {
  /// Adopt the pulse payload as the domain value.
  ///
  /// The synchronous action: projects the payload, encodes it, advances
  /// the pulse counter, marks the runtime touched, and schedules a
  /// write per the cell's policy. Emits one [MemoryPulse] of
  /// [MemoryEvent.applied].
  apply,

  /// Read the store, adopt the baseline, and hydrate the domain cell.
  load,

  /// Write the current domain value with one compare-and-swap attempt.
  save,

  /// Resolve a held conflict with [MemoryResolution].
  resolve,

  /// Flush, detach, and stop emitting; the durable record remains.
  unload,

  /// Wire the domain cell through `Cell.observe`.
  attach,

  /// Stop the upstream wiring created by `attach`.
  detach,

  /// Flush once, release an owned store, and stop emitting.
  close,

  /// Delete the durable record and clear the baseline.
  remove;

  /// The action an incoming pulse selects.
  ///
  /// The framework's receptor pipeline wraps every non-composite pulse
  /// in a step wrapper before the chain runs, so `pulse is
  /// MemoryCommand` is false inside the dispatcher. The wrapper
  /// delegates [Pulse.type], and a [MemoryCommand] reports itself as
  /// its own type tag — that is the classification seam. Everything
  /// else, including a transaction commit and a domain [MemoryPulse],
  /// selects [apply]; the adopt body drops its own echoes.
  static MemoryAction of(Pulse pulse) {
    final tag = pulse.type;
    if (tag is MemoryCommand) return tag.action;
    return MemoryAction.apply;
  }
}

/// The command pulse a public method's tear-off builds.
///
/// A [Pulse] subclass, not a [MemoryPulse]: observers must never see
/// the `Completer`. The command carries its [action], the public
/// method's [reply] channel, and the action's arguments. The dispatcher
/// reaches the command through [Pulse.type] — the framework hands
/// instructions a step wrapper whose runtime type is not this class,
/// but whose `type` getter delegates to the wrapped pulse.
///
/// ### Non-obvious
/// - **`type` returns `this`, not a string.** The framework's routing
///   reads [Pulse.type]; a command reports itself so [MemoryAction.of]
///   can classify it through the step wrapper.
/// - **The [reply] completer is the public method's return channel.**
final class MemoryCommand<T> extends PulseBase<T?> {
  /// Builds the command for [action].
  ///
  /// [reply] is the caller's return channel; [source]/[project] are the
  /// `attach` arguments; [resolution] is the `resolve` argument;
  /// [detach] is the `remove({bool detach})` flag; [ifVersion] is the
  /// `remove({MemoryVersion? ifVersion})` guard.
  MemoryCommand(
      this.action, {
    this.reply,
    this.source,
    this.project,
    this.resolution,
    this.detach = true,
    this.ifVersion,
  }) : super(payload: null);

  /// The durability action this command runs.
  final MemoryAction action;

  /// The public method's reply channel.
  final Completer<Object?>? reply;

  /// The upstream cell for [MemoryAction.attach].
  @override
  final Cell? source;

  /// The projector for [MemoryAction.attach].
  final T? Function(Pulse pulse)? project;

  /// The [MemoryResolution] for [MemoryAction.resolve].
  final MemoryResolution? resolution;

  /// Whether [MemoryAction.remove] detaches the upstream wiring.
  final bool detach;

  /// The expected version guard for [MemoryAction.remove].
  final MemoryVersion? ifVersion;

  /// Reports itself as its own type tag so [MemoryAction.of] can
  /// classify it through the step wrapper.
  @override
  dynamic get type => this;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;
}

/// The one-stage dispatcher chain a [MemoryCell] stores as its receptor.
///
/// A single `Instruction.future` stage. The dispatcher selects exactly
/// one action from the catalog and forwards the continuation it was
/// given; it always returns `null` so the framework's receptor pipeline
/// never broadcasts a second time. A synchronous action's non-null
/// result is forwarded through the same continuation; an asynchronous
/// action calls it once when its turn finishes. A drop calls it never.
///
/// When the host is a deputy, the resumed pulse is mirrored to the root
/// cell's registry first — the continuation then delivers it to the
/// deputy's own registry. Principal observers therefore hear actions
/// performed through a context-only deputy, and each registry still
/// receives exactly one callback.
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

/// The nine library-private action instructions of a [MemoryCell].
///
/// The bodies are the cell's instance action methods. Every instruction
/// resolves its host through the framework's `cell` argument — nothing
/// is captured — so a deputy or clone runs the action on its own
/// nucleus.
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
      MemoryAction.resolve: Instruction<MemoryCell<T>, Pulse, Pulse>.future(
            (pulse, {cell, user, future, token}) {
          cell!._resolveAction(pulse, future, token);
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
