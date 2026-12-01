// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The frozen public API of 0.1.0. Adding an export to the barrel
/// without adding it here fails CI. `CellBindingError` is intentionally
/// not exported.
const List<String> _frozenExports = <String>[
  'CellAlreadyRegisteredException',
  'CellDataModelAdapter',
  'CellModelBinding',
  'CellModelDirection',
  'CellModelSyncError',
  'CellNotFoundException',
  'CellRegistry',
  'CellTypeException',
  'MitoseA2ui',
  'MitoseCellKind',
  'MitoseCellRef',
  'MitoseComponentSpec',
  'MitoseSurfacePlan',
  'MitosisA2uiSurface',
  'MitosisCatalogBinding',
  'MitosisMessageProcessor',
  'kMitosisCatalogId',
  'kMitosisCatalogInstructions',
  'mitosisCatalog',
];

/// Collects every symbol named by a `show` clause in [source].
List<String> _shownSymbols(String source) {
  final List<String> symbols = <String>[];
  final RegExp export = RegExp(r'export\s+[^;]*?show\s+([^;]+);');
  final RegExp identifier = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');
  for (final RegExpMatch match in export.allMatches(source)) {
    final String clause = match.group(1)!;
    // Strip trailing comments.
    final int comment = clause.indexOf('//');
    final String names = comment == -1 ? clause : clause.substring(0, comment);
    symbols.addAll(
      identifier.allMatches(names).map((RegExpMatch m) => m.group(0)!),
    );
  }
  return symbols;
}

void main() {
  test('the barrel exports exactly the frozen API', () {
    final String source = File('lib/cell_flutter_a2ui.dart').readAsStringSync();
    final List<String> actual = _shownSymbols(source)..sort();
    final List<String> expected = List<String>.of(_frozenExports)..sort();

    expect(actual, expected);
  });

  test('CellBindingError stays unexported', () {
    final String source = File('lib/cell_flutter_a2ui.dart').readAsStringSync();

    expect(source, isNot(contains('CellBindingError')));
  });

  test('the pubspec description is 60-180 characters', () {
    final List<String> lines =
        File('pubspec.yaml').readAsLinesSync();
    final int start = lines.indexOf('description: >-');
    final List<String> body = <String>[];
    for (final String line in lines.skip(start + 1)) {
      if (!line.startsWith('  ')) {
        break;
      }
      body.add(line.substring(2));
    }
    final String description = body.join(' ').trim();

    expect(description.length, inInclusiveRange(60, 180));
  });
}
