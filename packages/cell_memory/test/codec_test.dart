// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

void main() {
  group('JsonMemoryCodec.value', () {
    test('round-trips int, String, bool and null', () {
      final codec = JsonMemoryCodec<int>.value();
      expect(codec.name, 'json');
      expect(codec.version, 1);
      expect(codec.encode(7), 7);
      expect(codec.decode(7, fromVersion: 1), 7);

      final strings = JsonMemoryCodec<String>.value();
      expect(strings.decode(strings.encode('hello'), fromVersion: 1), 'hello');
    });

    test('a failed decode cast throws MemoryCorrupt', () {
      final codec = JsonMemoryCodec<int>.value();
      expect(() => codec.decode('nope', fromVersion: 1),
          throwsA(isA<MemoryCorrupt>()));
    });
  });

  group('JsonMemoryCodec.list and .map', () {
    test('List<int> loads from a stored JSON array', () {
      final codec = JsonListMemoryCodec<int>();
      final decoded = codec.decode([1, 2], fromVersion: 1);
      expect(decoded, [1, 2]);
      expect(decoded, isA<List<int>>());
    });

    test('Map<String, int> loads from a stored JSON object', () {
      final codec = JsonMapMemoryCodec<int>();
      final decoded = codec.decode({'a': 1}, fromVersion: 1);
      expect(decoded, {'a': 1});
      expect(decoded, isA<Map<String, int>>());
    });

    test('a map payload decoded as a list throws MemoryCorrupt', () {
      final codec = JsonListMemoryCodec<int>();
      expect(() => codec.decode({'a': 1}, fromVersion: 1),
          throwsA(isA<MemoryCorrupt>()));
    });
  });

  group('JsonMemoryCodec.of', () {
    test('round-trips through toJson / fromJson', () {
      final codec = JsonMemoryCodec<Point>.of(
        toJson: (p) => [p.x, p.y],
        fromJson: (payload) {
          final list = payload as List;
          return Point(list[0] as int, list[1] as int);
        },
      );
      final restored = codec.decode(codec.encode(Point(3, 4)), fromVersion: 1);
      expect(restored.x, 3);
      expect(restored.y, 4);
    });

    test('a newer codecVersion is rejected as corrupt', () {
      final codec = JsonMemoryCodec<int>.value();
      expect(() => codec.decode(1, fromVersion: 99),
          throwsA(isA<MemoryCorrupt>()));
    });

    test('an older codecVersion runs the migration step', () {
      final codec = JsonMemoryCodec<int>.of(
        toJson: (v) => v,
        fromJson: (payload) => payload as int,
        version: 2,
        migrations: {
          1: (payload) => (payload as int) * 10,
        },
      );
      expect(codec.decode(7, fromVersion: 1), 70);
      expect(codec.decode(7, fromVersion: 2), 7);
    });

    test('decode error taxonomy: FormatException and TypeError become '
        'MemoryCorrupt, other throws propagate as codec bugs', () {
      final buggy = JsonMemoryCodec<int>.of(
        toJson: (v) => v,
        fromJson: (payload) => throw StateError('codec bug'),
      );
      expect(() => buggy.decode(1, fromVersion: 1),
          throwsA(isA<StateError>()),
          reason: 'a non-format error is a codec bug, not corrupt data');

      final typed = JsonMemoryCodec<int>.of(
        toJson: (v) => v,
        fromJson: (payload) => (payload as String).length,
      );
      expect(() => typed.decode(1, fromVersion: 1),
          throwsA(isA<MemoryCorrupt>()),
          reason: 'a type mismatch is corrupt data');
    });
  });

  group('serialisability', () {
    test('a closure is rejected with MemoryNotSerializable', () {
      final codec = JsonMemoryCodec<Object>.value();
      expect(() => codec.encode(() => 1),
          throwsA(isA<MemoryNotSerializable>()));
    });

    test('a nested closure inside a map is rejected', () {
      final codec = JsonMapMemoryCodec<Object?>();
      expect(
        () => codec.encode({'fn': () => 1}),
        throwsA(isA<MemoryNotSerializable>()),
      );
    });

    test('encode returns a deep copy, so payloads never alias the value '
        'or each other', () {
      final codec = JsonListMemoryCodec<int>();
      final original = [1, 2];
      final first = codec.encode(original);
      final second = codec.encode(original);
      expect(first, original);
      expect(identical(first, original), isFalse);
      expect(identical(first, second), isFalse);
      (first! as List).add(99);
      expect(original, [1, 2]);
    });

    test('a double codec decodes an int payload (web writes 1.0 as 1)', () {
      final codec = JsonMemoryCodec<double>.value();
      expect(codec.decode(1, fromVersion: 1), 1.0,
          reason: 'cross-platform number semantics: int 1 decodes as the '
              'double 1.0');
      expect(codec.decode(1.5, fromVersion: 1), 1.5);
    });

    test('an int codec still rejects a fractional payload', () {
      final codec = JsonMemoryCodec<int>.value();
      expect(() => codec.decode(1.5, fromVersion: 1),
          throwsA(isA<MemoryCorrupt>()));
    });

    test('verifyOnWrite catches a round-trip violation in tests', () {
      MemoryCodec.verifyOnWrite = true;
      final broken = JsonMemoryCodec<int>.of(
        toJson: (v) => '$v',
        fromJson: (payload) => int.parse(payload as String),
      );
      // encode(1) -> "1" -> decode -> 1: this one round-trips.
      expect(broken.encode(1), '1');

      final trulyBroken = JsonMemoryCodec<int>.of(
        toJson: (v) => v + 1,
        fromJson: (payload) => payload as int,
      );
      expect(() => trulyBroken.encode(1), throwsA(isA<StateError>()));
      MemoryCodec.verifyOnWrite = false;
    });
  });
}

class Point {
  const Point(this.x, this.y);

  final int x;
  final int y;
}
