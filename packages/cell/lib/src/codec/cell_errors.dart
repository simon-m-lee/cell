// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../cell.dart';

/// A [Cell] JSON record cannot be decoded.
///
/// ### When to use
/// Catch it around `Cell.fromJson`. **Every** decoder failure is a
/// [CellDecodeError] — structural corruption, unresolvable references,
/// malformed governance shapes, and non-string map keys all funnel here;
/// `TypeError` is never leaked. [message] names the decode problem;
/// [cause] carries the underlying error when one exists; [field] names the
/// offending wire field when one is identifiable.
///
/// ### Non-obvious
/// Structural corruption (unknown `__nucleus__` version, unknown `kind`,
/// malformed `governance`) throws [CellDecodeError] in **both** strict and
/// lenient modes — lenient suppresses *reference* gaps, not fabricated
/// partial state.
final class CellDecodeError implements Exception {
  /// The decode problem, in human-readable form.
  final String message;

  /// The underlying error that caused the decode failure, when one exists.
  final Object? cause;

  /// The wire field that could not be decoded, when identifiable.
  final String? field;

  /// Creates an error carrying [message], an optional [cause], and the
  /// optional wire [field].
  const CellDecodeError(this.message, {this.cause, this.field});

  @override
  String toString() => 'CellDecodeError: $message';
}
