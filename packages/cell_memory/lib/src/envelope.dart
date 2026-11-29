// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:collection' show SplayTreeMap;
import 'dart:convert' show JsonEncoder, JsonUnsupportedObjectError;
import 'dart:math' show Random;

import 'store.dart';

/// The standardized data container for all [MemoryStore] persistence operations.
///
/// This class defines the strict schema used to wrap application data before it is
/// written to a storage backend. By using a unified envelope, the framework
/// ensures that state remains portable across different storage providers
/// (e.g., local files, databases, or cloud storage).
///
/// Backends do not invent their own schema beyond how they persist this
/// map. The envelope is schema 1: `schema`, `id`, `kind`, `revision`,
/// `generation`, `updatedAt`, `codec`, `sourceCellId`, `payload` — in that
/// key order when serialised, with null optionals omitted.
///
/// [payload] is the JSON-encoded form of the retained value; it is never a
/// Dart object. [revision] is monotonic per [id], starting at 1; `0` is not
/// written — it means "absent" as an `expectedRevision`.
///
/// [generation] is the life of the record: minted once on the create and
/// copied onto every later revision. `remove` ends the life; the next
/// create mints a new one. A writer that carries a stale generation after
/// a delete-and-recreate is a conflict, closing the revision-number ABA
/// hole.
///
/// ### Serialized Structure
/// To ensure deterministic output and stable file comparisons, the envelope
/// follows a strict key order during serialization: `schema`, `id`, `kind`,
/// `revision`, `generation`, `updatedAt`, `codec`, `sourceCellId`, and `payload`.
///
/// ### Concurrency and Versioning
/// - **Revision**: A monotonic counter that increments with every update. It
///   is used for optimistic concurrency control to prevent lost updates.
/// - **Generation**: A unique identifier representing the specific "life" of
///   a record. It is created when a record is first saved and remains the same
///   across all updates. If a record is deleted and recreated, a new
///   generation is assigned. This prevents "ABA" errors where a stale writer
///   might accidentally update a newer record that happens to have the same
///   revision number.
final class MemoryEnvelope {
  /// Creates a new data envelope for persistent storage.
  ///
  /// ### How it works
  /// Validates that the provided metadata satisfies the structural requirements
  /// of the storage engine. It ensures the [revision] is positive, the [id]
  /// is not empty, and the [generation] follows the required 32-character
  /// hexadecimal format.
  ///
  /// Throws [MemoryCorrupt] if the envelope structure is invalid.
  MemoryEnvelope({
    required this.id,
    this.kind = 'value',
    required this.revision,
    required this.generation,
    DateTime? updatedAt,
    this.schema = schemaVersion,
    required this.payload,
    this.codec,
    this.sourceCellId,
  }) : updatedAt = (updatedAt ?? DateTime.now()).toUtc() {
    if (schema != schemaVersion) {
      throw MemoryCorrupt('unsupported envelope schema: $schema');
    }
    if (!kinds.contains(kind)) {
      throw MemoryCorrupt('unknown envelope kind: $kind');
    }
    if (revision < 1) {
      throw MemoryCorrupt('revision must be >= 1, got $revision');
    }
    if (id.isEmpty) {
      throw MemoryCorrupt('envelope id must not be empty');
    }
    if (!generationPattern.hasMatch(generation)) {
      throw MemoryCorrupt('generation must be 32 lowercase hex characters');
    }
  }

  /// The version of the envelope schema. Unknown versions result in a
  /// decoding error.
  static const int schemaVersion = 1;

  /// The set of supported record types. Currently, only `value` is supported.
  static const Set<String> kinds = {'value'};

  /// Validation pattern for record generations (16 bytes as a hex string).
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

  /// The record type; currently defaults to `value`.
  final String kind;

  /// The monotonic version number for this record, starting at 1.
  final int revision;

  /// A unique ID representing the current "life" of the record.
  final String generation;

  /// The UTC timestamp identifying when this record was committed to storage.
  final DateTime updatedAt;

  /// The internal version of the envelope structure.
  final int schema;

  /// The JSON-compatible application data.
  final Object? payload;

  /// Optional name of the codec used to encode the payload.
  final String? codec;

  /// Optional identifier for the component that produced this data.
  final String? sourceCellId;

  /// Converts the envelope to a JSON map with a deterministic key order.
  ///
  /// ### How it works
  /// To ensure that the generated JSON is consistent across different platforms
  /// (critical for digital signatures and byte-level comparisons), this method:
  /// 1. Orders keys strictly: `schema`, `id`, `kind`, `revision`, etc.
  /// 2. Canonicalizes the [payload] using [JsonPayloadKey.canonical],
  ///    ensuring nested Map keys are sorted alphabetically.
  Map<String, Object?> toJson() => {
    'schema': schema,
    'id': id,
    'kind': kind,
    'revision': revision,
    'generation': generation,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (codec != null) 'codec': codec,
    if (sourceCellId != null) 'sourceCellId': sourceCellId,
    'payload': JsonPayloadKey.canonical(payload),
  };

