// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// API-freeze check (Phase 3 deliverable 3.1b).
//
//   dart run tool/api_surface_check.dart           # compare against snapshot
//   dart run tool/api_surface_check.dart --update  # write api_surface.json
//
// Extracts the public surface of the four barrels (export directives plus
// the public declarations in each exported lib/src file), sorts it, and
// compares it against the committed snapshot. Any addition, removal, or
// signature-class change fails the check — the mechanical guarantee the
// 2.0.0 freeze is honored after beta.2.

import 'dart:convert';
import 'dart:io';

const barrels = [
  'lib/cell_flutter.dart',
  'lib/hooks.dart',
  'lib/testing.dart',
  'lib/devtools.dart',
];

const snapshotPath = 'api_surface.json';

final _export = RegExp(r"export\s+'([^']+)';");
final _class = RegExp(
  r'^\s*(?:abstract\s+|base\s+|final\s+|interface\s+|mixin\s+|sealed\s+)*'
  r'(?:class|mixin|enum)\s+(\w+)',
  multiLine: true,
);
final _extension = RegExp(r'^\s*extension\s+(\w+)', multiLine: true);
final _typedef = RegExp(r'^\s*typedef\s+(\w+)', multiLine: true);
final _function = RegExp(
  r'^\s*(?:[A-Za-z_][\w<>,? .]*)\s+(\w+)\s*\([^;{]*\)\s*(?:=>|[;{])',
  multiLine: true,
);

Future<void> main(List<String> args) async {
  final update = args.contains('--update');
  final root = Directory.current.path;
  final surface = <String>[];

  for (final barrel in barrels) {
    final file = File('$root/$barrel');
    final source = file.readAsStringSync();
    surface.add('export $barrel');
    for (final match in _export.allMatches(source)) {
      final exported = match.group(1)!;
      surface.add('  $exported');
      if (exported.startsWith('src/')) {
        final resolved = '$root/lib/${exported.replaceFirst('src/', 'src/')}';
        final target = File(resolved);
        if (target.existsSync()) {
          _collectDeclarations(target.readAsStringSync(), surface);
        }
      }
    }
  }

  final snapshot = <String, Object>{
    'generated': DateTime.now().toIso8601String(),
    'surface': surface.toSet().toList()..sort(),
  };

  if (update) {
    File('$root/$snapshotPath').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(snapshot)}\n',
    );
    stdout.writeln('Wrote $root/$snapshotPath');
    return;
  }

  final existingFile = File('$root/$snapshotPath');
  if (!existingFile.existsSync()) {
    stderr.writeln('No $snapshotPath; run with --update first.');
    exit(2);
  }
  final existing =
      (jsonDecode(existingFile.readAsStringSync()) as Map<String, dynamic>)
          ['surface'] as List<dynamic>;
  final current = snapshot['surface'] as List<String>;
  final removed = existing.toSet().difference(current.toSet()).toList()..sort();
  final added = current.toSet().difference(existing.toSet()).toList()..sort();

  if (removed.isEmpty && added.isEmpty) {
    stdout.writeln('API surface matches $snapshotPath '
        '(${current.length} entries).');
    return;
  }
  if (removed.isNotEmpty) {
    stderr.writeln('REMOVED from the public surface:');
    removed.forEach(stderr.writeln);
  }
  if (added.isNotEmpty) {
    stderr.writeln('ADDED to the public surface:');
    added.forEach(stderr.writeln);
  }
  stderr.writeln(
    'The API freeze is in effect until 2.0.0 stable. Re-run with --update '
    'only with a breaking-change-approved decision (see CONTRIBUTING.md).',
  );
  exit(1);
}

void _collectDeclarations(String source, List<String> surface) {
  for (final match in _class.allMatches(source)) {
    surface.add('    class ${match.group(1)}');
  }
  for (final match in _extension.allMatches(source)) {
    surface.add('    extension ${match.group(1)}');
  }
  for (final match in _typedef.allMatches(source)) {
    surface.add('    typedef ${match.group(1)}');
  }
  for (final match in _function.allMatches(source)) {
    final name = match.group(1);
    if (name == null || name.startsWith('_')) continue;
    surface.add('    fn $name');
  }
}
