// positional records are encoded as JSON arrays and decode as
// `List<dynamic>`; the record shape is not preserved. This is the documented
// limitation; a `List` that merely *looks like* a record is not
// heuristically reconstructed either.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

TissueList<dynamic> withUser(Object? user) => TissueList.create<dynamic,
    TissueList<dynamic>>(elements: [1], user: user as Record?);

void main() {
  group("record round-trip fidelity (documented limitation)", () {
    test('(1,) decodes as [1]', () {
      final wire = withUser((1,)).toJson();
      expect(wire['user'], [1]);
      final decoded = decodeTissueNucleus(wire);
      final dynamic decodedUser = decoded.user;
      expect(decodedUser.$1, isA<List<dynamic>>());
      expect(decodedUser.$1, [1]);
    });

    test('(1, 2) decodes as [1, 2]', () {
      final wire = withUser((1, 2)).toJson();
      expect(wire['user'], [1, 2]);
      final decoded = decodeTissueNucleus(wire);
      final dynamic decodedUser = decoded.user;
      expect(decodedUser.$1, [1, 2]);
    });

    test('(1, 2, 3) decodes as [1, 2, 3]', () {
      final wire = withUser((1, 2, 3)).toJson();
      expect(wire['user'], [1, 2, 3]);
      final decoded = decodeTissueNucleus(wire);
      final dynamic decodedUser = decoded.user;
      expect(decodedUser.$1, [1, 2, 3]);
    });

    test('nested (1, (2, 3)) decodes as [1, [2, 3]]', () {
      final wire = withUser((1, (2, 3))).toJson();
      expect(wire['user'], [1, [2, 3]]);
      final decoded = decodeTissueNucleus(wire);
      final dynamic decodedUser = decoded.user;
      expect(decodedUser.$1, [1, [2, 3]]);
    });

    test('a record used as a value element decodes as a List as well', () {
      final nucleus =
          TissueValueNucleus.create<dynamic, TissueValue<dynamic>>();
      final tissue = TissueValue.fromNucleus(nucleus, value: (1, 2));
      final wire = tissue.toJson();
      expect(wire['elements'], [1, 2]);
      final decoded = decodeTissueNucleus(wire);
      expect((decoded.container.store as ValueContainer).value, [1, 2]);
    });

    test('a List that looks like a record stays a List (no heuristics)', () {
      final nucleus =
          TissueValueNucleus.create<dynamic, TissueValue<dynamic>>();
      final tissue = TissueValue.fromNucleus(nucleus, value: [1, 2]);
      final wire = tissue.toJson();
      expect(wire['elements'], [1, 2]);
      final decoded = decodeTissueNucleus(wire);
      final value = (decoded.container.store as ValueContainer).value;
      expect(value, isA<List<dynamic>>());
      expect(value, isNot(isA<Record>()));
    });

    test('record-shaped user re-encodes stably as a List (byte identity)', () {
      final wire = withUser((1, 2)).toJson();
      final decoded = decodeTissueNucleus(wire);
      expect(canonicalJsonEncode(encodeTissueNucleus(decoded)),
          canonicalJsonEncode(wire));
    });
  });
}
