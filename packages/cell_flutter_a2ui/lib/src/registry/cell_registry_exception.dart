// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Thrown when a registry id has no cell bound to it.
final class CellNotFoundException implements Exception {
  /// Creates an exception for the missing [id].
  CellNotFoundException(this.id);

  /// The id that was looked up.
  final String id;

  @override
  String toString() => 'CellNotFoundException: no cell registered as "$id"';
}

/// Thrown when a registry id is already taken.
final class CellAlreadyRegisteredException implements Exception {
  /// Creates an exception for the taken [id].
  CellAlreadyRegisteredException(this.id);

  /// The id that was already bound.
  final String id;

  @override
  String toString() =>
      'CellAlreadyRegisteredException: "$id" is already registered';
}

/// Thrown when a typed registry lookup finds a cell of another type.
final class CellTypeException implements Exception {
  /// Creates an exception for [id], where [requested] was asked for but
  /// [actual] is what the registry holds.
  CellTypeException(this.id, {required this.requested, required this.actual});

  /// The id that was looked up.
  final String id;

  /// The type the caller asked for.
  final Type requested;

  /// The type the registry actually holds.
  final Type actual;

  @override
  String toString() =>
      'CellTypeException: "$id" is $actual, '
      'requested $requested';
}
