// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert' show jsonEncode;

import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

import 'support/harness.dart' show testGeneration;

void main() {
  group('MemoryEnvelope', () {
    MemoryEnvelope make({
      String id = 'cart',
      int revision = 3,
      Object? payload = const {'items': [1, 2]},
      DateTime? expiresAt,
      Map<String, Object?>? meta,
    }) =>
        MemoryEnvelope(
          id: id,
          revision: revision,
          generation: testGeneration,
          updatedAt: DateTime.utc(2026, 11, 23, 12, 30),
          expiresAt: expiresAt,
          codec: 'json',
          codecVersion: 1,
          payload: payload,
          sourceCellId: 'nucleus:x',
          meta: meta,
        );

    test('round-trips through toJson / fromJson', () {
      final envelope = make(expiresAt: DateTime.utc(2026, 12, 1),
          meta: const {'owner': 'demo'});
      final restored = MemoryEnvelope.fromJson(envelope.toJson());
      expect(restored.id, envelope.id);
      expect(restored.revision, envelope.revision);
      expect(restored.generation, envelope.generation);
      expect(restored.updatedAt, envelope.updatedAt);
      expect(restored.expiresAt, envelope.expiresAt);
      expect(restored.codec, envelope.codec);
      expect(restored.codecVersion, envelope.codecVersion);
      expect(restored.payload, envelope.payload);
      expect(restored.sourceCellId, envelope.sourceCellId);
      expect(restored.meta, envelope.meta);
    });

    test('mintGeneration returns 32 lowercase hex characters, unique', () {
      final a = MemoryEnvelope.mintGeneration();
      final b = MemoryEnvelope.mintGeneration();
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(b, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(a, isNot(b));
    });

    test('omits null optionals', () {
      final json = MemoryEnvelope(
        id: 'a',
        revision: 1,
        generation: testGeneration,
        updatedAt: DateTime.utc(2026),
        codec: 'json',
        codecVersion: 1,
        payload: 1,
      ).toJson();
      expect(json.containsKey('expiresAt'), isFalse);
      expect(json.containsKey('sourceCellId'), isFalse);
      expect(json.containsKey('meta'), isFalse);
    });

    test('key order is stable: schema, id, revision, generation, updatedAt, '
        'codec, codecVersion, payload', () {
      final json = make().toJson();
      expect(json.keys.toList(), [
        'schema',
        'id',
        'revision',
        'generation',
        'updatedAt',
        'codec',
        'codecVersion',
        'payload',
        'sourceCellId',
      ]);
    });

    test('constructor mistakes are ArgumentError, not MemoryCorrupt', () {
      expect(
        () => make(revision: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => make(id: ''),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => MemoryEnvelope(
          id: 'a',
          revision: 1,
          generation: '0123456789ABCDEF0123456789ABCDEF',
          updatedAt: DateTime.utc(2026),
          codec: 'json',
          codecVersion: 1,
          payload: 1,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('updatedAt has no default and is normalized to UTC', () {
      final envelope = MemoryEnvelope(
        id: 'a',
        revision: 1,
        generation: testGeneration,
        updatedAt: DateTime.parse('2026-11-23T12:30:00+02:00'),
        codec: 'json',
        codecVersion: 1,
        payload: 1,
      );
      expect(envelope.updatedAt.isUtc, isTrue);
      expect(envelope.updatedAt.toIso8601String().endsWith('Z'), isTrue);
    });

    test('stored-data problems are MemoryCorrupt', () {
      final base = make().toJson();

      expect(
        () => MemoryEnvelope.fromJson({...base}..remove('generation')),
        throwsA(isA<MemoryCorrupt>()),
      );
      expect(
        () => MemoryEnvelope.fromJson({...base, 'extra': true}),
        throwsA(isA<MemoryCorrupt>()),
      );
      expect(
        () => MemoryEnvelope.fromJson({...base}..remove('id')),
        throwsA(isA<MemoryCorrupt>()),
      );
      expect(
        () => MemoryEnvelope.fromJson({...base}..remove('payload')),
        throwsA(isA<MemoryCorrupt>()),
      );
      expect(
        () => MemoryEnvelope.fromJson({...base}..['schema'] = 1),
        throwsA(isA<MemoryCorrupt>()),
        reason: 'schema 1 is the fail-closed upgrade boundary',
      );
      expect(
        () => MemoryEnvelope.fromJson({...base}..['updatedAt'] = 'nope'),
        throwsA(isA<MemoryCorrupt>()),
      );
      expect(
        () => MemoryEnvelope.fromJson({...base}..['codecVersion'] = 'x'),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('unknown meta keys are ignored on read', () {
      final json = {
        ...make().toJson(),
        'meta': {'known': 1, 'futureExtension': 'ignored'},
      };
      final restored = MemoryEnvelope.fromJson(json);
      expect(restored.meta, {'known': 1, 'futureExtension': 'ignored'});
    });

    test('sameContent is false when only the generation differs', () {
      final a = make(payload: 1);
      final b = MemoryEnvelope(
        id: 'cart',
        revision: 3,
        generation: 'fedcba9876543210fedcba9876543210',
        updatedAt: a.updatedAt,
        codec: 'json',
        codecVersion: 1,
        payload: 1,
      );
      expect(a.sameContent(b), isFalse);
    });

    test('sameContent ignores revision and updatedAt but not the codec '
        'version', () {
      final a = make(payload: 1);
      final same = MemoryEnvelope(
        id: a.id,
        revision: 9,
        generation: a.generation,
        updatedAt: a.updatedAt.add(const Duration(days: 1)),
        codec: a.codec,
        codecVersion: 1,
        payload: 1,
      );
      expect(a.sameContent(same), isTrue);

      final newer = MemoryEnvelope(
        id: a.id,
        revision: a.revision,
        generation: a.generation,
        updatedAt: a.updatedAt,
        codec: a.codec,
        codecVersion: 2,
        payload: 1,
      );
      expect(a.sameContent(newer), isFalse);
    });

    test('two maps that differ only by key order have the same canonical '
        'payload and the same toJson bytes', () {
      final now = DateTime.utc(2026, 1, 1);
      final a = MemoryEnvelope(
        id: 'a',
        revision: 1,
        generation: testGeneration,
        updatedAt: now,
        codec: 'json',
        codecVersion: 1,
        payload: {'b': 1, 'a': 2},
      );
      final b = MemoryEnvelope(
        id: 'a',
        revision: 1,
        generation: testGeneration,
        updatedAt: now,
        codec: 'json',
        codecVersion: 1,
        payload: {'a': 2, 'b': 1},
      );
      expect(JsonPayloadKey.canonical(a.payload),
          JsonPayloadKey.canonical(b.payload));
      expect(jsonEncode(a.toJson()), jsonEncode(b.toJson()));
      expect(a.sameContent(b), isTrue);
    });

    test('non-string payload map keys are rejected, never stringified', () {
      expect(
        () => JsonPayloadKey.canonical({1: 'one'}),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
