// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

/// The five tissue kinds via their real encoders, decoded both ways with the
/// same resolver instance.
void main() {
  group('cross-package integration — Tissue → JSON → Cell / Tissue', () {
    for (final kind in ['list', 'set', 'map', 'queue', 'value']) {
      test('kind $kind round-trips both ways with one resolver', () async {
        final live = ValueCell<int>(initial: 1);
        final Tissue<dynamic> source = switch (kind) {
          'list' => TissueList<int>.of([1, 2, 3], bind: live),
          'set' => TissueSet<int>.from([1, 2]),
          'map' => TissueMap<String, int>.from({'a': 1}),
          'queue' => TissueQueue<int>.of([1]),
          _ => TissueValue<int>(7),
        };
        final json = source.toJson();

        final shared = TissueResolver((id) => id == live.id ? live : null);

        final cell = Cell.fromJson(json, cellResolver: shared);
        expect(cell, isNot(isA<Tissue>()));
        expect(cell, isNot(isA<Iterable<dynamic>>()));
        expect(cell.context, same(Context.system));

        // The tissue decodes back with the same resolver.
        final Tissue<dynamic> tissue = switch (kind) {
          'list' => TissueList<dynamic>.fromJson(json, cellResolver: shared),
          'set' => TissueSet<dynamic>.fromJson(json, cellResolver: shared),
          'map' =>
            TissueMap<dynamic, dynamic>.fromJson(json, cellResolver: shared),
          'queue' => TissueQueue<dynamic>.fromJson(json, cellResolver: shared),
          _ => TissueValue<dynamic>.fromJson(json, cellResolver: shared),
        };
        expect(tissue, isA<Tissue>());

        // Both decoded bind facts agree with the original.
        if (kind == 'list') {
          expect(tissue.toJson()['governance']['bind'], live.id);
          final seen = <Object?>[];
          Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
          live.value = live.value! + 1;
          expect(seen, isNotEmpty,
              reason: 'demoted cell must relay from the decoded bind');
        }
      });
    }

    test('an unmodifiable list wire demotes with readOnly semantics', () async {
      final source = TissueList<int>.of([1, 2, 3]);
      final view = TissueList<int>.unmodifiable(source);
      final json = view.toJson();

      expect((json['governance'] as Map)['testRule'], {'tag': 'readOnly'});

      final cell = Cell.fromJson(json);
      expect(cell, isNot(isA<Tissue>()));
      final outcome = await cell.command(_noop).arg(1).run<Object?>();
      expect(outcome, isA<ApplyRejected<Object?>>());
    });
  });
}

Object? _noop([Object? arg]) => 'ok';
