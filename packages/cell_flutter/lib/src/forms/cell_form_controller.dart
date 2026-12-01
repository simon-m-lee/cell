// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';

/// The outcome of one [CellFormController.submit] call.
enum CellFormSubmitStatus {
  /// [CellFormController.onValid] ran (or the form was already valid).
  success,

  /// The form failed validation; [CellFormSubmitResult.fieldErrors]
  /// carries the per-field messages.
  invalid,
}

/// The typed result of [CellFormController.submit].
///
/// [CellFormController.submit] never throws for validation failures: it
/// returns this result instead, so callers branch on
/// [CellFormSubmitResult.isSuccess] and read [fieldErrors] for display.
class CellFormSubmitResult {
  const CellFormSubmitResult._(this.status, this.fieldErrors);

  /// Whether [CellFormSubmitStatus.success] was reached.
  final CellFormSubmitStatus status;

  /// field name → validation message. Empty on success.
  final Map<String, String> fieldErrors;

  /// True when the submission gate passed and `onValid` ran.
  bool get isSuccess => status == CellFormSubmitStatus.success;
}

class _FieldBinding {
  _FieldBinding(
    this.cell, {
    this.validator,
    this.asyncValidator,
    required this.errorChannel,
  });

  final ValueCell<Object?> cell;

  /// Mutable: `aggregate` merges re-registrations instead of clobbering
  /// (a widget-side registration must not erase caller validators).
  String? Function(Object? value)? validator;
  Future<String?> Function(Object? value)? asyncValidator;

  /// Emits `type: 'error'` pulses carrying the message when invalid and
  /// data pulses (`null`) when valid — the RFC-001 unified taxonomy.
  final IngressHandle<String?> errorChannel;

  String? currentError;
  int generation = 0;
}

/// Aggregates several [ValueCell]s into one form: validation pipeline,
/// dirty tracking, and a submission gate.
///
/// [CellFormController] is the **Form-Field Federation Controller**
/// (RFC-004): the multi-cell layer under [CellFormField] and
/// [CellTextField]. It is a plain Dart class with **no Flutter import** —
/// it operates purely on core `ValueCell`s, per ARCHITECTURE §12 rule 1
/// ("the graph decides, the widget renders"), and it **federates**
/// Flutter's `Form` / `FormField`, never replacing them.
///
/// ### How it works
/// 1. [aggregate] registers a field [cell] under a [name] with optional
///    sync `validator` and async `asyncValidator`.
/// 2. Every field pulse re-runs that field's pipeline: sync validator
///    first; async validator only when the sync stage passes. Async runs
///    are tagged with a generation counter — when a new value (or a new
///    [validate]) arrives while a future is in flight, the stale result is
///    discarded.
/// 3. Failures emit `Pulse<Object?>(type: 'error', payload: message)` on
///    the field's error cell ([errorCellOf]); passes emit a `null` data
///    pulse. [CellAsyncBuilder] can therefore render them uniformly with
///    the rest of the 2.0 error taxonomy.
/// 4. [isValid] is a `ValueCell<bool>`; [dirtyFields] is a
///    `ValueCell<Set<String>>` tracking changes since
///    [aggregate] / [reset] / the last successful [submit].
/// 5. [submit] runs the full pipeline and either calls [submit]`onValid`
///    (success) or returns [CellFormSubmitStatus.invalid] with per-field
///    messages (never throws).
///
/// ### Example
/// ```dart
/// final form = CellFormController()
///   ..aggregate('name', name.cell,
///       validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null)
///   ..aggregate('username', username.cell,
///       asyncValidator: (v) => api.usernameAvailable(v ?? ''));
///
/// final result = await form.submit(onValid: save);
/// if (!result.isSuccess) print(result.fieldErrors);
/// ```
///
/// ### See Also:
/// - [CellFormField] — the widget binding (optional `controller:` /
///   `name:` parameters).
/// - [CellTextField] / [cellEditingController] — the text-binding
///   primitives this controller composes with.
/// - RFC-004 (`doc/rfc/RFC-004.md`) — the normative API contract.
class CellFormController {
  CellFormController();