  /// Decodes a JSON map into a [MemoryEnvelope] with strict validation.
  ///
  /// ### How it works
  /// This method performs a "fail-fast" validation. It throws [MemoryCorrupt] if
  /// any required keys are missing, if unknown keys are present, or if values
  /// (like revision numbers or timestamps) do not meet the schema requirements.
  static MemoryEnvelope fromJson(Map<String, Object?> json) {
    const required = {
      'schema',
      'id',
      'kind',
      'revision',
      'generation',
      'updatedAt',
    };
    const optional = {'codec', 'sourceCellId'};
    const all = {...required, ...optional, 'payload'};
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
    final kind = json['kind'];
    if (kind is! String || !kinds.contains(kind)) {
      throw MemoryCorrupt('unknown envelope kind: $kind');
    }
    final revision = json['revision'];
    if (revision is! int || revision < 1) {
      throw MemoryCorrupt('revision must be an int >= 1, got $revision');
    }
    final generation = json['generation'];
    if (generation is! String || !generationPattern.hasMatch(generation)) {
      throw MemoryCorrupt('generation must be 32 lowercase hex characters');
    }
    final updatedAtRaw = json['updatedAt'];
    if (updatedAtRaw is! String) {
      throw MemoryCorrupt('updatedAt must be an ISO-8601 string');
    }
    final DateTime updatedAt;
    try {
      updatedAt = DateTime.parse(updatedAtRaw).toUtc();
    } on FormatException {
      throw MemoryCorrupt('malformed updatedAt: $updatedAtRaw');
    }
    final codec = json['codec'];
    if (codec != null && codec is! String) {
      throw MemoryCorrupt('codec must be a string when present');
    }
    final sourceCellId = json['sourceCellId'];
    if (sourceCellId != null && sourceCellId is! String) {
      throw MemoryCorrupt('sourceCellId must be a string when present');
    }

    return MemoryEnvelope(
      id: id,
      kind: kind,
      revision: revision,
      generation: generation,
      updatedAt: updatedAt,
      schema: schema,
      payload: json['payload'],
      codec: codec as String?,
      sourceCellId: sourceCellId as String?,
    );
  }

  /// Compares the core contents of two envelopes to determine if they
  /// represent the same state.
  ///
  /// ### When to use
  /// Used for idempotent retries. This ignores informational metadata
  /// like `updatedAt` and `sourceCellId`.
  ///
  /// ### How it works
  /// If the `generation` or `revision` differs, the envelopes are considered
  /// different even if the payloads are identical.
  bool sameContent(MemoryEnvelope other) =>
      other.id == id &&
          other.kind == kind &&
          other.revision == revision &&
          other.generation == generation &&
          other.codec == codec &&
          _payloadKey(other.payload) == _payloadKey(payload);

  static String _payloadKey(Object? payload) =>
      const JsonPayloadKey().keyOf(payload);

  @override
  String toString() =>
      'MemoryEnvelope(id: $id, kind: $kind, revision: $revision, '
          'generation: $generation, schema: $schema)';
}

/// A utility for consistent payload comparison and serialization.
///
/// Because standard Dart Map equality is based on insertion order or
/// object identity, this class provides a way to treat two JSON payloads as
/// equal if their data structure is identical.
final class JsonPayloadKey {
  /// Creates a utility instance.
  const JsonPayloadKey();

  /// Returns a canonical JSON string representation of the [payload].
  ///
  /// ### How it works
  /// Converts the payload to a canonical form (sorting Map keys) and then
  /// encodes it to a JSON string. This string is suitable for use as a
  /// cache key or for detecting changes in state.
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
  /// 1. **Maps**: Converted to [SplayTreeMap], which sorts keys alphabetically.
  /// 2. **Lists**: Elements are recursively processed.
  /// 3. **Prinitives**: Returned as-is.
  ///
  /// This ensures that `{ "a": 1, "b": 2 }` and `{ "b": 2, "a": 1 }` result
  /// in the same output.
  static Object? canonical(Object? value) {
    if (value is Map) {
      final sorted = SplayTreeMap<String, Object?>();
      for (final entry in value.entries) {
        sorted[entry.key.toString()] = canonical(entry.value);
      }
      return sorted;
    }
    if (value is List) {
      return [for (final element in value) canonical(element)];
    }
    return value;
  }
}