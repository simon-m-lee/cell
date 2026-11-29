// backwards-compatibility contract.
//
// The files under `compatibility/1.0.0/` are pinned encoder outputs from the
// current release. Every future wire change must keep them decodable; a new
// subdirectory (1.1.0/, 1.2.0/, …) is added when the wire changes — pinned
// fixtures are never regenerated in place.

@Tags(['codec'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

void main() {
  final fixtureDir = Directory('test/tissue/codec/compatibility/1.0.0');

  group('1.0.0 compatibility fixtures', () {
    test('directory exists and the manifest matches', () {
      expect(fixtureDir.existsSync(), isTrue);
      final manifest = jsonDecode(
              File('${fixtureDir.path}/manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(manifest['wire_version'], '1.0.0');
    });

    for (final file in fixtureDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .where((f) => !f.path.endsWith('manifest.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path))) {
      final name = file.uri.pathSegments.last;
      test('$name decodes in strict and lenient mode', () {
        final wire =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        expect(
            () => decodeTissueNucleus(wire), returnsNormally,
            reason: 'strict decode of pinned 1.0.0 fixture $name');
        expect(
            () => decodeTissueNucleus(wire, lenient: true), returnsNormally,
            reason: 'lenient decode of pinned 1.0.0 fixture $name');
      });

      test('$name re-encodes byte-identically', () {
        final wire =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final decoded = decodeTissueNucleus(wire);
        final reEncoded = encodeTissueNucleus(decoded);
        expect(canonicalJsonEncode(reEncoded), canonicalJsonEncode(wire));
      });
    }
  });

  // every pinned subdirectory participates in the matrix.
  final root = Directory('test/tissue/codec/compatibility');
  for (final versionDir in root
      .listSync()
      .whereType<Directory>()
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path))) {
    final version = versionDir.uri.pathSegments.last;
    for (final file in versionDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .where((f) => !f.path.endsWith('manifest.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path))) {
      final name = file.uri.pathSegments.last;
      test('$version/$name decodes in strict and lenient mode', () {
        final wire =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        expect(() => decodeTissueNucleus(wire), returnsNormally);
        expect(
            () => decodeTissueNucleus(wire, lenient: true), returnsNormally);
      });
    }
  }

  group('forward compatibility', () {
    test('a 1.1.0 wire is rejected with the supported set in the message',
        () {
      final wire = TissueList<int>.of([1]).toJson()..['__nucleus__'] = '1.1.0';
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', '__nucleus__')
              .having((e) => e.message, 'message', contains('1.0.0'))));
    });
  });
}
