// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'memory_cell.dart';

/// The action an incoming pulse selects.
///
/// The framework's receptor pipeline wraps every non-composite pulse in
/// a step wrapper before the chain runs, so `pulse is MemoryCommand` is
/// false inside the dispatcher. The wrapper delegates [Pulse.type], and
/// a [MemoryCommand] reports itself as its own type tag — that is the
/// classification seam. Everything else, including a transaction commit
/// and a domain memory pulse, selects [MemoryAction.apply]; the adopt
/// body drops its own echoes.
MemoryAction _memoryActionOf(Pulse pulse) {
  final tag = pulse.type;
  if (tag is MemoryCommand) return tag.action;
  return MemoryAction.apply;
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
///   reads [Pulse.type]; a command reports itself so the dispatcher's
///   classifier can recognize it through the step wrapper.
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

  /// Reports itself as its own type tag so the dispatcher's classifier
  /// can recognize it through the step wrapper.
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
///
/// A catalog without an entry for an action is **fail-closed**: the
/// command completes with [StateError], and an ingress pulse whose
/// [MemoryAction.apply] entry is missing is dropped silently.
Instruction<MemoryCell<T>, Pulse, Pulse> _memoryDispatcherChain<T>(
    Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>> catalog,
    ) {
  final dispatcher = Instruction<MemoryCell<T>, Pulse, Pulse>.future(
        (pulse, {cell, user, future, token}) {
      final host = cell!;
      final action = _memoryActionOf(pulse);
      final chosen = catalog[action];
      if (chosen == null) {
        final tag = pulse.type;
        if (tag is MemoryCommand<T>) {
          tag.reply
              ?.completeError(StateError('$action is not in the catalog'));
        }
        return null;
      }
      void resume({required Pulse? result, required dynamic token}) {
        if (result != null) {
          final root = host._rootCell;
          if (!identical(host, root)) {
            // The continuation owns the deputy's broadcast; the mirror
            // owns the principal's. Not the S5 double delivery.
            root._nucleus.synapses.call(result);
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

/// The nine default action instructions of a [MemoryCell].
///
/// One named, documented, subclassable capability per [MemoryAction].
/// The default bodies are the cell's instance action methods. Every
/// instruction resolves its host through the framework's `cell`
/// argument — nothing is captured — so a deputy or clone runs the
/// action on its own nucleus. [MemoryCell.open] merges
/// [MemoryInfrastructure.customCatalog] overrides over this catalog.
Map<MemoryAction, Instruction<MemoryCell<T>, Pulse, Pulse>> _memoryCatalog<T>() =>
    {
      MemoryAction.apply: ApplyInstruction<T>(),
      MemoryAction.load: LoadInstruction<T>(),
      MemoryAction.save: SaveInstruction<T>(),
      MemoryAction.resolve: ResolveInstruction<T>(),
      MemoryAction.unload: UnloadInstruction<T>(),
      MemoryAction.attach: AttachInstruction<T>(),
      MemoryAction.detach: DetachInstruction<T>(),
      MemoryAction.close: CloseInstruction<T>(),
      MemoryAction.remove: RemoveInstruction<T>(),
    };
