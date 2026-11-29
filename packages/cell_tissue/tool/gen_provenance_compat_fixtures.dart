// Generates the lenient and decode-skip compatibility fixtures.
//
// Run: dart run tool/gen_provenance_compat_fixtures.dart
// Output: test/tissue/codec/compatibility/1.0.0_lenient/ and
//         1.0.0_decode_skipped/ (pinned; never regenerated in place).

import 'dart:convert';
import 'dart:io';

import 'package:cell_tissue/cell_tissue.dart';

void main() {
  final base = Directory('test/tissue/codec/compatibility');
  final lenientDir = Directory('${base.path}/1.0.0_lenient');
  final decodeDir = Directory('${base.path}/1.0.0_decode_skipped');
  lenientDir.createSync(recursive: true);
  decodeDir.createSync(recursive: true);

  // 1. Lenient encode with a dropped element (empty-id cell).
  final emptyId = _EmptyIdCell();
  final lenientElements =
      TissueList<Cell>.of([emptyId, ValueCell<int>(initial: 1)])
          .toJson(lenient: true);
  _write(lenientDir, 'lenient_list_elements.json', lenientElements);

  // 2. Lenient encode with a dropped user (closure).
  final nucleus =
      TissueListNucleus.create<int, TissueList<int>>(user: (() => () {},));
  final tissue = TissueList.fromNucleus(nucleus, elements: [1]);
  final lenientUser = tissue.toJson(lenient: true);
  _write(lenientDir, 'lenient_list_user.json', lenientUser);

  // 3. Decode-side skip provenance re-emitted
  final wire = TissueList<int>.of([1, 2]).toJson();
  ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
      'registered:missing';
  final decoded = decodeTissueNucleus(wire, lenient: true);
  final reEncoded = encodeTissueNucleus(decoded, lenient: true);
  _write(decodeDir, 'decode_skipped_testRule.json', reEncoded);

  stdout.writeln('wrote ${lenientDir.path} and ${decodeDir.path}');
}

class _EmptyIdCell extends ValueCell<int> {
  _EmptyIdCell() : super(initial: 1);

  @override
  String get id => '';
}

void _write(Directory dir, String name, Map<String, dynamic> wire) {
  final file = File('${dir.path}/$name');
  const encoder = JsonEncoder.withIndent('  ');
  file.writeAsStringSync('${encoder.convert(wire)}\n');
}
