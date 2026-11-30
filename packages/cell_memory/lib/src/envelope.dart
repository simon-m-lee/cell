// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:collection' show SplayTreeMap;
import 'dart:convert' show JsonEncoder, JsonUnsupportedObjectError;
import 'dart:math' show Random;

import 'store.dart';

/// The standardized data container for all [MemoryStore] persistence
/// operations.
///
/// The envelope is **schema 2**: `schema`, `id`, `revision`,
/// `generation`, `updatedAt`, `expiresAt?`, `codec`, `codecVersion`,
/// `payload`, `sourceCellId?`, `meta?` — in that key order when
/// serialised, with null optionals omitted.
///
/// [payload] is the JSON-encoded form of the retained value; it is
/// never a Dart object. [revision] is monotonic per [id], starting at
/// 1; `0` is never written — it means "absent" as an `expected`
/// revision. [generation] is the life of the record: minted once on
/// the create and copied onto every later revision. `remove` ends the
/// life; the next create mints a new one. A writer that carries a
/// stale generation after a delete-and-recreate is a conflict,
/// closing the revision-number ABA hole.
///
/// ### Error split
/// A **caller mistake** — a bad id, a non-positive revision, a
/// malformed generation, a missing timestamp or codec — throws
/// [ArgumentError] at construction. A **stored-data problem** —
/// schema 1, unknown top-level keys, wrong field types, a malformed
/// timestamp string — throws [MemoryCorrupt] from [fromJson]. The two
/// classes are deliberately separate: the caller can fix the first
/// without touching the store, and the second names a corrupt row.
///
/// ### Non-obvious
/// - **`updatedAt` has no default.** The store or the caller supplies
///   the commit instant; the envelope never reads `DateTime.now()`.
///   That keeps writes reproducible under an injected clock.
/// - **Unknown `meta` keys are ignored** on read. `meta` is the open
///   extension point: new keys can appear in newer writers without
///   breaking older readers. Unknown *top-level* keys are
///   `MemoryCorrupt` — that is the schema boundary.
/// - **`codecVersion` travels with the payload.** A newer codec
///   version than the reader knows is `MemoryCorrupt(unsupported)` at
///   decode time, never a silent misread.
final class MemoryEnvelope {
  /// Creates a data envelope for persistent storage.
  ///
  /// Structural mistakes throw [ArgumentError]: [id] must be a
  /// non-empty string, [revision] must be positive, [generation] must
  /// be 32 lowercase hex characters, [codec] must be non-empty, and
  /// [codecVersion] must be non-negative.
  MemoryEnvelope({
    required this.id,
    required this.revision,
    required this.generation,
    required DateTime updatedAt,
    this.expiresAt,
    required this.codec,
    required this.codecVersion,
    required this.payload,
    this.sourceCellId,
    this.meta,
  }) : updatedAt = updatedAt.toUtc() {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (revision < 1) {
      throw ArgumentError.value(revision, 'revision', 'must be >= 1');
    }
    if (!generationPattern.hasMatch(generation)) {
      throw ArgumentError.value(
        generation,
        'generation',
        'must be 32 lowercase hex characters',
      );
    }
    if (codec.isEmpty) {
      throw ArgumentError.value(codec, 'codec', 'must not be empty');
    }
    if (codecVersion < 0) {
      throw ArgumentError.value(
        codecVersion,
        'codecVersion',
        'must be >= 0',
      );
    }
    if (meta != null) {
      for (final key in meta!.keys) {
        if (key.isEmpty) {
          throw ArgumentError.value(
            meta,
            'meta',
            'keys must be non-empty strings',
          );
        }
      }
    }
  }

  /// The version of the envelope schema. Schema 1 is rejected as
  /// [MemoryCorrupt] on read; this is the fail-closed upgrade
  /// boundary.
  static const int schemaVersion = 2;

  /// Validation pattern for record generations (16 bytes as a hex
  /// string).
  static final RegExp generationPattern = RegExp(r'^[0-9a-f]{32}$');

