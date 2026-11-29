// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

/// A top-level resolution function — proves `TissueResolver` accepts named
/// function references.
Cell? _resolveTopLevel(String id) => id == 'top' ? _topCell() : null;

final Map<String, Cell> _top = {};
Cell _topCell() => _top['top']!;

class _MyResolver extends TissueResolver {
  _MyResolver(super.fn);
}

void main() {
  setUp(() {
    TissueNucleusGovernanceRegistry.forceReset();
    _top['top'] = ValueCell<int>(initial: 1);
  });

  group('TissueResolver — class contract', () {
    test('TissueResolver is a CellResolver', () {
      final r = TissueResolver((id) => null);
      expect(r, isA<CellResolver>());
    });

    test('TissueResolver delegates to the wrapped function', () {
      final cell = _top['top']!;
      final r = TissueResolver((id) => id == 'a' ? cell : null);
      expect(r.resolveCell('a'), same(cell));
      expect(r.resolveCell('b'), isNull);
    });

    test('TissueResolver.call delegates to resolveCell', () {
      var calls = 0;
      final r = TissueResolver((id) {
        calls++;
        return null;
      });
      r('x');
      expect(calls, 1);
      r.call('y');
      expect(calls, 2);
    });

    test('TissueResolver can be constructed from a top-level function', () {
      final cell = _top['top']!;
      final r = TissueResolver(_resolveTopLevel);
      expect(r('top'), same(cell));
      expect(r('missing'), isNull);
    });

    test('TissueResolver can be subclassed', () {
      final cell = _top['top']!;
      final r = _MyResolver((id) => id == 'a' ? cell : null);
      expect(r, isA<TissueResolver>());
      expect(r('a'), same(cell));
      expect(r('b'), isNull);
    });
  });

  group('Widening proof — CellResolver accepted everywhere', () {
    Map<String, dynamic> listWireWithBind() =>
        TissueList<int>.of([1, 2, 3], bind: _top['top']).toJson();

    test('decodeTissueNucleus accepts FunctionCellResolver', () {
      final bind = _top['top']!;
      final wire = listWireWithBind();
      final nucleus = decodeTissueNucleus<int>(wire,
          cellResolver:
              FunctionCellResolver((id) => id == bind.id ? bind : null));
      expect(nucleus.bind, same(bind));
    });

    test('decodeTissueNucleus accepts TissueResolver', () {
      final bind = _top['top']!;
      final wire = listWireWithBind();
      final nucleus = decodeTissueNucleus<int>(wire,
          cellResolver: TissueResolver((id) => id == bind.id ? bind : null));
      expect(nucleus.bind, same(bind));
    });

    test('Tissue.fromJson accepts FunctionCellResolver', () {
      final bind = _top['top']!;
      final wire = listWireWithBind();
      final tissue = Tissue<int>.fromJson(wire,
          cellResolver:
              FunctionCellResolver((id) => id == bind.id ? bind : null));
      // The generic Tissue is kind-less (it cannot re-encode), but the
      // widened parameter compiles and the elements decode.
      expect(tissue, isA<Tissue<int>>());
      expect(tissue.toList(), [1, 2, 3]);
    });

    test('TissueList.fromJson accepts FunctionCellResolver', () {
      final bind = _top['top']!;
      final wire = listWireWithBind();
      final tissue = TissueList<int>.fromJson(wire,
          cellResolver:
              FunctionCellResolver((id) => id == bind.id ? bind : null));
      expect(tissue.toJson()['governance']['bind'], bind.id);
    });

    test('TissueSet.fromJson accepts FunctionCellResolver', () {
      final tissue = TissueSet<int>.fromJson(
          TissueSet<int>.from([1, 2]).toJson(),
          cellResolver: FunctionCellResolver((_) => null));
      expect(tissue.toList(), containsAll([1, 2]));
    });

    test('TissueMap.fromJson accepts FunctionCellResolver', () {
      final tissue = TissueMap<String, int>.fromJson(
          TissueMap<String, int>.from({'a': 1}).toJson(),
          cellResolver: FunctionCellResolver((_) => null));
      expect(tissue['a'], 1);
    });

    test('TissueQueue.fromJson accepts FunctionCellResolver', () {
      final tissue = TissueQueue<int>.fromJson(
          TissueQueue<int>.of([1]).toJson(),
          cellResolver: FunctionCellResolver((_) => null));
      expect(tissue.toList(), [1]);
    });

    test('TissueValue.fromJson accepts FunctionCellResolver', () {
      final tissue = TissueValue<int>.fromJson(TissueValue<int>(7).toJson(),
          cellResolver: FunctionCellResolver((_) => null));
      expect(tissue.value, 7);
    });

    test('one TissueResolver instance serves both factories', () {
      final bind = _top['top']!;
      final wire = listWireWithBind();
      final shared = TissueResolver((id) => id == bind.id ? bind : null);
      final nucleus = decodeTissueNucleus<int>(wire, cellResolver: shared);
      final tissue = TissueList<int>.fromJson(wire, cellResolver: shared);
      expect(nucleus.bind, same(bind));
      expect(tissue.toJson()['governance']['bind'], bind.id);
    });
  });

  group('Element and bind resolution under the new class', () {
    test('TissueResolver resolves Cell elements (list)', () {
      final cell = _top['top']!;
      final wire = TissueList<Cell>.of([cell]).toJson();
      final decoded = Tissue<Cell>.fromJson(wire,
          cellResolver: TissueResolver((id) => id == cell.id ? cell : null));
      // The generic Tissue projects elements to read-only deputies; the
      // resolved element carries the same id.
      expect(decoded.toList().single.id, cell.id);
    });

    test('TissueResolver resolves Map values', () {
      final cell = _top['top']!;
      final wire = TissueMap<String, Cell>.from({'a': cell}).toJson();
      final decoded = TissueMap<String, Cell>.fromJson(wire,
          cellResolver: TissueResolver((id) => id == cell.id ? cell : null));
      expect(decoded['a']!.id, cell.id);
    });

    test('TissueResolver resolves bind', () {
      final cell = _top['top']!;
      final wire = TissueList<int>.of([1], bind: cell).toJson();
      final decoded = TissueList<int>.fromJson(wire,
          cellResolver: TissueResolver((id) => id == cell.id ? cell : null));
      expect(decoded.toJson()['governance']['bind'], cell.id);
    });

    test('an unresolved Cell element becomes null (nullable E)', () {
      final wire = TissueList<Cell>.of([_top['top']!]).toJson();
      final decoded = Tissue<Cell?>.fromJson(wire,
          cellResolver: TissueResolver((_) => null));
      expect(decoded.toList(), [isNull]);
    });

    test('an unresolved Map value throws in strict, skips in lenient', () {
      final wire = TissueMap<String, Cell>.from({'a': _top['top']!}).toJson();
      expect(
        () => TissueMap<String, Cell>.fromJson(wire,
            cellResolver: TissueResolver((_) => null)),
        throwsA(isA<TissueNucleusDecodeError>()),
      );
      final decoded = TissueMap<String, Cell>.fromJson(wire,
          lenient: true, cellResolver: TissueResolver((_) => null));
      expect(decoded.isEmpty, isTrue);
    });

    test('an unresolved bind becomes null in both modes', () {
      final wire = TissueList<int>.of([1], bind: _top['top']).toJson();
      final strict = TissueList<int>.fromJson(wire,
          cellResolver: TissueResolver((_) => null));
      final lenient = TissueList<int>.fromJson(wire,
          lenient: true, cellResolver: TissueResolver((_) => null));
      expect(strict.toJson()['governance']['bind'], isNull);
      expect(lenient.toJson()['governance']['bind'], isNull);
    });
  });
}