  final Map<String, _FieldBinding> _fields = {};
  final Map<String, EgressHandle<Pulse<Object?>>> _observations = {};
  final Map<String, Object?> _baseline = {};

  final _values = Cell.state<Map<String, Object?>>(initial: const {});
  final _dirty = Cell.state<Set<String>>(initial: const {});
  final _valid = Cell.state<bool>(initial: true);

  bool _disposed = false;

  /// Registers a field cell under [name].
  ///
  /// Re-registration is **merging**, not clobbering: an existing binding
  /// keeps its validators unless this call passes new ones, and keeps its
  /// error channel (so existing subscribers stay attached). Passing a new
  /// [cell] rebinds the observation.
  ///
  /// ### Parameters:
  /// * [name]: **The Field Key.** Used by [values], [errorCellOf],
  ///   [dirtyFields], and [CellFormSubmitResult.fieldErrors].
  /// * [cell]: **The Field State.** Any `ValueCell`; its value is copied
  ///   into [values] and observed for validation/dirtiness.
  /// * [validator]: **Sync Validator.** `null` result = valid; a string
  ///   = the error message. Runs before the async stage.
  /// * [asyncValidator]: **Async Validator.** `Future<String?>` — `null`
  ///   = valid. Runs only when the sync stage passed; stale results are
  ///   discarded when the field changes mid-flight.
  void aggregate<T>(
    String name,
    ValueCell<T> cell, {
    String? Function(T? value)? validator,
    Future<String?> Function(T? value)? asyncValidator,
  }) {
    if (_disposed) {
      throw StateError('CellFormController: aggregate called after dispose.');
    }
    final existing = _fields[name];
    final typedValidator = validator == null
        ? existing?.validator
        : (Object? v) => validator(v as T?);
    final typedAsyncValidator = asyncValidator == null
        ? existing?.asyncValidator
        : (Object? v) => asyncValidator(v as T?);
    if (existing != null && identical(existing.cell, cell)) {
      existing.validator = typedValidator;
      existing.asyncValidator = typedAsyncValidator;
    } else {
      _observations.remove(name)?.stop();
      final binding = _FieldBinding(
        cell,
        validator: typedValidator,
        asyncValidator: typedAsyncValidator,
        errorChannel: existing?.errorChannel ?? Cell.ingress<String?>(),
      );
      _fields[name] = binding;
      _observations[name] = Cell.observe<Pulse<Object?>>(
        source: cell,
        effect: (_) => _onFieldChanged(name),
        initiallyStarted: true,
      );
    }
    _baseline[name] = cell.value;
    _values.update({...?_values.cell.value, name: cell.value});
    _recomputeDirty();
    // Revalidate the whole form so `isValid` reflects the new binding.
    unawaited(validate());
  }

  /// Aggregated snapshot of all field values, keyed by field name.
  ValueCell<Map<String, Object?>> get values => _values.cell;

  /// The per-field error channel.
  ///
  /// Emits `Pulse<Object?>(type: 'error', payload: message)` when [name]
  /// is invalid and a data pulse (`null`) when it is valid — the unified
  /// 2.0 error taxonomy (RFC-001), so `CellAsyncBuilder<String?>`
  /// renders it like any other async failure.
  Cell errorCellOf(String name) {
    final binding = _fields[name];
    if (binding == null) {
      throw StateError('CellFormController: no field registered at "$name".');
    }
    return binding.errorChannel.cell;
  }

  /// Fields whose value changed since [aggregate] / [reset] / the last
  /// successful [submit].
  ValueCell<Set<String>> get dirtyFields => _dirty.cell;

  /// True when no field has a sync or settled async validation error.
  ValueCell<bool> get isValid => _valid.cell;