  /// Generates a new 128-bit random identifier (32 hex characters) to
  /// identify a record's lifecycle.
  static String mintGeneration() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// The stable identifier for the stored data.
  final String id;

  /// The monotonic version number for this record, starting at 1.
  final int revision;

  /// A unique ID representing the current "life" of the record.
  final String generation;

  /// The UTC timestamp identifying when this record was committed to
  /// storage. Supplied by the store or the caller, never defaulted.
  final DateTime updatedAt;

  /// When the record expires, if a `ttl` was set. Expired records are
  /// equivalent to absent.
  final DateTime? expiresAt;

  /// The name of the codec that encoded [payload].
  final String codec;

  /// The version of the codec that encoded [payload].
  final int codecVersion;

  /// The JSON-compatible application data.
  final Object? payload;

  /// Optional identifier for the component that produced this data.
  /// Refreshed from the domain cell id on every write.
  final String? sourceCellId;

  /// An open extension map. Unknown keys are ignored by readers.
  final Map<String, Object?>? meta;

  /// Converts the envelope to a JSON map with a deterministic key
  /// order.
  ///
  /// ### How it works
  /// Keys are ordered strictly: `schema`, `id`, `revision`,
  /// `generation`, `updatedAt`, `expiresAt`, `codec`, `codecVersion`,
  /// `payload`, `sourceCellId`, `meta`. The payload is canonicalized
  /// with [JsonPayloadKey.canonical]; a payload whose map keys are not
  /// strings throws [ArgumentError] — they are never stringified.
  Map<String, Object?> toJson() => {
    'schema': schemaVersion,
    'id': id,
    'revision': revision,
    'generation': generation,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (expiresAt != null)
      'expiresAt': expiresAt!.toUtc().toIso8601String(),
    'codec': codec,
    'codecVersion': codecVersion,
    'payload': JsonPayloadKey.canonical(payload),
    if (sourceCellId != null) 'sourceCellId': sourceCellId,
    if (meta != null) 'meta': meta,
  };

  /// Decodes a JSON map into a [MemoryEnvelope] with strict validation.
  ///
  /// Stored-data problems throw [MemoryCorrupt]: schema 1 or any other
  /// unknown schema, unknown top-level keys, missing required keys,
  /// wrong field types, and malformed timestamps. Unknown keys inside
  /// [meta] are ignored.
  static MemoryEnvelope fromJson(Map<String, Object?> json) {
    const required = {
      'schema',
      'id',
      'revision',
      'generation',
      'updatedAt',
      'codec',
      'codecVersion',
    };
    const optional = {'expiresAt', 'sourceCellId', 'meta', 'payload'};
    const all = {...required, ...optional};
    final unknown = json.keys.where((k) => !all.contains(k)).toList()..sort();
    if (unknown.isNotEmpty) {
      throw MemoryCorrupt('unknown envelope keys: ${unknown.join(', ')}');
    }
    for (final key in required) {
      if (!json.containsKey(key)) {
        throw MemoryCorrupt('missing required envelope key: $key');
      }
    }
    if (!json.containsKey('payload')) {
      throw MemoryCorrupt('missing required envelope key: payload');
    }

    final schema = json['schema'];
    if (schema is! int || schema != schemaVersion) {
      throw MemoryCorrupt('unsupported envelope schema: $schema');
    }
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw MemoryCorrupt('envelope id must be a non-empty string');
    }
    final revision = json['revision'];
    if (revision is! int || revision < 1) {
      throw MemoryCorrupt('revision must be an int >= 1, got $revision');
    }
    final generation = json['generation'];
    if (generation is! String || !generationPattern.hasMatch(generation)) {
      throw MemoryCorrupt('generation must be 32 lowercase hex characters');
    }
    final updatedAt = _parseInstant(json['updatedAt'], 'updatedAt');
    final expiresAtRaw = json['expiresAt'];
    final DateTime? expiresAt = expiresAtRaw == null
        ? null
        : _parseInstant(expiresAtRaw, 'expiresAt');
    final codec = json['codec'];
    if (codec is! String || codec.isEmpty) {
      throw MemoryCorrupt('codec must be a non-empty string');
    }
    final codecVersion = json['codecVersion'];
    if (codecVersion is! int || codecVersion < 0) {
      throw MemoryCorrupt('codecVersion must be an int >= 0');
    }
    final sourceCellId = json['sourceCellId'];
    if (sourceCellId != null && sourceCellId is! String) {
      throw MemoryCorrupt('sourceCellId must be a string when present');
    }
    final meta = json['meta'];
    if (meta != null && meta is! Map) {
      throw MemoryCorrupt('meta must be a map when present');
    }

