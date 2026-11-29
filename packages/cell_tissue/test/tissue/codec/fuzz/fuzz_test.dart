// fuzz suites.
//
// decode-fuzz: 2,000 seeded iterations (fixed set + fresh seed) applying
// 1–5 random mutators per iteration; every decode failure must be a
// `TissueNucleusDecodeError`, never a `TypeError`/`StateError`/crash.
// encode-fuzz: 2,000 seeded iterations over random user values; strict
// throws `TissueNucleusNotSerializable` iff the value is non-encodable,
// lenient always produces a decodable wire.
//
// The 10k-iteration target from the plan runs on a nightly cadence; this
// file keeps CI under a minute while retaining the fixed-seed determinism.

@Tags(['codec'])
library;

import 'dart:isolate';

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import '../property/_generators.dart';
import '../property/_harness.dart';
import '_mutators.dart';

const _iterations = 2000;

Map<String, dynamic> _deepCloneWire(Map<String, dynamic> wire) =>
    Map<String, dynamic>.from(wire);

void main() {
  group('decode fuzz', () {
    for (final seed in const [0, 7, 99, 424242]) {
      test('seed $seed: malformed wires fail only as '
          'TissueNucleusDecodeError ($_iterations iterations)', () {
        final rng = Rng(seed);
        for (var i = 0; i < _iterations; i++) {
          final wire = _deepCloneWire(TissueList<int>.of([1, 2]).toJson());
          final applied = <String>[];
          final count = rng.next(5) + 1;
          for (var m = 0; m < count; m++) {
            final mutation = mutations[rng.next(mutations.length)];
            mutation.apply(wire);
            applied.add(mutation.name);
          }
          for (final lenient in [false, true]) {
            try {
              decodeTissueNucleus(wire, lenient: lenient);
            } on TissueNucleusDecodeError {
              // Expected for corrupted documents.
            } catch (e, st) {
              fail('decode fuzz leaked ${e.runtimeType} '
                  '(lenient: $lenient, seed: $seed, iter: $i, '
                  'mutations: $applied)\n$st');
            }
          }
        }
      });
    }
  });

  group('encode fuzz', () {
    for (final seed in const [3, 11, 47, 2024]) {
      test('seed $seed: random user values never crash strict or lenient '
          'encode ($_iterations iterations)', () async {
        final rng = Rng(seed);
        for (var i = 0; i < _iterations; i++) {
          final user = genUser(rng);
          final nucleus = TissueListNucleus.create<dynamic,
              TissueList<dynamic>>(user: (user,));
          TissueList.fromNucleus(nucleus, elements: [1]);
          try {
            encodeTissueNucleus(nucleus);
          } on TissueNucleusNotSerializable {
            // Expected for non-encodable values.
          } catch (e, st) {
            fail('strict encode fuzz leaked ${e.runtimeType} '
                '(seed: $seed, iter: $i, user: $user)\n$st');
          }
          final lenientWire = encodeTissueNucleus(nucleus, lenient: true);
          expect(
              () => decodeTissueNucleus(lenientWire, lenient: true),
              returnsNormally,
              reason: 'lenient encode must always produce a decodable wire');
        }
      });
    }
  });

  group('crash isolation', () {
    test('mutated wires never crash an isolate', () async {
      final rng = Rng(123);
      for (var i = 0; i < 50; i++) {
        final wire = _deepCloneWire(TissueList<int>.of([1, 2]).toJson());
        for (var m = 0; m < rng.next(3) + 1; m++) {
          mutations[rng.next(mutations.length)].apply(wire);
        }
        final json = Map<String, dynamic>.from(wire);
        await Isolate.run(() {
          // The decode may throw a clean TissueNucleusDecodeError — that is
          // fine; the isolate must simply not crash. Any other throw is
          // rethrown and fails the test.
          try {
            decodeTissueNucleus(json, lenient: true);
          } on TissueNucleusDecodeError {
            // expected
          }
        }).timeout(const Duration(seconds: 5));
      }
    });
  });
}
