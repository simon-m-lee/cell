// `_encodeContext` must surface non-encodable dimension
// values as `TissueNucleusNotSerializable('context', ...)` instead of
// silently dropping them, while keeping the documented read-failure swallow.

@Tags(['codec'])
library;

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

/// A context whose dimension access throws — the documented "read failure"
/// case, which must stay a silent omission in both modes.
class ThrowingReadContext extends ContextBase {
  ThrowingReadContext() : super(const []);

  @override
  dynamic operator [](Governance dimension) =>
      throw StateError('dimension unreadable: ${dimension.name}');

  @override
  Context evolve(covariant GovernanceEntry? Function(Ontology evolvable) resolver,
      {Map<String, dynamic>? others}) =>
      this;
}

void main() {
  TissueList<int> withContext(Context context) {
    final nucleus = TissueListNucleus.create<int, TissueList<int>>(
        context: context);
    return TissueList.fromNucleus(nucleus, elements: [1]);
  }

  group("non-encodable context dimension", () {
    test('strict encode throws TissueNucleusNotSerializable("context")', () {
      final context = Context(constraints: {'closure': (Object o) => true});
      expect(
          () => withContext(context).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'context')));
    });

    test('lenient encode records context in __skipped__ and stays valid', () {
      final context = Context(constraints: {'closure': (Object o) => true});
      final wire = withContext(context).toJson(lenient: true);
      expect(wire['__skipped__'], contains('context'));
      expect(wire['governance']['context'], {'__system__': true});
      expect(() => decodeTissueNucleus(wire), returnsNormally);
    });

    test('PulseContext with a non-encodable payload throws in strict mode',
        () {
      final context = PulseContext(others: {'closure': (Object o) => true});
      expect(
          () => withContext(context).toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', 'context')));
    });

    test('PulseContext with a non-encodable payload skips in lenient mode',
        () {
      final context = PulseContext(others: {'closure': (Object o) => true});
      final wire = withContext(context).toJson(lenient: true);
      expect(wire['__skipped__'], contains('context'));
      expect(wire['governance']['context'], {'__system__': true});
      expect(() => decodeTissueNucleus(wire), returnsNormally);
    });

    test('a clean PulseContext encodes its lineage payload without throwing',
        () {
      final context = PulseContext(actor: 'matrix', reason: "matrix");
      final wire = withContext(context).toJson();
      expect(wire['governance']['context'], contains('lineage'));
      expect(() => decodeTissueNucleus(wire), returnsNormally);
    });

    test('Context.system still encodes as {"__system__": true}', () {
      final wire = withContext(Context.system).toJson();
      expect(wire['governance']['context'], {'__system__': true});
    });

    test('null dimension values are skipped, not treated as failures', () {
      final wire = withContext(Context(type: 'T')).toJson();
      final contextWire = wire['governance']['context'] as Map;
      expect((contextWire['__context__'] as Map).keys, contains('type'));
      expect((contextWire['__context__'] as Map).keys, isNot(contains('identity')));
    });

    test('a dimension whose access throws stays a silent omission (both modes)',
        () {
      final strict = withContext(ThrowingReadContext()).toJson();
      expect((strict['governance']['context'] as Map)['__context__'],
          isEmpty);

      final lenient = withContext(ThrowingReadContext()).toJson(lenient: true);
      expect(lenient['__skipped__'] ?? const [], isNot(contains('context')));
      expect((lenient['governance']['context'] as Map)['__context__'],
          isEmpty);
    });
  });
}
