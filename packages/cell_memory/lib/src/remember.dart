// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';

import 'clock.dart';
import 'codec.dart';
import 'memory_cell.dart';
import 'memory_snapshot.dart';
import 'policy.dart';
import 'scheduler.dart';
import 'store.dart';

/// Opens a memory cell for [domain], restores it, and attaches it.
///
/// Sugar for `MemoryCell.open` + [MemoryCell.attach]. The open restores
/// the stored record and hydrates the domain through the cell's
/// `hydrate`; the attach then follows every accepted domain pulse
/// through [project].
///
/// If [MemoryCell.attach] throws, the opened cell is closed (releasing
/// an owned store) before the error propagates, so a failed [remember]
/// leaks nothing.
///
/// ### Parameters
/// - [domain]: the upstream cell whose values are persisted.
/// - [hydrate]: pushes a restored value back into [domain]; required
///   for the adopt/merge conflict policies. For a `Cell.state` use
///   [rememberState], which supplies `state.update`.
/// - [project]: maps an accepted domain pulse to the value to store;
///   defaults to the pulse payload; returning `null` suppresses the
///   pulse.
/// - [onConflict]: the conflict policy ([MemoryConflictPolicy]).
/// - [ttl]: the expiry of every committed row.
/// - [ownsStore]: when `true`, closing the returned cell closes the
///   store.
Future<MemoryCell<T>> remember<T>(
  Cell domain, {
  required String id,
  required MemoryStore store,
  required MemoryCodec<T> codec,
  FutureOr<bool> Function(T value)? hydrate,
  T? Function(Pulse pulse)? project,
  Context context = Context.system,
  MemoryWritePolicy policy = const MemoryWritePolicy(),
  MemoryConflictPolicy onConflict = const MemoryConflictPolicy.adopt(),
  Duration? ttl,
  bool ownsStore = false,
  MemoryScheduler? scheduler,
  MemoryClock? clock,
  TestCell testRule = TestCell.allowAll,
}) async {
  final memory = await MemoryCell.open<T>(
    domain,
    id: id,
    store: store,
    codec: codec,
    hydrate: hydrate,
    project: project,
    context: context,
    policy: policy,
    onConflict: onConflict,
    ttl: ttl,
    ownsStore: ownsStore,
    scheduler: scheduler,
    clock: clock,
    testRule: testRule,
  );
  try {
    await memory.attach(domain, project: project);
  } catch (_) {
    await memory.close();
    rethrow;
  }
  return memory;
}

/// Opens a memory cell around a `Cell.state` and wires it in both
/// directions.
///
/// The state handle is the domain: its `value` is the read, its
/// `update` is the hydrate, and every accepted state pulse projects to
/// its payload. Loading restores the stored value into the state;
/// every later state update is persisted per [policy].
Future<MemoryCell<T>> rememberState<T>(
  StateHandle<T> state, {
  required String id,
  required MemoryStore store,
  required MemoryCodec<T> codec,
  T? Function(Pulse pulse)? project,
  Context context = Context.system,
  MemoryWritePolicy policy = const MemoryWritePolicy(),
  MemoryConflictPolicy onConflict = const MemoryConflictPolicy.adopt(),
  Duration? ttl,
  bool ownsStore = false,
  MemoryScheduler? scheduler,
  MemoryClock? clock,
  TestCell testRule = TestCell.allowAll,
}) =>
    remember<T>(
      state.cell,
      id: id,
      store: store,
      codec: codec,
      hydrate: (value) {
        state.update(value);
        // A restore of the current value is not a transition, so
        // `update` reports false without the domain having refused.
        return true;
      },
      project: project ?? ((pulse) => pulse.payload as T?),
      context: context,
      policy: policy,
      onConflict: onConflict,
      ttl: ttl,
      ownsStore: ownsStore,
      scheduler: scheduler,
      clock: clock,
      testRule: testRule,
    );
