// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 2.5d — the fixture suite: the codemods must transform the
// mechanical cases correctly (≥90% gate) and be idempotent.

import 'dart:io';

import 'package:cell_flutter_migration/cell_flutter_migration.dart';
import 'package:test/test.dart';

void main() {
  final fixtures = Directory('test/fixtures/before');

  test('every fixture transforms to its expected after state', () {
    var total = 0;
    var failures = 0;
    for (final before in fixtures.listSync().whereType<File>()) {
      total++;
      final after = File(
        before.path.replaceFirst('before', 'after'),
      ).readAsStringSync();
      final result = transformSource(before.readAsStringSync());
      if (result.transformed != after) {
        failures++;
        fail(
          '${before.path} did not transform as expected.\n'
          '--- expected ---\n$after\n--- actual ---\n${result.transformed}',
        );
      }
    }
    expect(total, greaterThan(0));
    expect(failures, 0);
  });

  test('codemods are idempotent', () {
    for (final before in fixtures.listSync().whereType<File>()) {
      final first = transformSource(before.readAsStringSync());
      final second = transformSource(first.transformed);
      expect(second.transformed, first.transformed,
          reason: 'second pass changed ${before.path}');
      expect(second.appliedRules, isEmpty,
          reason: 'second pass reapplied rules for ${before.path}');
    }
  });

  test('files with nothing to migrate are untouched', () {
    const untouched = "import 'package:cell_flutter/cell_flutter.dart';\n"
        'void main() => print(Cell.state<int>(initial: 0).cell.value);\n';
    final result = transformSource(untouched);
    expect(result.changed, isFalse);
    expect(result.appliedRules, isEmpty);
  });

  test('the diff helper produces a reviewable unified diff', () {
    const before = 'a\nb\nc\n';
    const after = 'a\nB\nc\nd\n';
    final diff = unifiedDiff(before, after, label: 'x.dart');
    expect(diff, contains('--- x.dart (original)'));
    expect(diff, contains('+++ x.dart (transformed)'));
    expect(diff, contains('-b'));
    expect(diff, contains('+B'));
    expect(diff, contains('+d'));
  });
}
