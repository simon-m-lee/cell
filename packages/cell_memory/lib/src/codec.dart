// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';

import 'store.dart';

/// An exception thrown when a value cannot be serialized into a
/// JSON-compatible format.
///
/// This exception ensures that non-serializable objects — such as
/// closures, live cell instances, or database connections — are caught
/// before they are passed to a [MemoryStore]. This prevents storage
/// backends from writing corrupted or useless data (like the string
/// `"Instance of '...'"`).
final class MemoryNotSerializable implements Exception {
  /// Creates a serialization refusal with a descriptive message.
  const MemoryNotSerializable(this.message);

  /// The reason why the value cannot be serialized.
  final String message;

  @override
  String toString() => 'MemoryNotSerializable: $message';
}

/// A translation layer that converts application types to and from
/// the JSON-compatible formats stored in a [MemoryEnvelope].
///
/// This interface decouples the high-level types used by a `Cell`
/// from the low-level representation required by storage backends.
///
/// ### The contract
/// 1. **Encoding:** [encode] transforms [T] into a plain JSON
///    structure (null, bool, num, String, List, or Map). A value the
///    codec cannot represent throws [MemoryNotSerializable].
/// 2. **Decoding:** [decode] reconstructs [T] from the stored payload
///    with the stored [codecVersion].
/// 3. **Round trip:** whatever [encode] writes, [decode] reads back.
///    [verifyOnWrite] asserts the invariant in debug and tests.
/// 4. **Error taxonomy:** only `FormatException`, `TypeError` and
///    `MemoryCorrupt` thrown by [decode] classify as [MemoryCorrupt].
///    Any other exception is a codec bug and propagates unchanged.
abstract interface class MemoryCodec<T> {
  /// The unique name of the codec, recorded in the envelope.
  String get name;

  /// The current version of this codec.
  int get version;

  /// Whether [encode] accepts a null domain value.
  ///
  /// A non-nullable codec given a null domain value writes nothing:
  /// the runtime reports [MemoryNotSerializable] once and skips the
  /// flush.
  bool get acceptsNull;

  /// Encodes a value to a JSON-compatible format.
  Object? encode(T value);

  /// Decodes a stored payload back into [T].
  ///
  /// [fromVersion] is the `codecVersion` recorded in the envelope.
  /// Implementations must reject a version newer than their own with
  /// [MemoryCorrupt] (unsupported).
  T decode(Object? payload, {required int fromVersion});

  /// Migrates a payload written by an older codec version, when this
  /// codec knows how. Returning a non-null value marks the record
  /// touched so the migrated payload is written back.
  T? migrate(Object? payload, int fromVersion) => null;

  /// Debug assertion of the round-trip invariant.
  ///
  /// On in debug mode and tests, [encode] implementations verify that
  /// `decode(encode(v)) == v` before returning. A mismatch is a codec
  /// bug and throws [StateError].
  static bool verifyOnWrite = !const bool.fromEnvironment('dart.vm.product');
}

/// The standard [MemoryCodec] implementation for JSON data
/// structures.
///
/// Typed constructors cover the three shapes:
///
/// - [JsonMemoryCodec.value] — primitive values.
/// - [JsonMemoryCodec.list] / [JsonMemoryCodec.map] — typed
///   collections whose elements are cast on decode, so a
///   `List<int>` or `Map<String, int>` loads from a JSON array/object.
/// - [JsonMemoryCodec.of] — custom `toJson`/`fromJson` pairs with
///   versions and migrations.
final class JsonMemoryCodec<T> implements MemoryCodec<T> {
  JsonMemoryCodec._({
    required this.name,
    required this.version,
    required this.acceptsNull,
    required Object? Function(T value) toJson,
    required T Function(Object? payload) fromJson,
    this.migrations = const {},
  })  : _toJson = toJson,
        _fromJson = fromJson;

  /// Legacy alias for [JsonMemoryCodec.value]: a codec for types that
  /// are natively JSON-compatible.
  factory JsonMemoryCodec.identity() => JsonMemoryCodec<T>.value();

  /// Legacy alias for [JsonMemoryCodec.of]: a codec using custom
  /// mapping functions.
  factory JsonMemoryCodec.mapped({
    required Object? Function(T value) toJson,
    required T Function(Object? payload) fromJson,
  }) =>
      JsonMemoryCodec<T>.of(toJson: toJson, fromJson: fromJson);

