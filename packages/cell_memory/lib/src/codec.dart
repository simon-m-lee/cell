// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';

import 'store.dart';

/// An exception thrown when a value cannot be serialized into a JSON-compatible
/// format.
///
/// This exception ensures that non-serializable objects—such as closures,
/// live cell instances, or database connections—are caught before they are
/// passed to a [MemoryStore]. This prevents storage backends from writing
/// corrupted or useless data (like the string `"Instance of '...'"`).
///
/// ### When to use
/// - **Validation**: Throw this inside [MemoryCodec.encode] if the input
///   cannot be safely represented in the target storage format.
/// - **Pre-flight Checks**: Use this to stop the storage pipeline before
///   any I/O operations are initiated.
final class MemoryNotSerializable implements Exception {
  /// Creates a serialization refusal with a descriptive message.
  const MemoryNotSerializable(this.message);

  /// The reason why the value cannot be serialized.
  final String message;

  @override
  String toString() => 'MemoryNotSerializable: $message';
}

/// A translation layer that converts application types to and from the
/// JSON-compatible formats stored in a `MemoryEnvelope`.
///
/// This interface decouples the high-level types used by a `Cell` from
/// the low-level representation required by storage backends.
///
/// ### When to use
/// - **Custom Types**: Implement this when a cell's state uses complex
///   classes that need custom serialization logic.
/// - **Backend Abstraction**: Use this to ensure that all backends
///   (files, databases, memory) see the same data shape regardless of
///   the original object's structure.
///
/// ### How it works
/// 1. **Encoding**: [encode] transforms a type [T] into a plain JSON
///    structure (null, bool, num, String, List, or Map).
/// 2. **Decoding**: [decode] reconstructs [T] from the stored payload.
/// 3. **Error Handling**: The codec is responsible for throwing
///    [MemoryNotSerializable] during encoding and [MemoryCorrupt] during
///    decoding if data integrity is compromised.
abstract interface class MemoryCodec<T> {
  /// The unique name of the codec (e.g., `json`).
  ///
  /// This name is recorded in the `MemoryEnvelope` metadata to ensure the
  /// correct codec is used during subsequent reads.
  String get name;

  /// Encodes a value to a JSON-compatible format.
  ///
  /// ### Errors
  /// Must throw [MemoryNotSerializable] if the value contains types that
  /// cannot be represented in JSON.
  Object? encode(T value);

  /// Decodes a stored payload back into the application type [T].
  ///
  /// ### Errors
  /// Throws [MemoryCorrupt] if the payload structure does not match
  /// the expected format for [T].
  T decode(Object? payload);
}

/// A standard implementation of [MemoryCodec] for JSON data structures.
///
/// Provides built-in support for types that are already JSON-compatible
/// or types that provide `toJson`/`fromJson` mapping methods.
final class JsonMemoryCodec<T> implements MemoryCodec<T> {
  JsonMemoryCodec._(this._toJson, this._fromJson);

  /// Creates a codec for types that are natively JSON-compatible.
  ///
  /// ### When to use
  /// Use this when [T] is one of: `null`, `bool`, `num`, `String`,
  /// `List<dynamic>`, or `Map<String, dynamic>`.
  ///
  /// ### How it works
  /// - **Encoding**: Returns the value as-is. The storage pipeline will
  ///   typically deep-copy this to prevent memory aliasing.
  /// - **Decoding**: Performs a type check and cast. It includes a
  ///   fallback for cross-platform number semantics (e.g., a `double` stored
  ///   as an `int` on the web is correctly cast back to `double`).
  factory JsonMemoryCodec.identity() => JsonMemoryCodec<T>._(
        (value) => value,
        (payload) {
      if (payload is T) return payload;

      if (payload is num) {
        try {
          return payload.toDouble() as T;
        } catch (_) {}
      }
      try {
        return payload as T;
      } catch (e) {
        throw MemoryCorrupt(
          'payload ${payload.runtimeType} cannot be decoded as $T',
        );
      }
    },
  );

  /// Creates a codec using custom mapping functions.
  ///
  /// ### When to use
  /// Use this for domain objects that have explicit serialization
  /// requirements but still target JSON storage.
  ///
  /// ### How it works
  /// - **toJson**: Converts the object to a JSON-compatible Map or List.
  /// - **fromJson**: Reconstructs the object from the JSON payload.
  /// - **Validation**: During [encode], the result of [toJson] is
  ///   verified to be strictly JSON-encodable.
  factory JsonMemoryCodec.mapped({
    required Object? Function(T value) toJson,
    required T Function(Object? payload) fromJson,
  }) =>
      JsonMemoryCodec<T>._(
        toJson,
            (payload) {
          try {
            return fromJson(payload);
          } on MemoryCorrupt {
            rethrow;
          } catch (e) {
            throw MemoryCorrupt(
              'payload ${payload.runtimeType} cannot be decoded as $T: $e',
            );
          }
        },
      );

  final Object? Function(T value) _toJson;

  final T Function(Object? payload) _fromJson;

  @override
  String get name => 'json';

  @override
  Object? encode(T value) {
    final mapped = _toJson(value);
    try {
      // Validates and deep-copies the object by passing it through
      // a JSON encode/decode cycle. This ensures the stored data
      // is a plain JSON structure and never aliases the original [value].
      return jsonDecode(jsonEncode(mapped));
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryNotSerializable(
        'value of type ${value.runtimeType} mapped to a payload that is '
            'not JSON-encodable: $e',
      );
    }
  }

  @override
  T decode(Object? payload) => _fromJson(payload);
}