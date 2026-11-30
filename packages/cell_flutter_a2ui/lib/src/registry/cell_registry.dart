// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';

import 'cell_registry_exception.dart';

/// A name → Cell map shared by A2UI component builders.
///
/// The registry does not own the cells. [dispose] forgets the names;
/// it does not dispose the cells.
///
/// `cell` 3.1.0 ships a non-generic [Cell] interface and a generic
/// [ValueCell] subtype, so typed lookup is [cell], an untyped strict
/// lookup is [anyCell], and an untyped null-or-cell lookup is [tryCell].
/// Type checks use Dart's reified `is ValueCell<T>` (verified in the
/// Phase 0 spike), not a stored type map.
final class CellRegistry {
  static final RegExp _whitespace = RegExp(r'\s');

  final Map<String, Cell> _cells = {};

  /// Creates an empty registry.
  CellRegistry();

  /// Binds [id] to [cell].
  ///
  /// [id] must be non-empty and must not contain whitespace.
  /// Throws [CellAlreadyRegisteredException] if [id] is taken,
  /// unless [replace] is true.
  void register(String id, Cell cell, {bool replace = false}) {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'id must be non-empty');
    }
    if (id.contains(_whitespace)) {
      throw ArgumentError.value(id, 'id', 'id must not contain whitespace');
    }
    if (!replace && _cells.containsKey(id)) {
      throw CellAlreadyRegisteredException(id);
    }
    _cells[id] = cell;
  }

  /// Removes [id]. Returns the cell, or null if it was absent.
  Cell? unregister(String id) => _cells.remove(id);

  /// Looks up the stateful [ValueCell] bound to [id].
  ///
  /// Throws [CellNotFoundException] if [id] is absent.
  /// Throws [CellTypeException] if the cell is not a [ValueCell<T>].
  ValueCell<T> cell<T>(String id) {
    final Cell? found = _cells[id];
    if (found == null) {
      throw CellNotFoundException(id);
    }
    if (found is! ValueCell<T>) {
      throw CellTypeException(id, requested: T, actual: found.runtimeType);
    }
    return found;
  }

  /// Looks up the cell bound to [id] without a type check.
  ///
  /// Throws [CellNotFoundException] if [id] is absent. Use this for
  /// ingress cells and other non-[ValueCell] nodes.
  Cell anyCell(String id) {
    final Cell? found = _cells[id];
    if (found == null) {
      throw CellNotFoundException(id);
    }
    return found;
  }

  /// Returns the cell bound to [id], or null if it is absent.
  ///
  /// Does not check any type parameter.
  Cell? tryCell(String id) => _cells[id];

  /// Emits [payload] as a `Pulse<String>` into the cell bound to [id].
  ///
  /// The cell must be an ingress created with `Cell.ingress` (or another
  /// non-[ValueCell] node that accepts string pulses). A stateful
  /// [ValueCell] is not an ingress and throws [CellTypeException]; a
  /// missing id throws [CellNotFoundException].
  ///
  /// This is the only string-ingress path on the registry: cell 3.1.0's
  /// base [Cell] interface has no public `emit`, so the registry drives
  /// the [CellBase.apply] command gateway with a command that returns the
  /// pulse, which the cell's receptor routes to its observers.
  void emitString(String id, String payload) {
    final Cell cell = anyCell(id);
    if (cell is! CellBase) {
      throw CellTypeException(
        id,
        requested: CellBase,
        actual: cell.runtimeType,
      );
    }
    if (cell is ValueCell<Object?>) {
      throw CellTypeException(
        id,
        requested: OpenCell,
        actual: cell.runtimeType,
      );
    }
    final FutureOr<ApplyOutcome<Object?>> result = cell.apply<Object?>(
      ApplyCommandRunner(cell, () => Pulse<String>(payload)).build(),
    );
    if (result is Future<ApplyOutcome<Object?>>) {
      unawaited(result);
    }
  }

  /// Whether [id] is bound.
  bool contains(String id) => _cells.containsKey(id);

  /// Snapshot of the bound ids.
  ///
  /// Mutation of the registry does not mutate an iterable already
  /// returned.
  Iterable<String> get ids => List<String>.of(_cells.keys);

  /// The number of bound ids.
  int get length => _cells.length;

  /// Whether no id is bound.
  bool get isEmpty => _cells.isEmpty;

  /// Drops every name. Does not dispose cells.
  ///
  /// Idempotent: after [dispose] the registry is empty but still
  /// usable, and further [register] calls work.
  void dispose() {
    _cells.clear();
  }
}