  /// Creates a codec for primitive JSON values.
  ///
  /// [T] must be one of `bool`, `num`, `String`, or a nullable
  /// variant. Cross-platform number semantics are handled: a `double`
  /// stored as an `int` (web JSON) decodes as the `double`.
  factory JsonMemoryCodec.value({
    String name = 'json',
    int version = 1,
    bool acceptsNull = false,
  }) =>
      JsonMemoryCodec<T>._(
        name: name,
        version: version,
        acceptsNull: acceptsNull,
        toJson: (value) => value,
        fromJson: (payload) => _castPrimitive(payload),
      );

  /// Creates a codec for `List<E>` values via [JsonListMemoryCodec].
  ///
  /// Kept as a discoverability alias: prefer the dedicated
  /// [JsonListMemoryCodec] class.
  static MemoryCodec<List<E>> listOf<E>({
    String name = 'json',
    int version = 1,
    bool acceptsNull = false,
  }) =>
      JsonListMemoryCodec<E>(
        name: name,
        version: version,
        acceptsNull: acceptsNull,
      );

  /// Creates a codec for `Map<String, V>` values via
  /// [JsonMapMemoryCodec].
  ///
  /// Kept as a discoverability alias: prefer the dedicated
  /// [JsonMapMemoryCodec] class.
  static MemoryCodec<Map<String, V>> mapOf<V>({
    String name = 'json',
    int version = 1,
    bool acceptsNull = false,
  }) =>
      JsonMapMemoryCodec<V>(
        name: name,
        version: version,
        acceptsNull: acceptsNull,
      );

  /// Creates a codec using custom mapping functions, versions and
  /// migrations.
  ///
  /// ### Parameters:
  /// * [toJson]: Converts the object to a JSON-compatible structure.
  /// * [fromJson]: Reconstructs the object. Only `FormatException`,
  ///   `TypeError` and `MemoryCorrupt` classify as corrupt data; any
  ///   other throw propagates as a codec bug.
  /// * [version]: The current codec version, recorded in the
  ///   envelope.
  /// * [migrations]: Step functions from an older codec version to
  ///   this one. A returned non-null value marks the record touched.
  factory JsonMemoryCodec.of({
    required Object? Function(T value) toJson,
    required T Function(Object? payload) fromJson,
    String name = 'json',
    int version = 1,
    bool acceptsNull = false,
    Map<int, T? Function(Object? payload)> migrations = const {},
  }) =>
      JsonMemoryCodec<T>._(
        name: name,
        version: version,
        acceptsNull: acceptsNull,
        toJson: toJson,
        fromJson: fromJson,
        migrations: migrations,
      );

  @override
  final String name;

  @override
  final int version;

  @override
  final bool acceptsNull;

  /// Migration steps keyed by the version they read.
  final Map<int, T? Function(Object? payload)> migrations;

  final Object? Function(T value) _toJson;

  final T Function(Object? payload) _fromJson;

  @override
  Object? encode(T value) {
    final mapped = _toJson(value);
    try {
      // Validates and deep-copies the object by passing it through a
      // JSON encode/decode cycle. This ensures the stored data is a
      // plain JSON structure and never aliases the original value.
      final encoded = jsonDecode(jsonEncode(mapped));
      if (MemoryCodec.verifyOnWrite) {
        final decoded = decode(encoded, fromVersion: version);
        final reencoded = jsonDecode(jsonEncode(_toJson(decoded)));
        if (!jsonPayloadEquals(reencoded, encoded)) {
          throw StateError(
            'round-trip violation in codec $name: '
            'encode(decode(encode($value))) != encode($value)',
          );
        }
      }
      return encoded;
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryNotSerializable(
        'value of type ${value.runtimeType} mapped to a payload that is '
        'not JSON-encodable: $e',
      );
    }
  }

  @override
  T decode(Object? payload, {required int fromVersion}) {
    if (fromVersion > version) {
      throw MemoryCorrupt(
        'codec $name v$fromVersion is newer than this package knows '
        '(v$version)',
      );
    }
    if (fromVersion < version) {
      final migration = migrations[fromVersion];
      if (migration != null) {
        final migrated = migration(payload);
        if (migrated != null) return migrated;
      }
      // No migration for this version step: try decoding directly and
      // let the caller see a corrupt payload rather than a silent
      // misread.
    }
    try {
      return _fromJson(payload);
    } on MemoryCorrupt {
      rethrow;
    } on FormatException catch (e) {
      throw MemoryCorrupt('malformed payload for $T: $e');
    } on TypeError catch (e) {
      throw MemoryCorrupt('payload ${payload.runtimeType} cannot be '
          'decoded as $T: $e');
    }
  }

