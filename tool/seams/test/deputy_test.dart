// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.7 — the framework deputy is a narrower proxy sharing
// one state.

import 'package:cell/cell.dart';
import 'package:test/test.dart';

ApplyCommand _command() => (
      function: (int x) => x + 1,
      arguments: (positionalArguments: [1], namedArguments: null),
      compensation: null,
    );

void main() {
  group('deputy', () {
    test('a read-only deputy cannot mutate; the principal still can', () async {
      final principal = Cell.state<int>(initial: 7);
      final deputy = await principal.cell.deputy(testRule: TestCell.readOnly);

      final outcome = await deputy.apply<int>(_command());
      expect(outcome, isA<ApplyRejected<int>>());
      expect(principal.cell.value, 7);

      expect(principal.update(9), isTrue);
      expect(principal.cell.value, 9);
      print('SEAM|deputy-read-only|pass|deputy apply rejected, principal '
          'update accepted');
    });

    test('deputy and principal share one value', () async {
      final principal = Cell.state<int>(initial: 7);
      final deputy = await principal.cell.deputy();
      principal.update(42);
      expect(deputy, isA<ValueCell<int>>());
      expect(deputy.value, 42);
      print('SEAM|deputy-shared-state|pass|one state, not a copy');
    });

    test('a deputy context not based on the principal context is rejected',
        () async {
      final principal = Cell.state<int>(initial: 7);
      Object? observed;
      try {
        await principal.cell.deputy(
          context: Context.deputy(
            baseContext: Context.module('Other'),
            authority: 'other',
            clearance: Clearance.standard,
          ) as DeputyContext,
        );
      } catch (e) {
        observed = e;
      }
      print('SEAM|deputy-wrong-base|observed|${observed.runtimeType}: '
          '$observed');
      expect(observed, isNotNull);
    });

    test('deputy with arguments equal to the principal returns the principal',
        () async {
      final principal = Cell.state<int>(initial: 7);
      final deputy = await principal.cell.deputy();
      expect(identical(deputy, principal.cell), isTrue);
      print('SEAM|deputy-identity|pass|no narrowing returns the principal '
          'instance');
    });
  });
}
