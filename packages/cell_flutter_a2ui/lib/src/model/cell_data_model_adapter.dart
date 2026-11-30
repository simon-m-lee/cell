// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart';
import 'package:cell_tissue/cell_tissue.dart';

import '../registry/cell_registry.dart';
import 'cell_model_binding.dart';
import 'cell_model_direction.dart';
import 'cell_model_sync_error.dart';

/// A value that cannot be projected into the A2UI data model.
class _UnprojectableValue implements Exception {
  /// Creates an error describing the offending [value].
  _UnprojectableValue(Object value)
    : message = 'value of type ${value.runtimeType} is not JSON-encodable';

  /// What went wrong.
  final String message;

  @override
  String toString() => message;
}

/// Explicit, opt-in projection between registry cells and an A2UI data
/// model.
///
/// The adapter is the only writer of the model: component builders never
/// touch [DataModel], and nothing is projected that is not in the
/// [bindings] list fixed at construction. [start] subscribes and pushes
/// once so the model matches the cells; [push] and [pull] are one-shot
/// copies in each direction. Two-way bindings are legal for scalar cells
/// only, and every write carries a loop guard so one user change produces
/// exactly one write in the other store.
final class CellDataModelAdapter {
  /// Creates an adapter copying [bindings] between [registry] and [model].
  ///
  /// Pointers are validated here; cell ids and two-way legality are
  /// validated in [start], fail-fast as configuration errors. [onError]
  /// receives every [CellModelSyncError]; sync errors never enter the
  /// cell graph.
  CellDataModelAdapter({
    required CellRegistry registry,
    required DataModel model,
    required List<CellModelBinding> bindings,
    void Function(CellModelSyncError error)? onError,
  }) : _registry = registry,
       _model = model,
       _bindings = List<CellModelBinding>.of(bindings),
       _onError = onError {
    for (final CellModelBinding binding in _bindings) {
      if (!binding.path.startsWith('/')) {
        throw ArgumentError.value(
          binding.path,
          'path',
          'must be a JSON Pointer starting with "/"',
        );
      }
    }
  }

  final CellRegistry _registry;
  final DataModel _model;
  final List<CellModelBinding> _bindings;
  final void Function(CellModelSyncError error)? _onError;

  final Map<String, Cell> _cells = {};
  final Map<String, EgressHandle<Pulse<Object?>>> _observers = {};
  final Map<String, DataSubscription<Object?>> _subscriptions = {};
  final Map<String, CellModelSyncError> _errors = {};
  final Map<String, bool> _writing = {};
  bool _started = false;
  bool _disposed = false;

  static String _keyOf(CellModelBinding binding) =>
      '${binding.cellId}@${binding.path}';

  static bool _isScalar(Object? value) =>
      value == null || value is bool || value is num || value is String;

  /// The last error per binding. Empty after a later success on that
  /// binding.
  List<CellModelSyncError> get errors =>
      List<CellModelSyncError>.unmodifiable(_errors.values);

  /// One-shot cell → model for every `cellToModel` and `both` binding.
  void push() {
    _checkUsable();
    for (final CellModelBinding binding in _bindings) {
      if (binding.direction == CellModelDirection.cellToModel ||
          binding.direction == CellModelDirection.both) {
        _pushBinding(binding);
      }
    }
  }

  /// One-shot model → cell for every `modelToCell` and `both` binding.
  void pull() {
    _checkUsable();
    for (final CellModelBinding binding in _bindings) {
      if (binding.direction == CellModelDirection.modelToCell ||
          binding.direction == CellModelDirection.both) {
        _pullBinding(binding);
      }
    }
  }

