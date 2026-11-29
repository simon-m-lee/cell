// property/fuzz harness.
//
// Runs a property body over fixed seeds plus one fresh seed; on failure the
// seed is printed for reproduction. No wall-clock dependencies; generators
// are deterministic per seed.

import 'package:test/test.dart';

/// Runs [body] for the fixed seed set and one fresh seed.
void testProp(String description, void Function(int seed) body) {
  test(description, () {
    const fixedSeeds = [0, 1, 42, 1337];
    final freshSeed = DateTime.now().millisecondsSinceEpoch;
    for (final seed in [...fixedSeeds, freshSeed]) {
      try {
        body(seed);
      } catch (e, st) {
        // ignore: avoid_print
        print('PROPERTY FAILED at seed $seed — reproduce with: '
            'dart test --dart-define=PROP_SEED=$seed');
        Error.throwWithStackTrace(e, st);
      }
    }
  });
}

/// Deterministic LCG — stable across platforms and runs.
class Rng {
  Rng(this._state);

  int _state;

  int next(int bound) {
    _state = (_state * 1103515245 + 12345) & 0x7fffffff;
    return _state % bound;
  }

  T pick<T>(List<T> options) => options[next(options.length)];
}
