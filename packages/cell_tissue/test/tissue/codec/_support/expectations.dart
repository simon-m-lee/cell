// Expected-outcome model for the codec matrix.
//
// The expectations encode the current baseline behavior.
// Every fix flips a named row here — the flipped row is
// the regression proof.

/// Expected strict-encode outcome.
sealed class ExpectedStrict {
  const ExpectedStrict();
}

/// Strict encode succeeds; [expectedSkipped] is the wire `__skipped__` set
/// (almost always empty in strict mode).
class StrictOk extends ExpectedStrict {
  final Set<String> expectedSkipped;
  const StrictOk({this.expectedSkipped = const {}});
}

/// Strict encode throws `TissueNucleusNotSerializable` naming [field].
class StrictThrows extends ExpectedStrict {
  final String field;
  const StrictThrows(this.field);
}

/// Expected lenient-encode outcome.
sealed class ExpectedLenient {
  const ExpectedLenient();
}

/// Lenient encode succeeds; [expectedSkipped] is the wire `__skipped__` set.
class LenientOk extends ExpectedLenient {
  final Set<String> expectedSkipped;
  const LenientOk({this.expectedSkipped = const {}});
}

/// Lenient encode still throws (structural corruption).
class LenientThrows extends ExpectedLenient {
  const LenientThrows();
}

/// Expected decode outcome (strict and lenient).
sealed class ExpectedDecode {
  const ExpectedDecode();
}

/// Decode succeeds; [expectedSkipped] names the `decode`-side skip entries
/// surfaced via `onSkipped` / `skippedReport` in lenient mode.
class DecodeOk extends ExpectedDecode {
  final Set<String> expectedSkipped;
  const DecodeOk({this.expectedSkipped = const {}});
}

/// Decode throws `TissueNucleusDecodeError`; [field] is checked when the
/// error identifies a wire field.
class DecodeThrows extends ExpectedDecode {
  final String? field;
  const DecodeThrows([this.field]);
}