    return MemoryEnvelope(
      id: id,
      revision: revision,
      generation: generation,
      updatedAt: updatedAt,
      expiresAt: expiresAt,
      codec: codec,
      codecVersion: codecVersion,
      payload: json['payload'],
      sourceCellId: sourceCellId as String?,
      meta: meta == null ? null : Map<String, Object?>.from(meta as Map),
    );
  }

  static DateTime _parseInstant(Object? raw, String field) {
    if (raw is! String) {
      throw MemoryCorrupt('$field must be an ISO-8601 string');
    }
    try {
      return DateTime.parse(raw).toUtc();
    } on FormatException {
      throw MemoryCorrupt('malformed $field: $raw');
    }
  }

  /// Compares the canonical content of two envelopes.
  ///
  /// Two envelopes are content-equal when their generation, codec,
  /// codec version and canonical payload agree — revision and
  /// `updatedAt` are excluded, so a lost-response retry of the same
  /// content is recognized.
  bool sameContent(MemoryEnvelope other) =>
      other.id == id &&
          other.generation == generation &&
          other.codec == codec &&
          other.codecVersion == codecVersion &&
          _payloadKey(other.payload) == _payloadKey(payload);

  static String _payloadKey(Object? payload) =>
      const JsonPayloadKey().keyOf(payload);

  @override
  String toString() =>
      'MemoryEnvelope(id: $id, revision: $revision, '
      'generation: $generation, codec: $codec v$codecVersion)';
}

/// A utility for consistent payload comparison and serialization.
///
/// Because standard Dart Map equality is based on insertion order or
/// object identity, this class provides a way to treat two JSON
/// payloads as equal if their data structure is identical.
final class JsonPayloadKey {
  /// Creates a utility instance.
  const JsonPayloadKey();

  /// Returns a canonical JSON string representation of the [payload].
  ///
  /// ### How it works
  /// Converts the payload to a canonical form (sorting Map keys) and
  /// then encodes it to a JSON string. This string is suitable for use
  /// as a cache key or for detecting changes in state.
  ///
  /// A payload that is not JSON-encodable throws [MemoryCorrupt]; a
  /// map with non-string keys throws [ArgumentError] — keys are never
  /// stringified.
  String keyOf(Object? payload) {
    try {
      return const JsonEncoder().convert(canonical(payload));
    } on JsonUnsupportedObjectError catch (e) {
      throw MemoryCorrupt('payload is not JSON-encodable: $e');
    }
  }

  /// Recursively transforms a value into a canonical JSON structure.
  ///
  /// ### How it works
  /// 1. **Maps**: Converted to [SplayTreeMap], which sorts keys
  ///    alphabetically. Non-string keys throw [ArgumentError].
  /// 2. **Lists**: Elements are recursively processed.
  /// 3. **Primitives**: Returned as-is.
  ///
  /// This ensures that `{ "a": 1, "b": 2 }` and `{ "b": 2, "a": 1 }`
  /// result in the same output.
  static Object? canonical(Object? value) {
    if (value is Map) {
      final sorted = SplayTreeMap<String, Object?>();
      for (final entry in value.entries) {
        final key = entry.key;
        if (key is! String) {
          throw ArgumentError.value(
            key,
            'payload',
            'map keys must be strings, got ${key.runtimeType}',
          );
        }
        sorted[key] = canonical(entry.value);
      }
      return sorted;
    }
    if (value is List) {
      return [for (final element in value) canonical(element)];
    }
    return value;
  }
}
