// source-pattern guard: `TissueNucleusNotSerializable` must
// never be thrown inside an enclosing `catch (_)` block.
//
// The guard is un-skipped. A synthetic-snippet
// self-check keeps the detector provably non-vacuous even though the live
// source no longer contains the bug.

@Tags(['codec', 'guard'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Detects the swallowed-throw pattern, regex-first:
///
/// 1. A `throw TissueNucleusNotSerializable` directly inside a
///    `catch (_) { ... }` block span (the trivial regression shape), or
/// 2. The concrete swallowed-throw shape: the throw sits inside an
///    `on StateError { }` handler of an inner try whose *enclosing* try is
///    guarded by a `catch (_)`. Detection walks backward from each catch-all
///    to its indent-matched `try {` opener and looks for the throw inside an
///    `on StateError` block in that region.
///
/// If the codec is refactored so these regexes miss real cases, migrate to a
/// `package:analyzer` AST walk (the fallback if regexes miss real cases).
///
/// Returns the 1-based line of the offending throw, or `null`.
int? detectSwallowedNotSerializable(String source) {
  final lines = const LineSplitter().convert(source);

  // Shape 1: throw directly inside a catch-all block.
  final insideCatchAll = RegExp(
      r'\}\s*catch\s*\(\s*_\s*\)\s*\{[^}]*throw\s+TissueNucleusNotSerializable');
  for (final match in insideCatchAll.allMatches(source)) {
    return source.substring(0, match.start).split('\n').length;
  }

  // Shape 2: the swallowed-throw structure.
  final catchAll = RegExp(r'^(\s*)\}\s*catch\s*\(\s*_\s*\)\s*\{');
  final tryOpen = RegExp(r'^(\s*)try\s*\{');
  final onStateError = RegExp(r'^\s*\}\s*on\s+StateError\s*\{');
  final closer = RegExp(r'^\s*\}');
  for (var i = 0; i < lines.length; i++) {
    final catchMatch = catchAll.firstMatch(lines[i]);
    if (catchMatch == null) continue;
    final indent = catchMatch.group(1)!;
    // Find the try that this catch-all closes: the nearest preceding `try {`
    // opened at the same indent.
    for (var j = i - 1; j >= 0; j--) {
      final tryMatch = tryOpen.firstMatch(lines[j]);
      if (tryMatch == null || tryMatch.group(1) != indent) continue;
      var inOnStateError = false;
      for (var k = j + 1; k < i; k++) {
        if (onStateError.hasMatch(lines[k])) {
          inOnStateError = true;
          continue; // the closer regex would match this line's leading `}`
        }
        if (inOnStateError &&
            lines[k].contains('throw TissueNucleusNotSerializable')) {
          return k + 1;
        }
        if (inOnStateError && closer.hasMatch(lines[k])) {
          inOnStateError = false;
        }
      }
      break;
    }
  }
  return null;
}

void main() {
  final path = 'lib/src/codec/tissue_codec.dart'
      .replaceAll('/', Platform.pathSeparator);
  final source = File(path).readAsStringSync();

  test(
    'no TissueNucleusNotSerializable is swallowed by a catch-all',
    () {
      final offender = detectSwallowedNotSerializable(source);
      expect(offender, isNull,
          reason: 'TissueNucleusNotSerializable thrown inside `catch (_)` at '
              'line $offender.');
    },
  );

  test('detector self-check: recognizes the swallowed-throw pattern '
      'synthetically', () {
    // The live source no longer contains the swallowed-throw pattern, so
    // the detector is proven against a synthetic snippet instead.
    const snippet = '''
void f() {
  try {
    final value = context[dimension];
    if (value != null) {
      try {
        entries[dimension.name] = encode(value);
      } on StateError {
        throw TissueNucleusNotSerializable('context', nucleus);
      }
    }
  } catch (_) {}
}
''';
    expect(detectSwallowedNotSerializable(snippet), isNotNull,
        reason: 'the detector must recognize the swallowed-throw shape');
  });

  test('decoder casts all go through _castOrDecodeError (cast gate)', () {
    final decoderStart = source.indexOf('// Decoder internals');
    expect(decoderStart, isNot(-1),
        reason: 'decoder section marker must exist');
    final decoder = source.substring(decoderStart);
    // Safe casts inside the decoder section: `as dynamic` and `as Object?`
    // (they never throw). Everything else must go through
    // `_castOrDecodeError`.
    final safeCasts = RegExp(r' as (dynamic|Object\?)([,;)]|$)');
    final lines = const LineSplitter().convert(decoder);
    for (var i = 0; i < lines.length; i++) {
      final code = lines[i].split('//').first;
      for (final match in RegExp(r' as [A-Za-z_<>, ?]+').allMatches(code)) {
        expect(safeCasts.hasMatch(match.group(0)!), isTrue,
            reason: 'decoder cast "${match.group(0)}" at decoder line '
                '${i + 1} must be a _castOrDecodeError call (cast-gate '
                'contract)');
      }
    }
  });
}
