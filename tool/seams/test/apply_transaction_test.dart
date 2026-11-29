// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.6 — `apply` and `Cell.transaction`.
//
// Questions answered here:
// - ApplyCommand fields (compiled from the typedef).
// - `tx` is null on a direct apply outside a transaction.
// - Cell.transaction on ValueCells: rollback changes nothing, commit changes
//   everything.
// - Whether Cell.transaction calls `Cell.apply` on a foreign implementer,
//   and what it calls instead.

import 'package:cell/cell.dart';
import 'package:cell_memory_seams/stub_cell.dart';
import 'package:test/test.dart';

ApplyCommand _command() => (
      function: (int x) => x + 1,
      arguments: (positionalArguments: [1], namedArguments: null),
      compensation: null,
    );

void main() {
  group('ApplyCommand shape', () {
    test('is a record of function, arguments, compensation', () {
      final command = _command();
      expect(command.function, isA<Function>());
      expect(command.arguments.positionalArguments, [1]);
      expect(command.arguments.namedArguments, isNull);
      expect(command.compensation, isNull);
      print('SEAM|ApplyCommand|record|(function, arguments: '
          '(positionalArguments, namedArguments), compensation)');
    });
  });

  group('tx on direct apply', () {
    test('a direct apply outside a transaction sees tx == null', () async {
      final stub = StubCell();
      await stub.apply(_command());
      expect(stub.applyCalls, hasLength(1));
      expect(stub.applyCalls.single.tx, isNull);
      print('SEAM|apply-tx-outside|tx-null|direct apply passes no '
          'ApplyTransactionScope');
    });

    test('a direct apply on a Cell.state runs the command function but does '
        'not change value', () async {
      final state = Cell.state<int>(initial: 5);
      final outcome = await state.cell.apply<int>(_command());
      expect(outcome, isA<ApplyAccepted<int>>());
      expect((outcome as ApplyAccepted<int>).result, 2);
      expect(state.cell.value, 5);
      print('SEAM|apply-direct-state|ApplyAccepted|apply runs the command '
          'function and returns its result; value is unchanged — apply is '
          'not the value mutation path');
    });
  });

  group('Cell.transaction on ValueCells', () {
    test('rollback changes nothing', () async {
      final a = Cell.state<int>(initial: 1);
      final b = Cell.state<int>(initial: 10);
      final tx = Cell.transaction();
      await tx.begin([a.cell, b.cell]);
      tx.update(a.cell, 2);
      tx.update(b.cell, 20);
      await tx.rollback();
      expect(a.cell.value, 1);
      expect(b.cell.value, 10);
      print('SEAM|transaction-rollback|pass|neither ValueCell changed');
    });

    test('commit changes both', () async {
      final a = Cell.state<int>(initial: 1);
      final b = Cell.state<int>(initial: 10);
      final tx = Cell.transaction();
      await tx.begin([a.cell, b.cell]);
      tx.update(a.cell, 2);
      tx.update(b.cell, 20);
      await tx.commit();
      expect(a.cell.value, 2);
      expect(b.cell.value, 20);
      print('SEAM|transaction-commit|pass|both ValueCells changed');
    });
  });

  group('Cell.transaction on a foreign implementer', () {
    test('records what commit actually invokes', () async {
      final a = Cell.state<int>(initial: 1);
      final stub = StubCell();
      final tx = Cell.transaction();
      await tx.begin([a.cell, stub]);
      tx.update(a.cell, 2);
      tx.update(stub, 99);

      Object? observed;
      try {
        await tx.commit();
      } catch (e) {
        observed = e;
      }
      print('SEAM|transaction-foreign-commit|observed|'
          '${observed.runtimeType}: $observed');
      print('SEAM|transaction-foreign-apply-calls|observed|'
          '${stub.applyCalls.length} (Cell.apply is not the commit path)');

      // The record: commit reaches `cell._nucleus.receptor` (library-private)
      // for a non-ValueCell, so an external implementer throws
      // NoSuchMethodError. `Cell.apply` is never called on the participant.
      expect(observed, isA<NoSuchMethodError>());
      expect(stub.applyCalls, isEmpty);
    });
  });
}
