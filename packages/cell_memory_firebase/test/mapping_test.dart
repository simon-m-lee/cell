// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The Firestore document mapping: schema-2 wire shape, strict decode.

import 'dart:convert';

import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const String generation = '0123456789abcdef0123456789abcdef';

MemoryEnvelope envelope({
  String id = 'counter',
  int revision = 3,
  String codec = 'json',
  int codecVersion = 1,
  Object? payload = 42,
  DateTime? expiresAt,
  String? sourceCellId,
  Map<String, Object?>? meta,
}) =>
    MemoryEnvelope(
      id: id,
      revision: revision,
      generation: generation,
      updatedAt: DateTime.utc(2026, 11, 23),
      expiresAt: expiresAt,
      codec: codec,
      codecVersion: codecVersion,
      payload: payload,
      sourceCellId: sourceCellId,
      meta: meta,
    );

Map<String, dynamic> withServerStamp(Map<String, dynamic> document) => {
      ...document,
      'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 24)),
    };

void main() {
  group('encodeDocument / decodeDocument', () {
    test('a full envelope round-trips every field', () {
      final original = envelope(
        expiresAt: DateTime.utc(2026, 12, 1),
        sourceCellId: 'ui:counter',
        meta: {'theme': 'dark'},
      );
      final document = withServerStamp(encodeDocument(original));
      final decoded = decodeDocument('counter', document);

      expect(MemoryEnvelope.schemaVersion, 2);
      expect(decoded.id, 'counter');
      expect(decoded.revision, 3);
      expect(decoded.generation, generation);
      expect(decoded.codec, 'json');
      expect(decoded.codecVersion, 1);
      expect(decoded.payload, 42);
      expect(decoded.sourceCellId, 'ui:counter');
      expect(decoded.meta, {'theme': 'dark'});
      expect(decoded.expiresAt, DateTime.utc(2026, 12, 1));
      expect(decoded.updatedAt, DateTime.utc(2026, 11, 24));
    });

    test('the payload is always a JSON string, including null', () {
      for (final payload in [null, [], {}, 'plain', {'a': 1}]) {
        final document =
            withServerStamp(encodeDocument(envelope(payload: payload)));
        expect(document['payload'], isA<String>());
        expect(decodeDocument('counter', document).payload, payload);
      }
    });

    test('null optionals are omitted on the wire', () {
      final document = withServerStamp(encodeDocument(
        envelope(expiresAt: null, sourceCellId: null, meta: null),
      ));
      expect(document.containsKey('expiresAt'), isFalse);
      expect(document.containsKey('sourceCellId'), isFalse);
      expect(document.containsKey('meta'), isFalse);
    });

    test('a DateTime expiresAt is accepted on decode (test doubles)', () {
      final document = withServerStamp(encodeDocument(
        envelope(expiresAt: DateTime.utc(2026, 12, 1)),
      ));
      document['expiresAt'] = DateTime.utc(2026, 12, 1);
      expect(
        decodeDocument('counter', document).expiresAt,
        DateTime.utc(2026, 12, 1),
      );
    });

    test('unknown keys are MemoryCorrupt', () {
      final document =
          withServerStamp(encodeDocument(envelope()))..['surprise'] = 1;
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('a schema other than the current one is MemoryCorrupt', () {
      final document = withServerStamp(encodeDocument(envelope()));
      document['schema'] = 1;
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('an id that does not match the path is MemoryCorrupt', () {
      final document = withServerStamp(encodeDocument(envelope()));
      expect(
        () => decodeDocument('other', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('an invalid revision is MemoryCorrupt', () {
      for (final revision in [0, -1, 1.5, '1']) {
        final document = withServerStamp(encodeDocument(envelope()));
        document['revision'] = revision;
        expect(
          () => decodeDocument('counter', document),
          throwsA(isA<MemoryCorrupt>()),
          reason: 'revision $revision',
        );
      }
    });

    test('a generation outside the 32-hex grammar is MemoryCorrupt', () {
      for (final bad in ['g1', 'G1', 'x' * 32, 'a' * 31]) {
        final document = withServerStamp(encodeDocument(envelope()));
        document['generation'] = bad;
        expect(
          () => decodeDocument('counter', document),
          throwsA(isA<MemoryCorrupt>()),
          reason: 'generation $bad',
        );
      }
    });

    test('a missing or empty codec, or a bad codecVersion, is MemoryCorrupt',
        () {
      final document = withServerStamp(encodeDocument(envelope()));
      document.remove('codec');
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
      document['codec'] = '';
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
      document['codec'] = 'json';
      document['codecVersion'] = 0;
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('a non-string payload is MemoryCorrupt', () {
      final document = withServerStamp(encodeDocument(envelope()));
      document['payload'] = 42;
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
      document['payload'] = 'not-json';
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('an invalid updatedAt or expiresAt is MemoryCorrupt', () {
      final document = withServerStamp(encodeDocument(envelope()));
      document['updatedAt'] = 'yesterday';
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
      document['updatedAt'] = Timestamp.fromDate(DateTime.utc(2026));
      document['expiresAt'] = 'never';
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });

    test('a non-map meta or non-string meta keys are MemoryCorrupt', () {
      final document = withServerStamp(encodeDocument(envelope()));
      document['meta'] = 'dark';
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
      document['meta'] = {1: 'one'};
      expect(
        () => decodeDocument('counter', document),
        throwsA(isA<MemoryCorrupt>()),
      );
    });
  });

  group('document wire shape', () {
    test('encodes the documented key order for the rules', () {
      final document = encodeDocument(envelope());
      expect(document.keys.toList(), [
        'schema',
        'id',
        'revision',
        'generation',
        'updatedAt',
        'codec',
        'codecVersion',
        'payload',
      ]);
      final json = jsonEncode({...document, 'updatedAt': 0});
      expect(json, isNotEmpty);
    });
  });
}
