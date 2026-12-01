// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../memory_cell.dart';

/// The [MemoryAction.apply] capability: synchronous state adoption.
///
/// ### When to use
/// - **Standard Adoption**: the default handler — every non-command
///   pulse (a domain update, a transaction commit) lands here.
/// - **Interposition**: subclass and override [handle] to observe, veto,
///   or transform application pulses before or instead of the standard
///   adoption.
/// - **Replacement**: override [adopt] to own the projection, encoding,
///   and scheduling contract of every accepted pulse.
///
/// ### How it works
/// [handle] projects the pulse payload through the cell's configured
/// projector and calls [adopt], which encodes the value, advances the
/// pulse counter, marks the runtime touched, schedules a write per the
/// cell's policy, and returns the emitted pulse. It is the only
/// synchronous instruction in the catalog.
///
/// ### Non-obvious
/// - **Echoes are suppressed inside [adopt]**: a pulse whose source is
///   the cell itself is dropped, and so are removed/unloaded echoes.
/// - **The attach observer routes through this capability** — a custom
///   [ApplyInstruction] also governs what an attached domain pulse
///   adopts.
class ApplyInstruction<T> extends MemoryInstructionBase<T> {
  /// Creates the default apply instruction.
  ApplyInstruction();

  @override
  Pulse? handle(
    Pulse pulse, {
    MemoryCell<T>? cell,
    dynamic user,
    void Function({required Pulse? result, required dynamic token})? future,
    dynamic token,
  }) =>
      adopt(
        cell!,
        pulse,
        cell._nucleus.slots.project ?? cell._defaultProject,
      );

  /// Projects [pulse], encodes the projected value, and — when
  /// accepted — advances the pulse counter, marks the runtime touched,
  /// and schedules a write. Returns the emitted [MemoryPulse], or null
  /// on rejection or echo.
  ///
  /// Echoes are suppressed in two ways: a pulse identical to the last
  /// emission, and any memory pulse whose [Pulse.source] is the cell.
  /// Once `unload` or `close` has been called, ingress latches: the
  /// pulse is dropped before projection or encoding, without an
  /// `errors` report — a rejected pulse is not a failure.
  MemoryPulse<T>? adopt(
    MemoryCell<T> cell,
    Pulse pulse,
    T? Function(Pulse pulse) project,
  ) {
    final runtime = cell._nucleus.runtime;
    if (runtime.closed || runtime.closing) return null;
    final type = pulse.type;
    if (type is MemoryEvent) {
      if (identical(pulse.source, cell)) return null;
      if (type == MemoryEvent.removed || type == MemoryEvent.unloaded) {
        return null;
      }
    }
    final T? next;
    try {
      next = project(pulse);
    } on MemoryCorrupt catch (e) {
      cell._reportError(e);
      return null;
    } catch (e) {
      cell._reportError(
          MemoryCorrupt('incoming pulse cannot be retained as $T: $e'));
      return null;
    }
    if (next == null && !cell._nucleus.slots.codec.acceptsNull) {
      cell._reportError(MemoryNotSerializable(
          'null is not serializable by ${cell._nucleus.slots.codec.name}'));
      return null;
    }
    // Encode before committing: a non-serializable value must be
    // rejected without advancing the counter, and the failure belongs
    // on `errors`, not in the framework's delivery path.
    final Object? encoded;
    try {
      encoded = cell._encodeValue(next);
      cell._payloadKey(encoded);
    } on MemoryNotSerializable catch (e) {
      cell._reportError(e);
      return null;
    } catch (e) {
      cell._reportError(
          MemoryCorrupt('incoming value cannot be encoded as $T: $e'));
      return null;
    }
    runtime.pulseCounter++;
    runtime.touched = true;
    final emitted = memoryApplied<T>(
      source: cell,
      value: next,
      revision: runtime.revision,
    );
    runtime.lastEmitted = emitted;
    cell._scheduleWrite();
    return emitted;
  }
}
