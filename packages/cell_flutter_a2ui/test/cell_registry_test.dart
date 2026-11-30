// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unwraps the `.cell` from a `Cell.state` handle once, so the
/// production API shape is not papered over in every test.
Cell asCell<T>(StateHandle<T> handle) => handle.cell;

void main() {
  group('CellRegistry', () {
    test('registers and looks up the same instance by type', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(registry.cell<int>('counter'), same(asCell(counter)));
    });

    test('tryCell hits and misses', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(registry.tryCell('counter'), same(asCell(counter)));
      expect(registry.tryCell('missing'), isNull);
    });

    test('contains, ids, length, and isEmpty match the map', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      final name = Cell.state<String>(initial: '');

      expect(registry.isEmpty, isTrue);
      expect(registry.length, 0);
      expect(registry.ids, isEmpty);

      registry.register('counter', asCell(counter));
      registry.register('name', asCell(name));

      expect(registry.isEmpty, isFalse);
      expect(registry.length, 2);
      expect(registry.contains('counter'), isTrue);
      expect(registry.contains('name'), isTrue);
      expect(registry.contains('missing'), isFalse);
      expect(registry.ids.toSet(), {'counter', 'name'});
    });

    test('a returned ids snapshot is unaffected by later registers', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      final Iterable<String> snapshot = registry.ids;
      registry.register('name', asCell(Cell.state<String>(initial: '')));

      expect(snapshot.toList(), ['counter']);
      expect(registry.ids.toSet(), {'counter', 'name'});
    });

    test('rejects an empty id', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);

      expect(() => registry.register('', asCell(counter)), throwsArgumentError);
    });

    test('rejects an id containing whitespace', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);

      expect(
        () => registry.register('a b', asCell(counter)),
        throwsArgumentError,
      );
    });

    test('rejects a second register of the same id', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(
        () => registry.register('counter', asCell(counter)),
        throwsA(isA<CellAlreadyRegisteredException>()),
      );
    });

    test('replace: true binds the new instance', () {
      final registry = CellRegistry();
      final first = Cell.state<int>(initial: 0);
      final second = Cell.state<int>(initial: 1);
      registry.register('counter', asCell(first));

      registry.register('counter', asCell(second), replace: true);

      expect(registry.cell<int>('counter'), same(asCell(second)));
    });

    test('unregister returns the cell and forgets the id', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(registry.unregister('counter'), same(asCell(counter)));
      expect(registry.contains('counter'), isFalse);
    });

    test('unregister miss returns null and does not throw', () {
      final registry = CellRegistry();

      expect(registry.unregister('missing'), isNull);
    });

    test('cell miss throws CellNotFoundException with the id', () {
      final registry = CellRegistry();

      expect(
        () => registry.cell<int>('missing'),
        throwsA(
          isA<CellNotFoundException>().having((e) => e.id, 'id', 'missing'),
        ),
      );
    });

    test('cell<String> on an int cell throws CellTypeException', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(
        () => registry.cell<String>('counter'),
        throwsA(isA<CellTypeException>()),
      );
    });

    test('anyCell returns non-ValueCell nodes without a type check', () {
      final registry = CellRegistry();
      final gate = Cell.ingress<int>();
      registry.register('gate', gate.cell);

      expect(registry.anyCell('gate'), same(gate.cell));
      expect(
        () => registry.cell<int>('gate'),
        throwsA(isA<CellTypeException>()),
      );
    });

    test('dispose empties the registry and later registers work', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      registry.dispose();

      expect(registry.isEmpty, isTrue);
      expect(registry.length, 0);
      expect(registry.contains('counter'), isFalse);

      final next = Cell.state<int>(initial: 1);
      registry.register('counter', asCell(next));
      expect(registry.cell<int>('counter'), same(asCell(next)));
    });

    test('dispose twice does not throw', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      registry.dispose();
      registry.dispose();
    });
  });

  group('CellRegistry.emitString', () {
    test('delivers the string to observers of the ingress cell', () {
      final registry = CellRegistry();
      final gate = Cell.ingress<String>();
      final received = <String>[];
      final observer = Cell.observe<Pulse<String>>(
        source: gate.cell,
        effect: (pulse) => received.add(pulse.payload ?? ''),
      );
      addTearDown(observer.stop);
      registry.register('commands', gate.cell);

      registry.emitString('commands', 'increment');

      expect(received, ['increment']);
    });

    test('missing id throws CellNotFoundException', () {
      final registry = CellRegistry();

      expect(
        () => registry.emitString('missing', 'x'),
        throwsA(
          isA<CellNotFoundException>().having((e) => e.id, 'id', 'missing'),
        ),
      );
    });

    test('a state cell is not an ingress and throws CellTypeException', () {
      final registry = CellRegistry();
      final counter = Cell.state<int>(initial: 0);
      registry.register('counter', asCell(counter));

      expect(
        () => registry.emitString('counter', 'x'),
        throwsA(isA<CellTypeException>()),
      );
    });
  });
}
