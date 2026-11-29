// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

Map<String, dynamic> corrupt(String key, Object? value) => {
      '__nucleus__': '1.0.0',
      'kind': 'list',
      'config': {'synapses': 'enabled'},
      'elements': <dynamic>[],
      'governance': {
        'testRule': {'tag': 'allowAll'},
        'context': {'__system__': true},
        'bind': null,
      },
      'user': null,
    }..[key] = value;

void expectDiagnostics(Map<String, dynamic> json, String field) {
  for (final lenient in [false, true]) {
    Object? caught;
    try {
      Cell.fromJson(json, lenient: lenient);
    } catch (e) {
      caught = e;
    }
    expect(caught, isA<CellDecodeError>());
    final error = caught! as CellDecodeError;
    expect(error.field, field);
    expect(error.message, isNotEmpty);
    expect(error.toString(), startsWith('CellDecodeError: '));
  }
}

void main() {
  group('error message clarity', () {
    test('every structural error names its field and has a message', () {
      expectDiagnostics(corrupt('__nucleus__', '9.9.9'), '__nucleus__');
      expectDiagnostics(corrupt('kind', 'wat'), 'kind');
      expectDiagnostics(corrupt('governance', 1), 'governance');
      expectDiagnostics({
        ...corrupt('governance', null),
        'governance': {
          'testRule': {'tag': 1},
          'context': {},
          'bind': 1
        },
      }, 'testRule');
      expectDiagnostics({
        ...corrupt('governance', null),
        'governance': {
          'testRule': {'tag': 'allowAll'},
          'context': {'__system__': true},
          'bind': 1,
        },
      }, 'bind');
      expectDiagnostics({
        ...corrupt('governance', null),
        'governance': {
          'testRule': {'tag': 'allowAll'},
          'context': 1,
          'bind': null,
        },
      }, 'context');
      expectDiagnostics(corrupt('__skipped__', 1), '__skipped__');
      expectDiagnostics(corrupt('__decode_skipped__', 1), '__decode_skipped__');
    });

    test('a wrapped cause is carried when one exists', () {
      Object? caught;
      try {
        Cell.fromJson(corrupt('kind', 'wat'));
      } catch (e) {
        caught = e;
      }
      expect(caught, isA<CellDecodeError>());
      expect((caught! as CellDecodeError).cause, isNull,
          reason: 'plain structural errors carry no inner cause');
    });
  });
}
