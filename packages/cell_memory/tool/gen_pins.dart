// Generates the `pinned at cell_memory: <version>` tokens across the
// package from pubspec.yaml, and fails on drift in --check mode.
//
// The tokens appear in two shapes:
//
//   /// **Live signature:** ... — pinned at `cell_memory: 1.0.0`
//
// and the split form where the version continues on the next line:
//
//   /// **Live signature:** ... — pinned at
//   /// `cell_memory: 1.0.0`.
//
// Usage (from packages/cell_memory):
//
//   dart run tool/gen_pins.dart          # rewrite every pin to pubspec
//   dart run tool/gen_pins.dart --check  # exit 1 when any pin drifts
//
// CI runs --check so a bumped pubspec cannot ship with stale pins.

import 'dart:io';

const _package = 'cell_memory';

final _pinVersion = RegExp(
  'pinned at `$_package: ([0-9]+\\.[0-9]+\\.[0-9]+)`',
);
final _splitMarker = RegExp('pinned at\\s*\$');
final _splitVersion = RegExp(
  '^\\s*///?\\s*`$_package: ([0-9]+\\.[0-9]+\\.[0-9]+)`',
);

const _ignoredParts = {
  '.dart_tool',
  'build',
  'coverage',
  'doc/api',
  '.git',
};

void main(List<String> args) {
  final check = args.contains('--check');
  final root = Directory.current;
  final pubspec = File('${root.path}/pubspec.yaml');
  if (!pubspec.existsSync()) {
    stderr.writeln('Run from packages/$_package (no pubspec.yaml found).');
    exitCode = 2;
    return;
  }
  final version = _readVersion(pubspec);
  final files = _candidateFiles(root);
  var fixed = 0;
  final drift = <String>[];

  for (final file in files) {
    final lines = file.readAsLinesSync();
    final updated = List<String>.of(lines);
    var changed = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final matches = _pinVersion.allMatches(line).toList();
      for (final match in matches.reversed) {
        if (match.group(1) == version) continue;
        final replacement = 'pinned at `$_package: $version`';
        updated[i] = line.replaceRange(
          match.start,
          match.end,
          replacement,
        );
        changed = true;
        if (check) {
          drift.add('${file.path}:${i + 1}: ${match.group(1)} -> $version');
        } else {
          fixed++;
        }
      }
      // Split form: "pinned at" alone on a line, version on the next.
      if (_splitMarker.hasMatch(line) && i + 1 < lines.length) {
        final next = _splitVersion.firstMatch(lines[i + 1]);
        if (next != null && next.group(1) != version) {
          updated[i + 1] = lines[i + 1].replaceFirst(
            next.group(1)!,
            version,
          );
          changed = true;
          if (check) {
            drift.add('${file.path}:${i + 2}: ${next.group(1)} -> $version');
          } else {
            fixed++;
          }
        }
      }
    }
    if (changed && !check) {
      file.writeAsStringSync('${updated.join('\n')}\n');
    }
  }

  if (check) {
    if (drift.isNotEmpty) {
      stderr.writeln('${drift.length} pin(s) drift from pubspec $version:');
      for (final line in drift) {
        stderr.writeln('  $line');
      }
      exitCode = 1;
      return;
    }
    stdout.writeln('All `pinned at $_package` tokens are $version.');
    return;
  }

  stdout.writeln('Pins are $_package $version ($fixed rewritten).');
}

String _readVersion(File pubspec) {
  final pattern = RegExp(r'^version:\s*(\S+)');
  for (final line in pubspec.readAsLinesSync()) {
    final match = pattern.firstMatch(line);
    if (match != null) return match.group(1)!;
  }
  throw StateError('No version line in ${pubspec.path}');
}

List<File> _candidateFiles(Directory root) {
  final files = <File>[];
  for (final entity in root.listSync(recursive: true)) {
    if (entity is! File) continue;
    if (_ignoredParts.any(entity.path.contains)) continue;
    if (entity.path == '${root.path}${Platform.pathSeparator}CHANGELOG.md') {
      continue;
    }
    final name = entity.uri.pathSegments.last;
    if (name.endsWith('.dart') || name.endsWith('.md')) {
      files.add(entity);
    }
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  return files;
}
