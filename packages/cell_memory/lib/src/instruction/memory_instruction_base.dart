// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The subclassable base of the nine durability instructions.
///
/// Each capability ([ApplyInstruction], [SaveInstruction], …) extends
/// this base, which carries the [Instruction] plumbing — `call` and the
/// `+` chaining operator — and dispatches every incoming pulse to the
/// virtual [handle] method. Extending a concrete instruction and
/// overriding [handle] (or one of its turn methods) replaces or
/// interposes on that action without touching the rest of the catalog.
///
/// ### How it works
/// The constructor wraps one `Instruction.future` body built for the
/// `MemoryCell<T>` host; the body calls [handle] on the concrete
/// instance. A synchronous capability (apply) returns its emitted pulse
/// from [handle]; the asynchronous capabilities return `null` after
/// arranging a mailbox turn and resume the continuation when the turn
/// completes.
///
/// ### Non-obvious
/// - **Custom instructions stay behind the governance gate.** The
///   cell's [TestCell] vets the command before the catalog runs, so an
///   overriding instruction cannot bypass `deputy` narrowing.
/// - **The instruction is stateless and host-resolved.** Nothing is
///   captured: the cell arrives through the framework's `cell`
///   argument, so deputies and clones run the action on their own
///   nucleus.
class MemoryInstructionBase<T>
    implements Instruction<MemoryCell<T>, Pulse, Pulse> {
  /// Creates the base and wires [handle] as this instruction's body.
  MemoryInstructionBase() {
    _body = Instruction<MemoryCell<T>, Pulse, Pulse>.future(
      (pulse, {cell, user, future, token}) =>
          handle(pulse, cell: cell, user: user, future: future, token: token),
    );
  }

  late final Instruction<MemoryCell<T>, Pulse, Pulse> _body;

  /// Runs this capability's action for [pulse] on [cell].
  ///
  /// This is the replacement seam: override it to own the action
  /// entirely, or call `super.handle` to interpose around the default.
  /// Return the emitted pulse to propagate synchronously (the apply
  /// capability), or `null` after arranging an asynchronous
  /// continuation.
  Pulse? handle(
    Pulse pulse, {
    MemoryCell<T>? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) =>
      null;

  @override
  Pulse? call(
    Pulse pulse, {
    MemoryCell<T>? cell,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) =>
      _body.call(pulse, cell: cell, future: future, token: token);

  @override
  Instruction<MemoryCell<T>, Pulse, Pulse> operator +(
          covariant Instruction other) =>
      _body + other;
}
