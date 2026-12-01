// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';

import 'memory_cell.dart';
import 'memory_cell_config.dart';

/// A high-level utility that links a reactive [Cell] to a persistent [MemoryStore].
///
/// This function is a convenience wrapper that combines [MemoryCell.open] and
/// [MemoryCell.attach]. it automates the process of restoring a cell's previous
/// state and establishing a pipeline for persisting future updates.
///
/// ### When to use
/// - **State Durability**: Use this to ensure an existing cell's state survives
///   application restarts or system reboots.
/// - **Bootstrap Logic**: Use this during application initialization to
///   automatically hydrate a domain cell with its last known value from storage.
/// - **Automatic Persistence**: Use this when you want every change in a
///   source cell to be written to disk or a database without manual intervention.
///
/// ### How it works
/// 1. **Initialization**: It opens a [MemoryCell] linked to the provided
///   [MemoryRecord].
/// 2. **Restoration**: During the open process, the latest record is retrieved.
///   If a value exists, the [MemoryLifecycle.hydrate] callback is invoked to
///   push that value into the [domain] cell.
/// 3. **Synchronization**: It calls [MemoryCell.attach] to listen for signals
///   produced by the [domain].
/// 4. **Projection**: Every time the [domain] accepts a signal, the
///   [MemoryLifecycle.project] function determines what data should be saved
///   to the store.
/// 5. **Error Safety**: If the attachment fails (e.g., due to configuration
///   errors), the function automatically closes the newly opened
///   [MemoryCell] to prevent memory or file handle leaks.
///
/// ### Parameters
/// - [domain]: The reactive component whose state transitions are being observed for persistence.
/// - [record]: The durable record — the stable id, the storage backend, and
///   the codec that locate and translate `T` in the store.
/// - [strategy]: The durability rules — the write policy, the conflict
///   policy, and the record's time-to-live.
/// - [lifecycle]: The source coupling — how to hydrate a restored value and
///   what to project from a pulse — plus the open-time synchronization
///   [MemoryLifecycle.mode].
/// - [infrastructure]: The system resources — the debounce scheduler, the
///   clock, and whether `close()` also closes the store.
/// - [governance]: The governance quartet — context, test rule, synapses,
///   and the signal [EphemeralPolicy].
///
/// ### Example
/// ```dart
/// // 1. Define the domain model
/// class UserProfile {
///   final String name;
///   final int age;
///
///   UserProfile({required this.name, required this.age});
/// }
///
/// // 2. Create a JSON codec for the domain model
/// final profileCodec = JsonMemoryCodec<UserProfile>.mapped(
///   toJson: (profile) => {
///     'name': profile.name,
///     'age': profile.age,
///   },
///   fromJson: (json) {
///     final data = json as Map<String, Object?>;
///     return UserProfile(
///       name: data['name'] as String,
///       age: data['age'] as int,
///     );
///   },
/// );
///
/// // 3. Setup the storage backend and the reactive domain cell
/// final store = FileMemoryStore.directory(Directory('var/profiles'));
/// final profileCell = Cell.state(UserProfile(name: 'Guest', age: 0));
///
/// // 4. Link the cell to the store using 'remember'
/// final persistence = await remember<UserProfile>(
///   profileCell,
///   record: MemoryRecord<UserProfile>(
///     id: 'current_user',
///     store: store,
///     codec: profileCodec,
///   ),
///
///   lifecycle: MemoryLifecycle<UserProfile>(
///     // Restoration logic: apply loaded data back to the domain cell
///     hydrate: (restoredValue) => profileCell.emit(restoredValue),
///
///     // Projection logic: determine what data to extract from pulses
///     project: (pulse) => pulse.payload as UserProfile?,
///   ),
///
///   // Write policy: wait for 1 second of inactivity before saving to disk
///   strategy: const MemoryStrategy(
///     write: MemoryWritePolicy(
///       debounce: Duration(seconds: 1),
///     ),
///   ),
/// );
///
/// // 5. Usage: emitting a new value now triggers automatic background saving
/// profileCell.emit(UserProfile(name: 'Alice', age: 30));
/// ```
Future<MemoryCell<T>> remember<T>(
  Cell domain, {
  required MemoryRecord<T> record,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryLifecycle<T> lifecycle = const MemoryLifecycle<Never>(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
}) async {
  final memory = await MemoryCell.open<T>(
    domain,
    record: record,
    strategy: strategy,
    lifecycle: lifecycle,
    infrastructure: infrastructure,
    governance: governance,
  );
  try {
    await memory.attach(domain, project: lifecycle.project);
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
/// every later state update is persisted per [MemoryStrategy.write].
Future<MemoryCell<T>> rememberState<T>(
  StateHandle<T> state, {
  required MemoryRecord<T> record,
  T? Function(Pulse pulse)? project,
  MemoryStrategy strategy = const MemoryStrategy(),
  MemoryInfrastructure infrastructure = const MemoryInfrastructure(),
  MemoryGovernance governance = const MemoryGovernance(),
}) =>
    remember<T>(
      state.cell,
      record: record,
      strategy: strategy,
      infrastructure: infrastructure,
      governance: governance,
      lifecycle: MemoryLifecycle<T>(
        hydrate: (value) {
          state.update(value);
          // A restore of the current value is not a transition, so
          // `update` reports false without the domain having refused.
          return true;
        },
        project: project ?? ((pulse) => pulse.payload as T?),
      ),
    );
