// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

Object? _noop([Object? arg]) => 'ok';

/// The same wire, decoded by `decodeTissueNucleus` and by `Cell.fromJson`:
/// the governance facts must agree.
void main() {
  group('differential — tissue nucleus vs demoted cell', () {
    test('governance facts match for a bound list', () async {
      final live = ValueCell<int>(initial: 1);
      final json = TissueList<int>.of([1, 2, 3], bind: live).toJson();

      final nucleus = decodeTissueNucleus<int>(json,
          cellResolver: TissueResolver((id) => id == live.id ? live : null));
      final cell = Cell.fromJson(json,
          cellResolver: TissueResolver((id) => id == live.id ? live : null));

      // Context: identical.
      expect(cell.context, same(nucleus.context));

      // Bind: the nucleus carries the live cell; the demoted cell relays
      // from the same live cell.
      expect(nucleus.bind, same(live));
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      live.value = 42;
      expect(seen, contains(42));

      // Rule: both decoders derive their rule from the same wire tag; the
      // demoted cell's apply behaviour must match the tag's semantics.
      final tag = ((json['governance'] as Map)['testRule'] as Map)['tag'];
      final outcome = await cell.command(_noop).arg(1).run<Object?>();
      if (tag == 'allowAll') {
        expect(outcome, isA<ApplyAccepted<Object?>>());
      } else {
        expect(outcome, isA<ApplyRejected<Object?>>());
      }
    });

    test('an unmodifiable view collapses to readOnly on both sides', () async {
      final json =
          TissueList<int>.unmodifiable(TissueList<int>.of([1, 2, 3])).toJson();

      final nucleus = decodeTissueNucleus<int>(json);
      final cell = Cell.fromJson(json);

      expect((json['governance'] as Map)['testRule'], {'tag': 'readOnly'});
      expect(nucleus.context, same(Context.system));
      expect(cell.context, same(nucleus.context));
      expect(await cell.command(_noop).arg(1).run<Object?>(),
          isA<ApplyRejected<Object?>>());
    });
  });
}
