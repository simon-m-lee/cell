// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The durability actions a MemoryCell routes through its receptor chain.
///
/// One instruction per action. `apply` is the synchronous adopt; the
/// other eight are asynchronous (`Instruction.future` bodies) that
/// serialize on the runtime's mailbox and resume the receptor
/// continuation exactly once.
///
/// ### How it works
/// The nine values are the nine durability actions a memory cell
/// performs, in roughly the order a typical call site exercises them:
/// [apply], [load], [save], [resolve], [unload], [attach], [detach],
/// [close], [remove].
///
/// An incoming pulse is classified into one of these values (a command
/// reports its action through `Pulse.type`; everything else selects
/// [apply]); the dispatcher then invokes the matching instruction from
/// the cell's catalog.
///
/// ### Non-obvious
/// - **[apply] is the only synchronous action.** The other eight are
///   asynchronous; they serialize on the runtime's mailbox and resume
///   the receptor continuation once.
/// - **A drop calls the continuation never.**
enum MemoryAction {
  /// Adopt the pulse payload as the domain value.
  ///
  /// The synchronous action: projects the payload, encodes it, advances
  /// the pulse counter, marks the runtime touched, and schedules a
  /// write per the cell's policy. Emits one `MemoryPulse` of
  /// `MemoryEvent.applied`.
  apply,

  /// Read the store, adopt the baseline, and hydrate the domain cell.
  load,

  /// Write the current domain value with one compare-and-swap attempt.
  save,

  /// Resolve a held conflict with `MemoryResolution`.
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
  remove,
}
