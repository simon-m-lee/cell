// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Standalone migration CLI (deliverable 2.5b).
//
//   dart run cell_flutter_migration:migrate <path>...   # print a diff
//   dart run cell_flutter_migration:migrate --apply <path>...  # write files
//
// Default mode prints a reviewable unified diff and does NOT modify files.

import 'dart:io';

import 'package:cell_flutter_migration/cell_flutter_migration.dart';

Future<void> main(List<String> args) async {
  final apply = args.remove('--apply');
  if (args.isEmpty) {
    stderr.writeln('usage: migrate [--apply] <file-or-directory> ...');
    exitCode = 2;
    return;
  }

  for (final path in args) {
    final entity = FileSystemEntity.typeSync(path);
    if (entity == FileSystemEntityType.directory) {
      await for (final file in Directory(path).list(recursive: true)) {
        if (file is File && file.path.endsWith('.dart')) {
          await _process(file, apply);
        }
      }
    } else if (entity == FileSystemEntityType.file && path.endsWith('.dart')) {
      await _process(File(path), apply);
    } else {
      stderr.writeln('skipping $path (not a .dart file)');
    }
  }
}

Future<void> _process(File file, bool apply) async {
  final source = file.readAsStringSync();
  final result = transformSource(source);
  if (!result.changed) return;

  if (apply) {
    file.writeAsStringSync(result.transformed);
    stdout.writeln('applied ${result.appliedRules.join(', ')} to ${file.path}');
  } else {
    stdout.writeln(unifiedDiff(source, result.transformed, label: file.path));
    stdout.writeln(
      '(rules: ${result.appliedRules.join(', ')}) — rerun with --apply to '
      'write',
    );
  }
}
