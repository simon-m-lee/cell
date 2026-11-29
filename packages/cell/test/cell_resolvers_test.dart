// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

/// A live cell for the non-null return-path tests.
Cell liveCell() => Cell.governed(
      context: Context.system,
      receptor: Receptor.passThrough,
      testRule: TestCell.allowAll,
      synapses: Synapses.enabled,
      forceLock: false,
    );

/// A bare [CellResolver] subclass with a call counter.
class _CountingResolver extends CellResolver {
  int calls = 0;
  final Cell? result;

  _CountingResolver(this.result);

  @override
  Cell? resolveCell(String id) {
    calls++;
    return result;
  }
}

/// A tissue-shaped adapter: extends [CellResolver] without overriding [call].
class _TissueShapedAdapter extends CellResolver {
  final Cell? Function(String id) _resolve;

  _TissueShapedAdapter(this._resolve);

  @override
  Cell? resolveCell(String id) => _resolve(id);
}

void main() {
  group('CellResolver', () {
    test('a subclass implementing resolveCell resolves', () {
      final cell = liveCell();
      final resolver = _CountingResolver(cell);
      expect(resolver.resolveCell('id'), same(cell));
    });

    test('call delegates to resolveCell exactly once', () {
      final cell = liveCell();
      final resolver = _CountingResolver(cell);
      expect(resolver('id'), same(cell));
      expect(resolver.calls, 1);
      expect(resolver.call('id'), same(cell));
      expect(resolver.calls, 2);
    });

    test('a TissueResolver-shaped adapter is a CellResolver and inherits call',
        () {
      final cell = liveCell();
      final adapter = _TissueShapedAdapter((id) => id == 'a' ? cell : null);
      expect(adapter, isA<CellResolver>());
      // call is inherited — no override in the adapter.
      expect(adapter('a'), same(cell));
      expect(adapter.call('b'), isNull);
    });

    test('a null resolver short-circuits to null', () {
      // The pattern the codecs use; r may be null at the call site.
      Cell? callVia(CellResolver? r, String id) => r?.call(id);
      expect(callVia(null, 'id'), isNull);
    });

    test('a resolver returning null resolves nothing', () {
      final resolver = _CountingResolver(null);
      expect(resolver.call('missing'), isNull);
    });

    test(
        'the codec pattern cellResolver?.call(id) works with a FunctionCellResolver',
        () {
      final cell = liveCell();
      CellResolver? make(bool resolve) => resolve
          ? FunctionCellResolver((id) => cell)
          : FunctionCellResolver((_) => null);
      expect(make(true)?.call('bindId'), same(cell));
      expect(make(false)?.call('bindId'), isNull);
    });
  });

  group('FunctionCellResolver', () {
    test('delegates to the wrapped function', () {
      final cell = liveCell();
      final seenIds = <String>[];
      final resolver = FunctionCellResolver((id) {
        seenIds.add(id);
        return cell;
      });
      expect(resolver.resolveCell('x'), same(cell));
      expect(seenIds, ['x']);
    });

    test('is a CellResolver', () {
      expect(FunctionCellResolver((_) => null), isA<CellResolver>());
    });

    test(
        'call is inherited from the base and invokes the wrapped function once',
        () {
      var calls = 0;
      final resolver = FunctionCellResolver((id) {
        calls++;
        return null;
      });
      expect(resolver('x'), isNull);
      expect(calls, 1);
    });

    test('a null return propagates', () {
      expect(FunctionCellResolver((_) => null)('x'), isNull);
    });

    test('a non-null return propagates identically', () {
      final cell = liveCell();
      expect(FunctionCellResolver((_) => cell)('x'), same(cell));
    });
  });
}
