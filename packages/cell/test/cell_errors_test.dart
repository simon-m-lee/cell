// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

void main() {
  group('CellDecodeError', () {
    test('constructs with a message only', () {
      const e = CellDecodeError('boom');
      expect(e.message, 'boom');
      expect(e.cause, isNull);
      expect(e.field, isNull);
    });

    test('carries a cause', () {
      final cause = FormatException('inner');
      final e = CellDecodeError('outer', cause: cause);
      expect(e.cause, same(cause));
    });

    test('carries a field', () {
      const e = CellDecodeError('bad', field: 'governance');
      expect(e.field, 'governance');
    });

    test('is canonicalised under const construction', () {
      expect(identical(const CellDecodeError('x'), const CellDecodeError('x')),
          isTrue);
    });

    test('is an Exception', () {
      expect(const CellDecodeError('x'), isA<Exception>());
    });

    test('toString names the error and the message only', () {
      const e = CellDecodeError('boom', field: 'governance');
      expect(e.toString(), 'CellDecodeError: boom');
      expect(e.toString(), isNot(contains('governance')));
    });

    test('cause and field are Object? / String?', () {
      const e = CellDecodeError('x', cause: 'inner', field: 'kind');
      // Static type checks: assigning to the wider declared types compiles
      // and, at runtime, both are non-null here.
      Object? cause = e.cause;
      String? field = e.field;
      expect(cause, 'inner');
      expect(field, 'kind');
    });

    test('throws and catches', () {
      expect(
        () => throw const CellDecodeError('x'),
        throwsA(isA<CellDecodeError>()),
      );
    });
  });
}