  /// Subscribes both directions and pushes once so the model matches the
  /// cells at start.
  ///
  /// Throws [StateError] when called twice, and [ArgumentError] for an
  /// unknown cell id or an illegal two-way binding.
  void start() {
    if (_started) {
      throw StateError('CellDataModelAdapter.start() called twice');
    }
    if (_disposed) {
      throw StateError('CellDataModelAdapter.start() after dispose');
    }
    _started = true;

    // Configuration validation, fail-fast.
    for (final CellModelBinding binding in _bindings) {
      final Cell cell = _resolveCell(binding);
      if (binding.direction != CellModelDirection.cellToModel &&
          !_isTwoWayScalar(cell)) {
        throw ArgumentError.value(
          binding.cellId,
          'cellId',
          'a ${binding.direction.name} binding requires a scalar ValueCell '
              '(Null, bool, num, or String); lists, maps, tissues, and '
              'ingress cells are cellToModel only',
        );
      }
    }

    for (final CellModelBinding binding in _bindings) {
      final String key = _keyOf(binding);
      if (binding.direction == CellModelDirection.cellToModel ||
          binding.direction == CellModelDirection.both) {
        final Cell cell = _cells[binding.cellId]!;
        _observers[key] = Cell.observe<Pulse<Object?>>(
          source: cell,
          effect: (Pulse<Object?> pulse) {
            if (_writing[key] ?? false) {
              return;
            }
            _pushBinding(binding);
          },
        );
      }
      if (binding.direction == CellModelDirection.modelToCell ||
          binding.direction == CellModelDirection.both) {
        _subscriptions[key] = _model.subscribe<Object?>(binding.path, (
          Object? value,
        ) {
          if (_writing[key] ?? false) {
            return;
          }
          _pullBinding(binding);
        });
      }
    }

    push();
  }

  /// Drops listeners. Does not dispose cells or the data model.
  ///
  /// Idempotent.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final EgressHandle<Pulse<Object?>> observer in _observers.values) {
      observer.stop();
    }
    for (final DataSubscription<Object?> subscription
        in _subscriptions.values) {
      subscription.unsubscribe();
    }
    _observers.clear();
    _subscriptions.clear();
  }

  void _checkUsable() {
    if (_disposed) {
      throw StateError('CellDataModelAdapter used after dispose');
    }
  }

  Cell _resolveCell(CellModelBinding binding) {
    final Cell? existing = _cells[binding.cellId];
    if (existing != null) {
      return existing;
    }
    final Cell? cell = _registry.tryCell(binding.cellId);
    if (cell == null) {
      throw ArgumentError.value(
        binding.cellId,
        'cellId',
        'not registered; adapter bindings must name registered cells',
      );
    }
    return _cells[binding.cellId] = cell;
  }

  static bool _isTwoWayScalar(Cell cell) =>
      cell is ValueCell<Object?> && _isScalar(cell.value);

  static Object? _jsonify(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    if (value is List) {
      return <Object?>[for (final Object? element in value) _jsonify(element)];
    }
    if (value is Map) {
      if (value.keys.every((Object? key) => key is String)) {
        return <String, Object?>{
          for (final MapEntry<Object?, Object?> entry in value.entries)
            entry.key as String: _jsonify(entry.value),
        };
      }
      throw _UnprojectableValue(value);
    }
    throw _UnprojectableValue(value);
  }

  Object? _readProjectable(Cell cell) {
    if (cell is ValueCell<Object?>) {
      return _jsonify(cell.value);
    }
    if (cell is TissueList<Object?>) {
      return _jsonify(<Object?>[for (final Object? element in cell) element]);
    }
    throw _UnprojectableValue(cell);
  }

  void _pushBinding(CellModelBinding binding) {
    final String key = _keyOf(binding);
    final Cell cell = _resolveCell(binding);
    final Object? value;
    try {
      value = _readProjectable(cell);
    } on _UnprojectableValue catch (error) {
      _recordError(binding, error.message);
      return;
    }
    _writing[key] = true;
    try {
      _model.set(binding.path, value);
    } finally {
      _writing[key] = false;
    }
    _errors.remove(key);
  }

  void _pullBinding(CellModelBinding binding) {
    final String key = _keyOf(binding);
    final Cell cell = _resolveCell(binding);
    final Object? value = _model.get(binding.path);
    if (!_isScalar(value)) {
      _recordError(
        binding,
        'model value at ${binding.path} is not a scalar (${value.runtimeType})',
      );
      return;
    }
    _writing[key] = true;
    try {
      (cell as ValueCell<Object?>).value = value;
    } finally {
      _writing[key] = false;
    }
    _errors.remove(key);
  }

  void _recordError(CellModelBinding binding, String message) {
    final CellModelSyncError error = CellModelSyncError(
      cellId: binding.cellId,
      path: binding.path,
      message: message,
    );
    _errors[_keyOf(binding)] = error;
    _onError?.call(error);
  }
}