  @override
  T? migrate(Object? payload, int fromVersion) {
    if (fromVersion >= version) return null;
    final step = migrations[fromVersion];
    return step?.call(payload);
  }

  static T _castPrimitive<T>(Object? payload) {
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
  }
}

/// A typed-list [MemoryCodec]: `List<E>` values load from a stored
/// JSON array with elements cast to [E].
///
/// This exists as a dedicated class because Dart constructors cannot
/// introduce their own type parameters; [JsonMemoryCodec.listOf] is
/// the same construction through a static alias.
final class JsonListMemoryCodec<E> implements MemoryCodec<List<E>> {
  /// Creates a list codec.
  JsonListMemoryCodec({
    this.name = 'json',
    this.version = 1,
    this.acceptsNull = false,
  });

  @override
  final String name;

  @override
  final int version;

  @override
  final bool acceptsNull;

  @override
  List<E>? migrate(Object? payload, int fromVersion) => null;

  @override
  Object? encode(List<E> value) {
    try {
      final encoded = jsonDecode(jsonEncode(value));
      if (MemoryCodec.verifyOnWrite) {
        final decoded = decode(encoded, fromVersion: version);
        final reencoded = jsonDecode(jsonEncode(decoded));
        if (!jsonPayloadEquals(reencoded, encoded)) {
          throw StateError(
            'round-trip violation in codec $name: '
            'encode(decode(encode(value))) != encode(value)',
          );
        }
      }
      return encoded;
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryNotSerializable(
        'value of type ${value.runtimeType} is not JSON-encodable: $e',
      );
    }
  }

  @override
  List<E> decode(Object? payload, {required int fromVersion}) {
    if (fromVersion > version) {
      throw MemoryCorrupt(
        'codec $name v$fromVersion is newer than this package knows '
        '(v$version)',
      );
    }
    if (payload is! List) {
      throw MemoryCorrupt(
        'payload ${payload.runtimeType} cannot be decoded as a list',
      );
    }
    try {
      return payload.cast<E>();
    } on TypeError catch (e) {
      throw MemoryCorrupt(
        'payload element cannot be decoded as $E: $e',
      );
    }
  }
}

/// A typed-map [MemoryCodec]: `Map<String, V>` values load from a
/// stored JSON object with values cast to [V].
///
/// This exists as a dedicated class because Dart constructors cannot
/// introduce their own type parameters; [JsonMemoryCodec.mapOf] is
/// the same construction through a static alias.
final class JsonMapMemoryCodec<V> implements MemoryCodec<Map<String, V>> {
  /// Creates a map codec.
  JsonMapMemoryCodec({
    this.name = 'json',
    this.version = 1,
    this.acceptsNull = false,
  });

  @override
  final String name;

  @override
  final int version;

  @override
  final bool acceptsNull;

  @override
  Map<String, V>? migrate(Object? payload, int fromVersion) => null;

  @override
  Object? encode(Map<String, V> value) {
    try {
      final encoded = jsonDecode(jsonEncode(value));
      if (MemoryCodec.verifyOnWrite) {
        final decoded = decode(encoded, fromVersion: version);
        final reencoded = jsonDecode(jsonEncode(decoded));
        if (!jsonPayloadEquals(reencoded, encoded)) {
          throw StateError(
            'round-trip violation in codec $name: '
            'encode(decode(encode(value))) != encode(value)',
          );
        }
      }
      return encoded;
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryNotSerializable(
        'value of type ${value.runtimeType} is not JSON-encodable: $e',
      );
    }
  }

  @override
  Map<String, V> decode(Object? payload, {required int fromVersion}) {
    if (fromVersion > version) {
      throw MemoryCorrupt(
        'codec $name v$fromVersion is newer than this package knows '
        '(v$version)',
      );
    }
    if (payload is! Map) {
      throw MemoryCorrupt(
        'payload ${payload.runtimeType} cannot be decoded as a map',
      );
    }
    try {
      return payload.cast<String, V>();
    } on TypeError catch (e) {
      throw MemoryCorrupt(
        'payload value cannot be decoded as $V: $e',
      );
    }
  }
}

/// Deep equality for JSON structures (maps and lists compare by
/// content, not identity).
bool jsonPayloadEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!jsonPayloadEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonPayloadEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