  /// Runs the full validation pipeline.
  ///
  /// Sync validators run in registration order; fields whose sync stage
  /// passed then run their async validator concurrently. Each async run
  /// captures its generation; a newer [validate] (or field change) makes
  /// the stale result a no-op. Field error cells emit on every stage
  /// transition.
  Future<void> validate() async {
    if (_disposed) return;
    final pending = <Future<void>>[];
    // Snapshot: registration chains call `..aggregate(...)` repeatedly;
    // a validation started by the first call must not observe the map
    // being mutated by the next call.
    for (final entry in _fields.entries.toList()) {
      final name = entry.key;
      final binding = entry.value;
      binding.generation++;
      final generation = binding.generation;
      final value = binding.cell.value;

      final sync = binding.validator?.call(value);
      if (sync != null) {
        await _setError(name, binding, sync);
        continue;
      }
      await _setError(name, binding, null);
      final asyncValidator = binding.asyncValidator;
      if (asyncValidator != null) {
        pending.add(() async {
          final message = await asyncValidator(value);
          if (binding.generation != generation) return; // stale
          await _setError(name, binding, message);
        }());
      }
    }
    if (pending.isNotEmpty) {
      await Future.wait(pending);
    }
    _recomputeValid();
  }

  /// Submission gate. Never throws for validation failures.
  ///
  /// Runs [validate]; when the form is invalid, returns
  /// [CellFormSubmitStatus.invalid] with per-field messages and does
  /// **not** call [submit]`onValid`. On success it awaits `onValid` (if
  /// provided), clears the dirty flags, and returns success.
  Future<CellFormSubmitResult> submit({
    Future<void> Function()? onValid,
  }) async {
    if (_disposed) {
      throw StateError('CellFormController: submit called after dispose.');
    }
    await validate();
    if (_valid.cell.value != true) {
      final errors = <String, String>{};
      for (final entry in _fields.entries) {
        final message = entry.value.currentError;
        if (message != null) errors[entry.key] = message;
      }
      return CellFormSubmitResult._(CellFormSubmitStatus.invalid, errors);
    }
    await onValid?.call();
    _markClean();
    return const CellFormSubmitResult._(CellFormSubmitStatus.success, {});
  }

  /// Clears dirty flags and re-runs validation against current values.
  void reset() {
    if (_disposed) return;
    _markClean();
    validate();
  }

  /// Releases every observation link. Idempotent.
  ///
  /// The registered field cells are **not** disposed — the controller
  /// only observes them (same ownership rule as `CellTestHarness`).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final observation in _observations.values) {
      observation.stop();
    }
    _observations.clear();
    _fields.clear();
  }

  void _onFieldChanged(String name) {
    if (_disposed) return;
    final binding = _fields[name];
    if (binding == null) return;
    final value = binding.cell.value;
    _values.update({...?_values.cell.value, name: value});
    _recomputeDirty();
    // Revalidate just this field (generation-tagged); the whole-form
    // `isValid` is recomputed when the stages settle.
    unawaited(_validateField(name, binding));
  }

  Future<void> _validateField(String name, _FieldBinding binding) async {
    binding.generation++;
    final generation = binding.generation;
    final value = binding.cell.value;

    final sync = binding.validator?.call(value);
    if (sync != null) {
      await _setError(name, binding, sync);
      return;
    }
    await _setError(name, binding, null);
    final asyncValidator = binding.asyncValidator;
    if (asyncValidator != null) {
      final message = await asyncValidator(value);
      if (binding.generation != generation) return; // stale
      await _setError(name, binding, message);
    }
    _recomputeValid();
  }

  Future<void> _setError(
    String name,
    _FieldBinding binding,
    String? message,
  ) async {
    binding.currentError = message;
    if (message == null) {
      binding.errorChannel.emit(null);
    } else {
      await binding.errorChannel.ingest(Pulse<String?>(message, type: 'error'));
    }
    _recomputeValid();
  }

  void _recomputeValid() {
    final valid =
        !_fields.values.any((binding) => binding.currentError != null);
    _valid.update(valid);
  }

  void _recomputeDirty() {
    final dirty = <String>{};
    for (final entry in _fields.entries) {
      if (entry.value.cell.value != _baseline[entry.key]) {
        dirty.add(entry.key);
      }
    }
    _dirty.update(dirty);
  }

  void _markClean() {
    for (final entry in _fields.entries) {
      _baseline[entry.key] = entry.value.cell.value;
    }
    _dirty.update(const {});
  }
}
