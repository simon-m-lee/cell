// decode-side skip provenance survives re-encode.
//
// The encoder re-emits `__decode_skipped__` (wire-additive array of
// `{field, reason}` entries) from a decoded nucleus's user wrapper, so
// `decode → encode → decode` is byte-identical. Bundled: the wrapper's
// second field now carries the `__nucleus_skip__` marker; the old
// marker-less shape is still accepted for one minor version.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

TissueList<int> freshList() => TissueList<int>.of([1, 2]);

class _EmptyCell extends ValueCell<int> {
  _EmptyCell() : super(initial: 1);

  @override
  String get id => '';
}

void main() {
  group("__decode_skipped__ provenance", () {
    test('fresh encode → decode → encode: identical, no __decode_skipped__',
        () {
      final w1 = freshList().toJson();
      final n1 = decodeTissueNucleus(w1, lenient: true);
      final w2 = encodeTissueNucleus(n1, lenient: true);
      expect(canonicalJsonEncode(w2), canonicalJsonEncode(w1));
      expect(w2.containsKey('__decode_skipped__'), isFalse);
    });

    test('lenient encode records __skipped__; re-encode preserves it', () {
      final source = TissueList<Cell>.of([_EmptyCell()]);
      final w1 = source.toJson(lenient: true);
      expect(w1['__skipped__'], ['elements']);
      final n1 = decodeTissueNucleus(w1, lenient: true);
      final w2 = encodeTissueNucleus(n1, lenient: true);
      expect(w2['__skipped__'], ['elements']);
      expect(w2.containsKey('__decode_skipped__'), isFalse);
    });

    test('decode-side skip is re-emitted as __decode_skipped__', () {
      final wire = freshList().toJson();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:missing';
      final decoded =
          decodeTissueNucleus(wire, lenient: true);
      final reEncoded = encodeTissueNucleus(decoded, lenient: true);
      expect(reEncoded['__decode_skipped__'], [
        {'field': 'testRule', 'reason': 'unresolved_reference'},
      ]);
    });

    test('decode → encode → decode → encode is byte-identical', () {
      final w1 = freshList().toJson();
      ((w1['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:missing';
      final n1 = decodeTissueNucleus(w1, lenient: true);
      final w2 = encodeTissueNucleus(n1, lenient: true);
      final n2 = decodeTissueNucleus(w2, lenient: true);
      final w3 = encodeTissueNucleus(n2, lenient: true);
      expect(canonicalJsonEncode(w3), canonicalJsonEncode(w2));
      expect(n2.skippedReport?['decode'], [
        {'field': 'testRule', 'reason': 'unresolved_reference'},
      ]);
    });

    test('malformed __decode_skipped__ raises a field-scoped decode error',
        () {
      final wire = freshList().toJson();
      wire['__decode_skipped__'] = 'nope';
      expect(
          () => decodeTissueNucleus(wire),
          throwsA(isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', '__decode_skipped__')));
    });

    test('entries without a field key are ignored (forward-compat)', () {
      final wire = freshList().toJson();
      wire['__decode_skipped__'] = [
        {'reason': 'future_shape'},
        {'field': 'testRule', 'reason': 'unresolved_reference'},
      ];
      final decoded = decodeTissueNucleus(wire);
      expect(decoded.skippedReport?['decode'], [
        {'field': 'testRule', 'reason': 'unresolved_reference'},
      ]);
    });
  });

  group("skip-wrapper marker", () {
    test('user value (1, {wire: 1}) without marker is NOT unwrapped', () {
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          user: (1, {
        'wire': 1,
      }));
      final tissue = TissueList.fromNucleus(nucleus, elements: [1]);
      final wire = tissue.toJson();
      expect(wire['user'], [
        1,
        {
          'wire': 1,
        },
      ]);
    });

    test('a marked wrapper is unwrapped as expected', () {
      final nucleus = TissueListNucleus.create<int, TissueList<int>>(
          user: (1, {
        '__nucleus_skip__': true,
        'wire': <Object>[],
        'decode': <Object>[],
      }));
      final tissue = TissueList.fromNucleus(nucleus, elements: [1]);
      expect(tissue.toJson()['user'], 1);
    });

    test('the decoder stamps the marker on its wrapper', () {
      final wire = freshList().toJson();
      ((wire['governance'] as Map)['testRule'] as Map)['tag'] =
          'registered:missing';
      final decoded = decodeTissueNucleus(wire, lenient: true);
      final dynamic user = decoded.user;
      expect((user.$2 as Map)['__nucleus_skip__'], isTrue);
    });
  });
}
