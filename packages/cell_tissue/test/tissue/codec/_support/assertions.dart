// Assertion helpers shared by every matrix test.

import 'package:cell_tissue/cell_tissue.dart';
import 'package:test/test.dart';

import 'expectations.dart';
import 'fixtures.dart';
import 'world.dart';

/// Asserts the strict-encode expectation of [f].
void expectStrictEncode(Fixture f) {
  switch (f.strictEncode) {
    case StrictOk(:final expectedSkipped):
      final wire = f.tissue.toJson();
      expect(wire['__skipped__'] ?? const <String>[],
          unorderedEquals(expectedSkipped));
    case StrictThrows(:final field):
      expect(
          () => f.tissue.toJson(),
          throwsA(isA<TissueNucleusNotSerializable>()
              .having((e) => e.field, 'field', field)));
  }
}

/// Asserts the lenient-encode expectation of [f].
void expectLenientEncode(Fixture f) {
  switch (f.lenientEncode) {
    case LenientOk(:final expectedSkipped):
      final wire = f.tissue.toJson(lenient: true);
      expect(wire['__skipped__'] ?? const <String>[],
          unorderedEquals(expectedSkipped));
    case LenientThrows():
      expect(() => f.tissue.toJson(lenient: true), throwsA(anything));
  }
}

/// Encodes [f] strictly and returns the wire. Only valid for fixtures whose
/// strict-encode expectation is [StrictOk].
Map<String, dynamic> strictWireOf(Fixture f) {
  assert(f.strictEncode is StrictOk,
      'strictWireOf requires a StrictOk fixture: ${f.name}');
  return f.tissue.toJson();
}

/// The wire used for decode-side assertions. Fixtures whose strict encode
/// throws (invalid elements) have no strict wire — their lenient wire is the
/// decodable document, exactly as the codec contract states.
Map<String, dynamic> wireForDecode(Fixture f) =>
    f.strictEncode is StrictOk ? strictWireOf(f) : f.tissue.toJson(lenient: true);

/// Asserts the strict-decode expectation of [f] against its decodable wire.
void expectStrictDecode(Fixture f, CodecWorld world) {
  final wire = wireForDecode(f);
  switch (f.strictDecode) {
    case DecodeOk():
      final decoded = decodeTissueNucleus(wire,
          cellResolver: world.resolver, governanceResolver: world.governance);
      expect(decoded, isNotNull);
    case DecodeThrows(:final field):
      final matcher = field == null
          ? isA<TissueNucleusDecodeError>()
          : isA<TissueNucleusDecodeError>()
              .having((e) => e.field, 'field', field);
      expect(
          () => decodeTissueNucleus(wire,
              cellResolver: world.resolver, governanceResolver: world.governance),
          throwsA(matcher));
  }
}

/// Asserts the lenient-decode expectation of [f] against its own lenient wire.
void expectLenientDecode(Fixture f, CodecWorld world) {
  final wire = f.tissue.toJson(lenient: true);
  switch (f.lenientDecode) {
    case DecodeOk(:final expectedSkipped):
      final reported = <String>[];
      final decoded = decodeTissueNucleus(wire,
          cellResolver: world.resolver,
          governanceResolver: world.governance,
          lenient: true,
          onSkipped: reported.addAll);
      expect(decoded, isNotNull);
      expect(reported.toSet(), unorderedEquals(expectedSkipped));
    case DecodeThrows():
      expect(
          () => decodeTissueNucleus(wire,
              cellResolver: world.resolver,
              governanceResolver: world.governance,
              lenient: true),
          throwsA(isA<TissueNucleusDecodeError>()));
  }
}

/// Byte identity `encode(decode(encode(t))) == encode(t)` in both modes.
///
/// The comparison uses `canonicalJsonEncode` so map iteration order cannot
/// cause false failures. For fixtures where [Fixture.byteIdentityHolds] is
/// `false` (positional-record users) only the re-decode shape is asserted.
void expectByteIdentity(Fixture f, CodecWorld world) {
  final w1 = wireForDecode(f);
  final n1 = decodeTissueNucleus(w1,
      cellResolver: world.resolver, governanceResolver: world.governance);
  final w2 = encodeTissueNucleus(n1);

  final wl1 = f.tissue.toJson(lenient: true);
  final nl1 = decodeTissueNucleus(wl1,
      cellResolver: world.resolver,
      governanceResolver: world.governance,
      lenient: true);
  final wl2 = encodeTissueNucleus(nl1, lenient: true);

  if (f.byteIdentityHolds) {
    expect(canonicalJsonEncode(w2), canonicalJsonEncode(w1),
        reason: 'strict byte identity: ${f.name}');
    expect(canonicalJsonEncode(wl2), canonicalJsonEncode(wl1),
        reason: 'lenient byte identity: ${f.name}');
  } else {
    // Documented limitation: positional records decode as List, so the
    // re-encode differs. Pin only that both directions re-decode cleanly.
    expect(n1, isNotNull);
    expect(nl1, isNotNull);
  }
}

/// Decode→re-encode round trip: the decoded nucleus must re-encode without
/// throwing and re-decode without throwing.
void expectDecodeRoundTrip(Fixture f, CodecWorld world) {
  final wire = wireForDecode(f);
  final decoded = decodeTissueNucleus(wire,
      cellResolver: world.resolver, governanceResolver: world.governance);
  final again = encodeTissueNucleus(decoded);
  expect(
      () => decodeTissueNucleus(again,
          cellResolver: world.resolver, governanceResolver: world.governance),
      returnsNormally);
}

/// Runs the full assertion battery for one fixture.
void expectAll(Fixture f, CodecWorld world) {
  expectStrictEncode(f);
  expectLenientEncode(f);
  expectStrictDecode(f, world);
  expectLenientDecode(f, world);
  expectByteIdentity(f, world);
  expectDecodeRoundTrip(f, world);
}
