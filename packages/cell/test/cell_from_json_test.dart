// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

/// A side-effect-free command target for behavioural rule checks.
Object? _noop([Object? arg]) => 'ok';

/// A rule that allows everything (used as a registered / override rule).
TestCell allowRule() => TestCell<Cell>((v, {host, arguments, user}) => true);

/// A minimal tissue wire (`__nucleus__: 1.0.0`).
Map<String, dynamic> tissueWire({
  String kind = 'list',
  String testRuleTag = 'allowAll',
  Object? context,
  String? bind,
  Object? user,
  String synapses = 'enabled',
}) =>
    {
      '__nucleus__': '1.0.0',
      'kind': kind,
      'config': {
        'container': 'growableTrue',
        'capacity': null,
        'synapses': synapses,
      },
      'elements': <dynamic>[],
      'governance': {
        'testRule': {'tag': testRuleTag},
        'context': context ?? {'__system__': true},
        'bind': bind,
      },
      'user': user,
    };

/// A wire with [key] removed from its governance block.
Map<String, dynamic> wireWithoutGovernanceKey(String key) {
  final wire = tissueWire();
  (wire['governance'] as Map).remove(key);
  return wire;
}

/// A wire whose governance [key] is replaced with [value].
Map<String, dynamic> wireWithGovernanceValue(String key, Object? value) {
  final wire = tissueWire();
  (wire['governance'] as Map)[key] = value;
  return wire;
}

/// Asserts that [build] throws [CellDecodeError] with the given [field] in
/// both strict and lenient modes — and that no `TypeError`/`StateError` ever
/// leaks.
void expectCellDecodeError(Map<String, dynamic> Function() build,
    {required String field}) {
  for (final lenient in [false, true]) {
    Object? caught;
    try {
      Cell.fromJson(build(), lenient: lenient);
      fail('expected CellDecodeError(field: $field) in '
          '${lenient ? 'lenient' : 'strict'} mode');
    } catch (e) {
      caught = e;
    }
    expect(caught, isA<CellDecodeError>(),
        reason: 'lenient=$lenient field=$field');
    expect((caught as CellDecodeError).field, field);
    expect(caught, isNot(isA<TypeError>()));
    expect(caught, isNot(isA<StateError>()));
  }
}

/// Runs [_noop] through the cell's apply gateway and returns the outcome.
Future<ApplyOutcome<Object?>> applyNoop(Cell cell) async =>
    cell.command(_noop).arg(1).run<Object?>();

