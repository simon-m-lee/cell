// One-off golden-fixture generator.
//
// Captures the current encoder output for one valid nucleus per kind into
// test/tissue/codec/compatibility/1.0.0/. Run once and commit the output;
// fixtures are never regenerated in place — a wire change adds 1.1.0/.

import 'dart:convert';
import 'dart:io';

import 'package:cell_tissue/cell_tissue.dart';

void main() {
  final dir = Directory('test/tissue/codec/compatibility/1.0.0')
    ..createSync(recursive: true);

  final fixtures = <String, Map<String, dynamic>>{
    'list_growableTrue.json':
        TissueList<int>.of([1, 2, 3]).toJson(),
    'set_identitySet.json': TissueSet.fromNucleus(
            TissueSetNucleus.create<int, TissueSet<int>>(
                container: Container.identitySet),
            elements: [1, 2])
        .toJson(),
    'map_stringKeys.json': (TissueMap<String, int>()..['a'] = 1..['b'] = 2)
        .toJson(),
    'queue_capacity3.json':
        TissueQueue<int>.of([1, 2], capacity: 3).toJson(),
    'value_scalar.json': TissueValue<int>(42).toJson(),
  };

  for (final entry in fixtures.entries) {
    final canonical = canonicalJsonEncode(entry.value);
    File('${dir.path}/${entry.key}').writeAsStringSync('$canonical\n');
  }

  File('${dir.path}/manifest.json').writeAsStringSync(jsonEncode({
    'wire_version': '1.0.0',
    'captured': DateTime.now().toUtc().toIso8601String(),
    'fixtures': fixtures.keys.toList()..sort(),
  }));
  stdout.writeln('Wrote ${fixtures.length} fixtures to ${dir.path}');
}