void main() {
  setUp(() => CellNucleusGovernanceRegistry.forceReset());

  group('demotion — happy path per kind', () {
    for (final kind in ['list', 'set', 'map', 'queue', 'value']) {
      test('kind $kind demotes to a plain Cell', () async {
        final rule = allowRule();
        CellNucleusGovernanceRegistry.register('k', rule);
        final cell =
            Cell.fromJson(tissueWire(kind: kind, testRuleTag: 'registered:k'));
        expect(cell, isA<Cell>());
        // A plain Cell has no collection surface — a Tissue would be
        // Iterable.
        expect(cell, isNot(isA<Iterable<dynamic>>()));
        expect(cell.context, same(Context.system));
        expect(cell.id, isNotEmpty);
        // The registered rule was decoded: the apply gate accepts.
        expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
      });
    }
  });

  group('governance', () {
    test('allowAll decodes and accepts apply', () async {
      final cell = Cell.fromJson(tissueWire());
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('readOnly decodes and rejects apply', () async {
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'readOnly'));
      expect(await applyNoop(cell), isA<ApplyRejected<Object?>>());
    });

    test('a registered tag resolves through the governanceResolver', () async {
      final rule = allowRule();
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'registered:k'),
          governanceResolver: (tag) => tag == 'registered:k' ? rule : null);
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('a registered tag resolves through the registry alone', () async {
      final rule = allowRule();
      CellNucleusGovernanceRegistry.register('k', rule);
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'registered:k'));
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('a resolver returning null does not shadow the registry', () async {
      final rule = allowRule();
      CellNucleusGovernanceRegistry.register('k', rule);
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'registered:k'),
          governanceResolver: (_) => null);
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('strict mode throws for an unresolvable tag', () {
      expect(
        () => Cell.fromJson(tissueWire(testRuleTag: 'registered:missing')),
        throwsA(
            isA<CellDecodeError>().having((e) => e.field, 'field', 'testRule')),
      );
    });

    test('lenient mode falls back to readOnly and reports the skip', () async {
      final skipped = <String>[];
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'registered:missing'),
          lenient: true, onSkipped: skipped.addAll);
      expect(skipped, contains('testRule'));
      expect(await applyNoop(cell), isA<ApplyRejected<Object?>>());
    });

    test('lenient mode honours lenientFallbackTestRule', () async {
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'registered:missing'),
          lenient: true, lenientFallbackTestRule: TestCell.allowAll);
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('a missing testRule throws in both modes', () {
      expectCellDecodeError(() => wireWithoutGovernanceKey('testRule'),
          field: 'testRule');
    });

    test('a non-Map testRule throws in both modes', () {
      expectCellDecodeError(() => wireWithGovernanceValue('testRule', 1),
          field: 'testRule');
    });

    test('a non-String testRule tag throws in both modes', () {
      expectCellDecodeError(
          () => wireWithGovernanceValue('testRule', {'tag': 1}),
          field: 'testRule');
    });
  });

  group('context', () {
    test('__system__ decodes to Context.system', () {
      final cell = Cell.fromJson(tissueWire());
      expect(cell.context, same(Context.system));
    });

    test('a lineage payload decodes to a PulseContext', () {
      final lineage = PulseContextCodec.toJson(PulseContext.system);
      final cell = Cell.fromJson(tissueWire(context: lineage));
      expect(cell.context, isA<PulseContext>());
    });

    test('__context__ decodes recognized dimensions', () {
      final dimension = Ontology.values.first;
      final cell = Cell.fromJson(tissueWire(context: {
        '__context__': {dimension.name: 'x'},
      }));
      expect(cell.context, isNot(same(Context.system)));
      expect(cell.context[dimension], 'x');
    });

    test('unknown dimension names are skipped', () {
      final cell = Cell.fromJson(tissueWire(context: {
        '__context__': {'no-such-dimension': 1},
      }));
      expect(cell.context, isA<Context>());
    });

    test('a missing context throws in both modes', () {
      expectCellDecodeError(() => wireWithoutGovernanceKey('context'),
          field: 'context');
    });

    test('a non-Map context throws in both modes', () {
      expectCellDecodeError(() => wireWithGovernanceValue('context', 1),
          field: 'context');
    });

    test('an unsupported context encoding throws in both modes', () {
      expectCellDecodeError(() => tissueWire(context: {'__context__': 'x'}),
          field: 'context');
    });

    test('a context with non-string keys throws with a wrapped cause', () {
      for (final lenient in [false, true]) {
        Object? caught;
        try {
          Cell.fromJson(
              tissueWire(context: {
                '__system__': true,
                1: 'x',
              }),
              lenient: lenient);
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<CellDecodeError>());
        expect((caught! as CellDecodeError).field, 'context');
        expect((caught as CellDecodeError).cause, isNotNull);
      }
    });

    test('a malformed lineage payload throws with a wrapped cause', () {
      for (final lenient in [false, true]) {
        Object? caught;
        try {
          Cell.fromJson(tissueWire(context: {'lineage': 'bad'}),
              lenient: lenient);
        } catch (e) {
          caught = e;
        }
        expect(caught, isA<CellDecodeError>());
        expect((caught! as CellDecodeError).field, 'context');
        expect((caught as CellDecodeError).cause, isNotNull);
      }
    });
  });

  group('user and skip provenance', () {
    test('a plain user value decodes without reporting skips', () {
      final skipped = <String>[];
      final cell = Cell.fromJson(tissueWire(user: ['boot-42']),
          lenient: true, onSkipped: skipped.addAll);
      expect(cell, isA<Cell>());
      expect(skipped, isEmpty);
    });

    test('a marker-bearing skip wrapper is unwrapped and reported', () {
      final skipped = <String>[];
      final cell = Cell.fromJson(
          tissueWire(user: [
            'boot-42',
            {
              '__nucleus_skip__': true,
              'wire': ['receptor'],
              'decode': [
                {'field': 'testRule', 'reason': 'unresolved_reference'},
              ],
            },
          ]),
          lenient: true,
          onSkipped: skipped.addAll);
      expect(cell, isA<Cell>());
      expect(skipped, containsAll(['receptor', 'testRule']));
    });

    test('strict mode does not report skips', () {
      final skipped = <String>[];
      Cell.fromJson(
          tissueWire(user: [
            'boot-42',
            {
              '__nucleus_skip__': true,
              'wire': ['receptor'],
            },
          ]),
          onSkipped: skipped.addAll);
      expect(skipped, isEmpty);
    });

    test('a marker-less wire/decode shape is not unwrapped', () {
      final skipped = <String>[];
      final cell = Cell.fromJson(
          tissueWire(user: [
            'boot-42',
            {
              'wire': ['receptor'],
            },
          ]),
          lenient: true,
          onSkipped: skipped.addAll);
      expect(cell, isA<Cell>());
      // If the marker-less shape had been unwrapped, 'receptor' would have
      // been reported.
      expect(skipped, isEmpty);
    });

    test('top-level __skipped__ is surfaced via onSkipped', () {
      final skipped = <String>[];
      Cell.fromJson(tissueWire()..['__skipped__'] = ['testRule'],
          lenient: true, onSkipped: skipped.addAll);
      expect(skipped, contains('testRule'));
    });

    test('top-level __decode_skipped__ is surfaced via onSkipped', () {
      final skipped = <String>[];
      Cell.fromJson(
          tissueWire()
            ..['__decode_skipped__'] = [
              {'field': 'testRule', 'reason': 'unresolved_reference'},
            ],
          lenient: true,
          onSkipped: skipped.addAll);
      expect(skipped, contains('testRule'));
    });

    test('a non-List __skipped__ throws in both modes', () {
      expectCellDecodeError(() => tissueWire()..['__skipped__'] = 'x',
          field: '__skipped__');
    });

    test('a non-List __decode_skipped__ throws in both modes', () {
      expectCellDecodeError(() => tissueWire()..['__decode_skipped__'] = 'x',
          field: '__decode_skipped__');
    });
  });

  group('overrides', () {
    test('testRule override wins over the decoded rule', () async {
      final cell = Cell.fromJson(tissueWire(testRuleTag: 'readOnly'),
          testRule: allowRule());
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
    });

    test('context override wins over the decoded context', () {
      final override = Context.module('Auth');
      final cell = Cell.fromJson(tissueWire(), context: override);
      expect(cell.context, same(override));
    });

    test('bind override wins over the decoded bind', () async {
      final override = ValueCell<int>(initial: 1);
      final cell = Cell.fromJson(tissueWire(bind: 'missing'),
          bind: override, cellResolver: FunctionCellResolver((_) => null));
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      override.value = 2;
      expect(seen, contains(2));
    });

    test('a null bind keeps the decoded bind', () async {
      final upstream = ValueCell<int>(initial: 1);
      final cell = Cell.fromJson(tissueWire(bind: upstream.id),
          bind: null,
          cellResolver: FunctionCellResolver(
              (id) => id == upstream.id ? upstream : null));
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      upstream.value = 3;
      expect(seen, contains(3));
    });

    test('all four overrides apply together', () async {
      final overrideBind = ValueCell<int>(initial: 1);
      final overrideContext = Context.module('Auth');
      final cell = Cell.fromJson(
          tissueWire(kind: 'set', testRuleTag: 'readOnly', bind: 'missing'),
          cellResolver: FunctionCellResolver((_) => null),
          testRule: allowRule(),
          context: overrideContext,
          bind: overrideBind,
          user: ('override',));
      expect(cell.context, same(overrideContext));
      expect(await applyNoop(cell), isA<ApplyAccepted<Object?>>());
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      overrideBind.value = 9;
      expect(seen, contains(9));
    });
  });

  group('bind and synapses behaviour', () {
    test('a resolved bind relays upstream pulses', () async {
      final upstream = ValueCell<int>(initial: 1);
      final cell = Cell.fromJson(tissueWire(bind: upstream.id),
          cellResolver: FunctionCellResolver(
              (id) => id == upstream.id ? upstream : null));
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      upstream.value = 2;
      expect(seen, contains(2));
    });

    test('an unresolvable bind yields no link in both modes', () async {
      for (final lenient in [false, true]) {
        final upstream = ValueCell<int>(initial: 1);
        final cell = Cell.fromJson(tissueWire(bind: upstream.id),
            lenient: lenient, cellResolver: FunctionCellResolver((_) => null));
        final seen = <Object?>[];
        Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
        upstream.value = 2;
        expect(seen, isEmpty, reason: 'lenient=$lenient');
      }
    });

    test('synapses disabled silences egress even with a resolved bind',
        () async {
      final upstream = ValueCell<int>(initial: 1);
      final cell = Cell.fromJson(
          tissueWire(bind: upstream.id, synapses: 'disabled'),
          cellResolver: FunctionCellResolver(
              (id) => id == upstream.id ? upstream : null));
      final seen = <Object?>[];
      Cell.observe<Pulse>(source: cell, effect: (p) => seen.add(p.payload));
      upstream.value = 2;
      expect(seen, isEmpty);
    });
  });

  group('structural errors — no TypeError leak', () {
    test('missing __nucleus__', () {
      expectCellDecodeError(
          () => Map<String, dynamic>.from(tissueWire())..remove('__nucleus__'),
          field: '__nucleus__');
    });

    test('unsupported __nucleus__ version', () {
      expectCellDecodeError(() => tissueWire()..['__nucleus__'] = '2.0.0',
          field: '__nucleus__');
    });

    test('missing kind', () {
      expectCellDecodeError(
          () => Map<String, dynamic>.from(tissueWire())..remove('kind'),
          field: 'kind');
    });

    test('unknown kind', () {
      expectCellDecodeError(() => tissueWire(kind: 'unknown'), field: 'kind');
    });

    test('missing governance', () {
      expectCellDecodeError(
          () => Map<String, dynamic>.from(tissueWire())..remove('governance'),
          field: 'governance');
    });

    test('non-Map governance', () {
      expectCellDecodeError(() => tissueWire()..['governance'] = 1,
          field: 'governance');
    });

    test('non-String bind', () {
      expectCellDecodeError(() => wireWithGovernanceValue('bind', 1),
          field: 'bind');
    });

    test('missing testRule', () {
      expectCellDecodeError(() => wireWithoutGovernanceKey('testRule'),
          field: 'testRule');
    });

    test('non-Map testRule', () {
      expectCellDecodeError(() => wireWithGovernanceValue('testRule', 'x'),
          field: 'testRule');
    });

    test('non-String testRule tag', () {
      expectCellDecodeError(
          () => wireWithGovernanceValue('testRule', {'tag': []}),
          field: 'testRule');
    });

    test('missing context', () {
      expectCellDecodeError(() => wireWithoutGovernanceKey('context'),
          field: 'context');
    });

    test('non-Map context', () {
      expectCellDecodeError(() => wireWithGovernanceValue('context', []),
          field: 'context');
    });

    test('unsupported context encoding', () {
      expectCellDecodeError(() => tissueWire(context: {}), field: 'context');
    });

    test('non-List __skipped__', () {
      expectCellDecodeError(() => tissueWire()..['__skipped__'] = 1,
          field: '__skipped__');
    });

    test('non-List __decode_skipped__', () {
      expectCellDecodeError(() => tissueWire()..['__decode_skipped__'] = 1,
          field: '__decode_skipped__');
    });
  });
}
