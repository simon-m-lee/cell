// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

part of '../../cell_tissue.dart';

/// The canonical wire version produced (and accepted) by this codec.
const String _kTissueNucleusWireVersion = '1.0.0';

/// Wire versions this decoder accepts. Today the only produced version
/// is [_kTissueNucleusWireVersion]; a future multi-version decoder can
/// range-check here.
const Set<String> _kTissueNucleusWireVersions = {'1.0.0'};

/// The nucleus kinds the codec dispatches on.
const Set<String> _kTissueNucleusKinds = {
  'list',
  'set',
  'map',
  'queue',
  'value'
};

/// Default traversal depth limit for encode and decode. A safety
/// valve against stack overflow, not a hard guarantee: platform stack sizes
/// vary, so the limit protects against pathological input, not against an
/// adversarial `maxDepth` override.
const int _kDefaultMaxDepth = 1000;

/// Encode-time traversal context: tracks visited containers (cycle
/// detection) and the current recursion depth.
class _EncodeContext {
  final Set<Object> seen = HashSet<Object>.identity();
  final int maxDepth;
  int depth = 0;
  _EncodeContext(this.maxDepth);
}

/// Decode-time traversal context: bounds recursion depth and carries
/// the field name for accurate error attribution.
class _DecodeContext {
  final int maxDepth;
  final String field;
  int depth = 0;
  _DecodeContext(this.maxDepth, this.field);
}

/// A nucleus cannot be serialised because it carries a field with no honest
/// wire representation.
///
/// ### When to use
/// Catch it around `nucleus.toJson()` / [encodeTissueNucleus]. The [field] names the
/// offender: `'receptor'`, `'testRule'`, `'policy'`, `'elements'`,
/// `'container'`, `'context'`, `'bind'`, or `'user'`. [nucleus] is the nucleus
/// that carried the field.
///
/// ### Non-obvious
/// [toString] names the escape hatch (`lenient: true`) so a caller who hits
/// the error learns the parameter name from the message.
class TissueNucleusNotSerializable implements Exception {
  /// The offending field.
  final String field;

  /// The nucleus whose field was non-serializable.
  final TissueNucleus<dynamic> nucleus;

  /// Creates an error naming [field] on [nucleus].
  const TissueNucleusNotSerializable(this.field, this.nucleus);
  @override
  String toString() => 'TissueNucleusNotSerializable: nucleus carries $field. '
      'Pass lenient: true to encodeTissueNucleus to substitute a safe default.';
}

/// A nucleus JSON record cannot be decoded.
///
/// ### When to use
/// Catch it around `TissueNucleusXxx.fromJson` / [decodeTissueNucleus]. **Every**
/// decoder failure is a [TissueNucleusDecodeError] — structural corruption,
/// unresolvable references, malformed element shapes, mismatched `E`, and
/// non-string map keys all funnel here; `TypeError` is never leaked.
/// [message] names the decode problem; [cause] carries the underlying error
/// when one exists; [field] names the offending wire field when one is
/// identifiable.
class TissueNucleusDecodeError implements Exception {
  /// The decode problem, in human-readable form.
  final String message;

  /// The underlying error that caused the decode failure, when one exists.
  final Object? cause;

  /// The wire field that could not be decoded, when identifiable.
  final String? field;

  /// Creates an error carrying [message], an optional [cause], and the
  /// optional wire [field].
  const TissueNucleusDecodeError(this.message, {this.cause, this.field});

  @override
  String toString() => 'TissueNucleusDecodeError: $message';
}

/// Encodes [nucleus] to its canonical JSON wire form.
///
/// ## Strict mode (default)
///
/// When [lenient] is `false`, throws [TissueNucleusNotSerializable] on the first
/// field that cannot be honestly reconstructed: a custom receptor, a
/// non-registered test rule, an [EphemeralPolicy], a custom container, a
/// non-JSON-encodable context dimension, a `Cell` element with an empty `id`,
/// or a non-JSON-encodable element / user value. The error names the field.
///
/// ## Lenient mode
///
/// When [lenient] is `true`, suppresses [TissueNucleusNotSerializable]. For each
/// non-serializable field a safe, fail-closed default is substituted and the
/// field name is recorded in the encoded JSON's `__skipped__` array (sorted,
/// present iff a substitution occurred). The result is always valid canonical
/// JSON that decodes in strict or lenient mode.
///
/// A nucleus produced by a prior lenient decode carries skip provenance in
/// its `user` wrapper; re-encoding re-emits both `__skipped__` and
/// `__decode_skipped__` so the forensic trail survives
/// `decode → encode → decode` cycles.
///
/// ## Security default
///
/// [lenientFallbackTestRule] is the rule used when [lenient] is `true` and
/// the nucleus carries an untaggable rule. It defaults to
/// [TestTissue.readOnly] — a **fail-closed** default that blocks mutations
/// on the reconstructed nucleus. Pass [TestTissue.allowAll] explicitly if you
/// accept the wider permission.
///
/// `maxDepth` bounds the nesting depth of `user`, `elements`, and `context`
/// values. Values deeper than `maxDepth` raise
/// [TissueNucleusNotSerializable] rather than risking stack overflow, and a
/// cyclic `List`/`Map` raises the same error. The default is 1000;
/// override only if you have a legitimate reason to serialize deeper
/// structures.
///
/// ### Round-trip
/// `decodeTissueNucleus(encodeTissueNucleus(t))` reproduces `t` to codec precision. Two
/// logically-equal nucleus produce the same bytes under
/// [canonicalJsonEncode].
///
/// ## Round-trip precision
///
/// `decodeTissueNucleus(encodeTissueNucleus(t))` reproduces `t` to codec
/// precision for all types **except positional records** (arity 1–3), which
/// are encoded as JSON arrays and decode as `List<dynamic>`. The record
/// shape is not preserved. If shape round-trip matters, encode records as
/// `Map<String, dynamic>` with explicit keys before assigning them to
/// `user`.
Map<String, dynamic> encodeTissueNucleus(
  TissueNucleus<dynamic> nucleus, {
  bool lenient = false,
  TestTissue<dynamic, Tissue<dynamic>> lenientFallbackTestRule =
      TestTissue.readOnly,
  int maxDepth = _kDefaultMaxDepth,
}) =>
    _encodeNucleusJson(nucleus,
        lenient: lenient,
        lenientFallbackTestRule: lenientFallbackTestRule,
        maxDepth: maxDepth,
        unmodifiable: false);

/// Library-private encode entry used by the `TissueXxxJson.toJson` extensions.
///
/// The read-only fact of an [UnmodifiableTissue] view lives on the *tissue*
/// type (`modifiable` is empty), not on its nucleus — the view nucleus resolves
/// its rule through the principal. [unmodifiable] carries that fact across the
/// nucleus-only codec surface.
Map<String, dynamic> _encodeNucleusJson(
  TissueNucleus<dynamic> nucleus, {
  required bool lenient,
  required TestTissue<dynamic, Tissue<dynamic>> lenientFallbackTestRule,
  required bool unmodifiable,
  int maxDepth = _kDefaultMaxDepth,
}) {
  final skipped = <String>[];

  T guarded<T>(String field, T Function() check, T Function() fallback) {
    try {
      return check();
    } on TissueNucleusNotSerializable {
      if (!lenient) rethrow;
      skipped.add(field);
      return fallback();
    }
  }

  // 1. Kind — the shape dispatch drives every later step. A nucleus that is
  //    none of the five shapes fails here (strict) or falls back to the list
  //    shape (lenient).
  final kind = guarded('container', () => _kindOf(nucleus), () => 'list');

  // 2. receptor → the gate is a validation; passThrough is the decode
  //    default so no receptor field is emitted.
  guarded('receptor', () => _requireDefaultReceptor(nucleus),
      () => TissueReceptor.passThrough);

  // 3. ephemeralPolicy → never serialised.
  guarded('policy', () => _requireNoPolicy(nucleus), () => null);

  // 4. testRule → tag.
  final ruleTag = guarded(
      'testRule',
      () => _requireTaggedRule(nucleus, unmodifiable: unmodifiable),
      () => _tagOf(lenientFallbackTestRule) ?? 'readOnly');

  // 5. container → tag.
  final containerTag = guarded('container', () => _requireContainerTag(nucleus),
      () => _defaultContainerTag(kind));

  // 6. elements — per-element leniency.
  final elements = _encodeElements(nucleus, kind,
      lenient: lenient, skipped: skipped, maxDepth: maxDepth);

  // 7. context.
  final context = guarded(
      'context',
      () => _encodeContext(nucleus.context, nucleus, maxDepth: maxDepth),
      () => _encodeContext(Context.system, nucleus, maxDepth: maxDepth));

  // 8. bind.
  final bind =
      guarded('bind', () => _requireResolvableBind(nucleus), () => null);

  // 9. user.
  final user = guarded(
      'user',
      () => _encodeUserValue(nucleus.user, nucleus, maxDepth: maxDepth),
      () => null);

  // A decode wraps the user record as `(value:, __skipped__:)`; the wire
  // skip list is provenance, so it is re-emitted to keep
  // encode → decode → encode byte-identical.
  skipped.addAll(_wireSkippedOf(nucleus.user));
  // Decode-side provenance from a prior lenient decode is re-emitted on
  // its own wire key so it survives decode → encode → decode cycles.
  final decodeSkippedProvenance = _decodeSkippedOf(nucleus.user);

  final wire = <String, dynamic>{
    '__nucleus__': _kTissueNucleusWireVersion,
    'kind': kind,
    'config': {
      'container': containerTag,
      'capacity': _capacityOf(nucleus, kind),
      'synapses': _synapsesTag(nucleus.synapses),
    },
    'elements': elements,
    'governance': {
      'testRule': {'tag': ruleTag},
      'context': context,
      'bind': bind,
    },
    'user': user,
  };
  if (skipped.isNotEmpty) {
    final unique = skipped.toSet().toList()..sort();
    wire['__skipped__'] = unique;
  }
  if (decodeSkippedProvenance.isNotEmpty) {
    wire['__decode_skipped__'] = [
      for (final entry in decodeSkippedProvenance)
        {'field': entry, 'reason': 'unresolved_reference'},
    ];
  }
  return wire;
}

/// JSON serialisation surface for the generic [Tissue] interface.
///
/// The five concrete collections each expose their own more specific `toJson`
/// extension; this one covers custom tissues built through [Tissue.create] or
/// [Tissue.governed]. It routes through [_encodeNucleusJson] so the
/// tissue-level `Unmodifiable` fact is preserved on the wire.
extension TissueJson<E> on Tissue<E> {
  /// Encodes this tissue to its canonical JSON wire form.
  Map<String, dynamic> toJson({
    bool lenient = false,
    TestTissue<dynamic, Tissue<dynamic>> lenientFallbackTestRule =
        TestTissue.readOnly,
  }) =>
      _encodeNucleusJson(
        _nucleus,
        lenient: lenient,
        lenientFallbackTestRule: lenientFallbackTestRule,
        unmodifiable: this is UnmodifiableTissue,
      );
}

/// Decodes a nucleus from canonical JSON produced by [encodeTissueNucleus].
///
/// ## Strict mode (default)
///
/// When [lenient] is `false`, throws [TissueNucleusDecodeError] for any
/// unresolvable reference: a `registered:` tag with no governance resolver
/// (and no [TissueNucleusGovernanceRegistry] entry), or a Map key/value that cannot
/// be resolved via [cellResolver].
///
/// Malformed element shapes, mismatched [E], and non-string map keys raise
/// [TissueNucleusDecodeError] with `field: 'elements'`. All decoder failures
/// are [TissueNucleusDecodeError]; `TypeError` is never leaked.
///
/// Nesting deeper than `maxDepth` raises [TissueNucleusDecodeError] in
/// **both** strict and lenient modes — depth is structural, not a
/// missing reference. A cyclic caller-constructed map exhausts any finite
/// depth and fails the same way.
///
/// When [E] is concrete, every element is decoded as [E]; a mismatched
/// element raises `TissueNucleusDecodeError(field: 'elements')`. When [E] is
/// `dynamic`, elements are decoded without constraint and the resulting
/// nucleus is `TissueNucleusBase<dynamic, ...>`.
///
/// ```dart
/// final n = decodeTissueNucleus<int>(json, cellResolver: resolver);
/// // n is TissueNucleusBase<int, Iterable<int>, Tissue<int>>
/// print(n.container.store.first is int); // true
/// ```
///
/// ## Lenient mode
///
/// When [lenient] is `true`, suppresses [TissueNucleusDecodeError] **where the
/// document structure is sound** and only a reference is missing:
///
/// * An unresolved `registered:` tag falls back to
///   [lenientFallbackTestRule] (default [TestTissue.readOnly]).
/// * An unresolved Map key or value drops the entry.
/// * An unresolved `Cell` element in List/Set/Queue/Value becomes `null`
///   (also in strict mode — see [TissueNucleusCellResolver]).
///
/// **Lenient mode does not suppress structural corruption**: an unknown
/// `__nucleus__` version, an unknown `kind`, or malformed `elements` still
/// throws [TissueNucleusDecodeError]. A partial result from a corrupt document
/// would be fabricated, not partial.
///
/// ## The cellResolver parameter
///
/// [cellResolver] is any `CellResolver` from `package:cell`.
/// [TissueResolver] is the tissue-typed concrete subclass; the general
/// `FunctionCellResolver` adapter and custom `CellResolver` subclasses are
/// also accepted. One resolver instance can serve both this decoder and
/// `Cell.fromJson`'s `cellResolver:` parameter.
///
/// ## Round-trip precision
///
/// Positional records (arity 1–3) are encoded as JSON arrays and decode as
/// `List<dynamic>`; the record shape is not preserved. If shape round-trip
/// matters, encode records as `Map<String, dynamic>` with explicit keys.
///
/// ## On-skip reporting
///
/// [onSkipped] is invoked once, after decoding completes, with the list of
/// skipped field categories (wire entries first, then decode entries). It is
/// only invoked when [lenient] is `true` and at least one reference was
/// unresolved. The same information is recorded on the decoded nucleus's
/// `user` record and is readable as `user['__skipped__']` with distinct
/// `wire` and `decode` keys.
///
/// Both `wire` and `decode` provenance survive `decode → encode → decode`
/// cycles: the encoder re-emits `__skipped__` and — new in this release —
/// `__decode_skipped__`, a wire-additive array of
/// `{'field', 'reason'}` entries from a prior decode.
TissueNucleusBase<E, Iterable<E>, Tissue<E>> decodeTissueNucleus<E>(
  Map<String, dynamic> json, {
  CellResolver? cellResolver,
  TissueNucleusGovernanceResolver? governanceResolver,
  bool lenient = false,
  TestTissue<dynamic, Tissue<dynamic>> lenientFallbackTestRule =
      TestTissue.readOnly,
  void Function(List<String> skipped)? onSkipped,
  int maxDepth = _kDefaultMaxDepth,
}) {
  // 1. Structural checks — these always throw, in both modes.
  final version = json['__nucleus__'];
  if (version == null ||
      version is! String ||
      !_kTissueNucleusWireVersions.contains(version)) {
    throw TissueNucleusDecodeError(
        'missing or unsupported __nucleus__ version: $version '
        '(this codec accepts $_kTissueNucleusWireVersions)',
        field: '__nucleus__');
  }
  final kind = json['kind'];
  if (kind is! String || !_kTissueNucleusKinds.contains(kind)) {
    throw TissueNucleusDecodeError('unknown nucleus kind: $kind',
        field: 'kind');
  }

  // 2. Wire __skipped__ (from a lenient encode) is preserved for inspection.
  final wireSkipped = <String>[];
  final rawWireSkipped = json['__skipped__'];
  if (rawWireSkipped != null) {
    if (rawWireSkipped is! List) {
      throw TissueNucleusDecodeError('malformed __skipped__: expected an array',
          field: '__skipped__');
    }
    for (final entry in rawWireSkipped) {
      if (entry is String) wireSkipped.add(entry);
    }
  }

  // 2b. __decode_skipped__: provenance from a prior lenient decode.
  final preExistingDecodeSkipped = <String>[];
  final rawDecodeSkipped = json['__decode_skipped__'];
  if (rawDecodeSkipped != null) {
    if (rawDecodeSkipped is! List) {
      throw TissueNucleusDecodeError(
          'malformed __decode_skipped__: expected an array',
          field: '__decode_skipped__');
    }
    for (final entry in rawDecodeSkipped) {
      if (entry is Map && entry['field'] is String) {
        preExistingDecodeSkipped.add(entry['field'] as String);
      }
    }
  }

  // 3. Governance — only this can degrade in lenient mode.
  final gov = json['governance'];
  if (gov is! Map) {
    throw TissueNucleusDecodeError('missing or malformed governance',
        field: 'governance');
  }
  final skipped = <String>[];
  final testRule = _decodeRule(gov['testRule'], governanceResolver,
      lenient: lenient, fallback: lenientFallbackTestRule, skipped: skipped);
  final context = _decodeContext(gov['context'], maxDepth: maxDepth);
  final bindId = gov['bind'];
  if (bindId != null && bindId is! String) {
    throw TissueNucleusDecodeError('malformed bind: expected a cell id string',
        field: 'bind');
  }
  final bind = bindId is String ? cellResolver?.call(bindId) : null;

  // 4. Config.
  final config = json['config'];
  if (config is! Map) {
    throw TissueNucleusDecodeError('missing or malformed config',
        field: 'config');
  }
  final container = _containerOfTag(config['container'], kind);
  final capacity = _decodeCapacity(config['capacity'], kind);
  final synapses = _synapsesOf(config['synapses']);

  // 5. Elements — per-shape decode with lenient reference handling. The
  //    element type [E] is threaded through so typed decodes are real.
  final elements = _decodeElements<E>(json['elements'], kind,
      cellResolver: cellResolver,
      lenient: lenient,
      skipped: skipped,
      maxDepth: maxDepth);

  // 6. Construct.
  final decodedUser =
      _jsonDecodeValue(json['user'], ctx: _DecodeContext(maxDepth, 'user'));
  final nucleus = _instantiate<E>(kind,
      elements: elements,
      container: container,
      capacity: capacity,
      synapses: synapses,
      testRule: testRule,
      context: context,
      bind: bind,
      user: decodedUser,
      wireSkipped: wireSkipped,
      preExistingDecodeSkipped: preExistingDecodeSkipped,
      decodeSkipped: skipped);

  // 7. Surface wire-skipped + decode-skipped (including the accumulated
  //    history carried by __decode_skipped__).
  final allSkipped = <String>{
    ...wireSkipped,
    ...preExistingDecodeSkipped,
    ...skipped,
  }.toList();
  if (lenient && allSkipped.isNotEmpty) {
    onSkipped?.call(allSkipped);
  }
  // `_instantiate<E>` constructs `E`-typed nuclei, so this return is
  // honest — no cast.
  return nucleus;
}

// ─────────────────────────────────────────────────────────────────────────────
// Override helpers — shared by the five `fromJson` factories.
// ─────────────────────────────────────────────────────────────────────────────

/// Resolves the `testRule` override for a `fromJson` factory.
///
/// * [nucleusNullTestRule] → [TestTissue.allowAll] (explicit widening).
/// * `null` → the rule decoded from the JSON.
/// * Anything else → itself.
TestTissue<dynamic, Tissue<dynamic>> _resolveRuleOverride(
  Object? testRule,
  TestTissue<dynamic, Tissue<dynamic>> fromJson,
) {
  if (testRule == null) return fromJson;
  if (identical(testRule, nucleusNullTestRule)) return TestTissue.allowAll;
  return testRule as TestTissue<dynamic, Tissue<dynamic>>;
}

/// Resolves the `bind` override for a `fromJson` factory.
Cell? _resolveBindOverride(Object? bind, Cell? fromJson) {
  if (bind == null) return fromJson;
  if (identical(bind, nucleusNullBind)) return null;
  return bind as Cell;
}

/// Resolves the `container` override for a `fromJson` factory.
///
/// * `null` → the container decoded from the JSON (keep-from-wire).
/// * [nucleusNullContainer] → the framework default container for the wire
///   [kind] — the sentinel's documented reset semantics.
/// * Anything else → itself.
Container _resolveContainerOverride(
    Object? container, Container fromJson, String kind) {
  if (container == null) return fromJson;
  if (identical(container, nucleusNullContainer)) {
    return _containerOfDefaultTag(kind);
  }
  return container as Container;
}

/// Resolves the `user` override for a `fromJson` factory.
Object? _resolveUserOverride(Object? user, Object? fromJson) {
  if (user == null) return fromJson;
  if (identical(user, nucleusNullUser)) return null;
  return user;
}

// ─────────────────────────────────────────────────────────────────────────────
// Encoder internals
// ─────────────────────────────────────────────────────────────────────────────

/// The wire kind of [nucleus]. A nucleus that is none of the five shapes is
/// not serializable by shape.
String _kindOf(TissueNucleus<dynamic> nucleus) {
  if (nucleus is TissueListNucleus) return 'list';
  if (nucleus is TissueSetNucleus) return 'set';
  if (nucleus is TissueMapNucleus) return 'map';
  if (nucleus is TissueQueueNucleus) return 'queue';
  if (nucleus is TissueValueNucleus) return 'value';
  throw TissueNucleusNotSerializable('container', nucleus);
}

/// Fails unless the nucleus's receptor behaves as the pass-through default.
TissueReceptor<dynamic, dynamic> _requireDefaultReceptor(
    TissueNucleus<dynamic> nucleus) {
  final receptor = nucleus.receptor;
  if (_isPassThroughReceptor(receptor)) {
    return receptor;
  }
  throw TissueNucleusNotSerializable('receptor', nucleus);
}

/// Whether [receptor] is behaviourally the pass-through default. The
/// framework stores the default as either the `passThrough` singleton or an
/// empty-record `_TissueNucleusReceptor` clone, so identity alone is not enough.
bool _isPassThroughReceptor(Object? receptor) {
  if (identical(receptor, TissueReceptor.passThrough)) return true;
  if (receptor is _TissueReceptor && identical(receptor._record, ())) {
    return true;
  }
  return false;
}

/// Fails when the nucleus hosts an [EphemeralPolicy]. Policies are never
/// serialised. Every concrete nucleus extends
/// [TissueNucleusBase], so the policy check reads the private hosted policy
/// directly (a custom [TissueNucleus] implementation without the private
/// field simply has no policy to reject).
void _requireNoPolicy(TissueNucleus<dynamic> nucleus) {
  if (nucleus is TissueNucleusBase<dynamic, dynamic, dynamic> &&
      nucleus._hostedEphemeralPolicy != null) {
    throw TissueNucleusNotSerializable('policy', nucleus);
  }
}

/// The tag of [rule] — `allowAll`, `readOnly`, or `registered:<key>` via
/// [TissueNucleusGovernanceRegistry]. A composed `allowAll + rule` chain that
/// holds a single inner rule unwraps to the inner rule's tag (the allowAll
/// singleton is the identity element of `+`). Returns `null` for an
/// untaggable rule.
String? _tagOf(TestTissue<dynamic, Tissue<dynamic>> rule) {
  if (identical(rule, TestTissue.allowAll)) return 'allowAll';
  if (identical(rule, TestTissue.readOnly)) return 'readOnly';
  if (rule is _TestTissueAllowAll && rule._others.length == 1) {
    final inner = rule._others.single;
    if (identical(inner, TestTissue.allowAll)) return 'allowAll';
    if (identical(inner, TestTissue.readOnly)) return 'readOnly';
    final registered = TissueNucleusGovernanceRegistry.tagOf(
        inner as TestTissue<dynamic, Tissue<dynamic>>);
    if (registered != null) return 'registered:$registered';
    return null;
  }
  final registered = TissueNucleusGovernanceRegistry.tagOf(rule);
  if (registered != null) return 'registered:$registered';
  return null;
}

/// Fails unless the nucleus's rule carries a tag. An unmodifiable view
/// encodes as `readOnly` — its semantic fact — even when the view nucleus
/// resolves the rule through the principal. The `unmodifiable` fact lives on
/// the tissue type (an empty `modifiable` manifest), so the `toJson`
/// extensions pass it in; the bare [encodeTissueNucleus] entry cannot see it.
///
/// Unmodifiable-view semantics: `.unmodifiable` views carry **no local testRule**
/// — they inherit the source's rule through the principal chain, and the
/// `readOnly` wire fact is the documented flattening. A hand-built nucleus
/// that *owns* a local rule other than `readOnly` would silently lose
/// validation on the wire, so it fails closed: strict mode throws
/// [TissueNucleusNotSerializable] and lenient mode records `'testRule'` in
/// `__skipped__` (via the caller's `guarded`) and collapses to `readOnly`.
String _requireTaggedRule(TissueNucleus<dynamic> nucleus,
    {required bool unmodifiable}) {
  if (unmodifiable) {
    if (nucleus is TissueNucleusBase<dynamic, dynamic, dynamic>) {
      // A local testRule lives in `local.inheritable.testRule` when the
      // nucleus owns one (absent when it inherits through the principal
      // chain). Only a nucleus that OWNS a rule other than readOnly would
      // lose validation on the wire — that is the fail-closed case.
      final localRule = get<Object?>(() {
        final local = nucleus.record.local as dynamic;
        return local.inheritable.testRule;
      }, orElse: null);
      if (localRule != null && !identical(localRule, TestTissue.readOnly)) {
        throw TissueNucleusNotSerializable('testRule', nucleus);
      }
    }
    return 'readOnly';
  }
  final rule = nucleus.testRule;
  final tag = _tagOf(rule);
  if (tag == null) throw TissueNucleusNotSerializable('testRule', nucleus);
  return tag;
}

/// Fails unless the nucleus's container strategy has a wire tag.
String _requireContainerTag(TissueNucleus<dynamic> nucleus) {
  final container = nucleus.containerType;
  try {
    return _containerTagOf(container);
  } on StateError {
    throw TissueNucleusNotSerializable('container', nucleus);
  }
}

/// The wire tag of [container]; throws [StateError] for a custom strategy.
String _containerTagOf(Container container) {
  if (identical(container, Container.growableTrue) ||
      identical(container, Container.list)) {
    return 'growableTrue';
  }
  if (identical(container, Container.growableFalse)) return 'growableFalse';
  if (identical(container, Container.set)) return 'set';
  if (identical(container, Container.identitySet)) return 'identitySet';
  if (identical(container, Container.map)) return 'map';
  if (identical(container, Container.identityMap)) return 'identityMap';
  if (identical(container, Container.queue)) return 'queue';
  if (identical(container, Container.value)) return 'value';
  if (identical(container, Container.finalValue)) return 'finalValue';
  throw StateError('unknown container strategy: ${container.runtimeType}');
}

/// The framework default container tag for [kind].
String _defaultContainerTag(String kind) => switch (kind) {
      'list' => 'growableTrue',
      'set' => 'set',
      'map' => 'map',
      'queue' => 'queue',
      _ => 'value',
    };

/// Fails when the upstream bind has no resolvable id; returns `null` when
/// there is no bind.
String? _requireResolvableBind(TissueNucleus<dynamic> nucleus) {
  final bind = nucleus.bind;
  if (bind == null) return null;
  if (bind.id.isEmpty) throw TissueNucleusNotSerializable('bind', nucleus);
  return bind.id;
}

/// Encodes [context] through the pulse-context codec. [PulseContext]
/// instances use their native codec; every other [Context] snapshots its
/// resolved ontology dimensions.
///
/// Failure modes are deliberately asymmetric:
///
/// * A dimension whose **access throws** is silently omitted from the
///   snapshot — a read failure indicates the dimension is absent, not that
///   data is lost.
/// * A dimension whose **value** is not JSON-encodable throws
///   [TissueNucleusNotSerializable] on the `'context'` field — an encode
///   failure indicates honest data loss and must be surfaced.
///
/// A [PulseContextCodec.toJson] encode failure is normalized to the same
/// [TissueNucleusNotSerializable('context', ...)] so callers have a single
/// exception type to catch. The codec throws `StateError` and
/// `ArgumentError` for non-encodable values; other exceptions (e.g. a
/// `FormatException` for an unknown governance key) propagate unchanged.
Map<String, dynamic> _encodeContext(
    Context context, TissueNucleus<dynamic> nucleus,
    {required int maxDepth}) {
  if (context is PulseContext) {
    try {
      return Map<String, dynamic>.from(PulseContextCodec.toJson(context));
    } on TissueNucleusNotSerializable {
      rethrow;
    } on StateError {
      throw TissueNucleusNotSerializable('context', nucleus);
    } on ArgumentError {
      throw TissueNucleusNotSerializable('context', nucleus);
    }
  }
  if (identical(context, Context.system)) {
    return {'__system__': true};
  }
  final entries = <String, dynamic>{};
  for (final dimension in Ontology.values) {
    Object? value;
    try {
      value = context[dimension];
    } catch (_) {
      // Read failure: dimension absent from snapshot (documented).
      continue;
    }
    if (value == null) continue;
    try {
      entries[dimension.name] =
          _jsonEncodeValue(value, _EncodeContext(maxDepth));
    } on StateError {
      throw TissueNucleusNotSerializable('context', nucleus);
    }
  }
  return {'__context__': entries};
}

/// The capacity of [nucleus] when it is a queue, or `null` otherwise
/// (`-1` is omitted from the wire).
int? _capacityOf(TissueNucleus<dynamic> nucleus, String kind) {
  if (kind != 'queue') return null;
  final capacity = (nucleus as TissueQueueNucleus<dynamic>).capacity;
  return capacity == TestTissue.unlimitedLength ? null : capacity;
}

/// The wire tag of [synapses]: `'enabled'` or `'disabled'`.
///
/// [Synapses] is treated as a **closed enum** by the codec:
/// the framework itself stores a fresh `Synapses()` placeholder for enabled
/// nuclei, so identity against the `enabled` singleton is not a valid test.
/// Only the `disabled` singleton has a distinct tag; everything else is
/// enabled semantics and is encoded as `'enabled'`.
String _synapsesTag(Synapses synapses) =>
    identical(synapses, Synapses.disabled) ? 'disabled' : 'enabled';

/// Encodes the elements of [nucleus] per [kind].
///
/// Per-element failures are lenient per shape: one bad element does not
/// invalidate the whole collection. Returns the shape-specific wire payload
/// (`List<dynamic>`, `Map<String, dynamic>`, or a scalar).
Object? _encodeElements(TissueNucleus<dynamic> nucleus, String kind,
    {required bool lenient,
    required List<String> skipped,
    required int maxDepth}) {
  Object? encode(Object? element) {
    try {
      return _encodeElement(element, maxDepth);
    } on StateError {
      throw TissueNucleusNotSerializable('elements', nucleus);
    }
  }

  switch (kind) {
    case 'list':
    case 'set':
    case 'queue':
      final out = <dynamic>[];
      var anyDropped = false;
      for (final element in nucleus.container.store) {
        try {
          out.add(encode(element));
        } on TissueNucleusNotSerializable {
          if (!lenient) rethrow;
          anyDropped = true;
        }
      }
      if (anyDropped) skipped.add('elements');
      return out;
    case 'map':
      final map = nucleus.container.store as MapStore;
      final allStringKeys = map.entries.every((e) => e.key is String);
      if (allStringKeys) {
        final out = <String, dynamic>{};
        var anyDropped = false;
        for (final entry in map.entries) {
          try {
            out['${entry.key}'] = encode(entry.value);
          } on TissueNucleusNotSerializable {
            if (!lenient) rethrow;
            anyDropped = true;
          }
        }
        if (anyDropped) skipped.add('elements');
        return out;
      }
      final out = <dynamic>[];
      var anyDropped = false;
      for (final entry in map.entries) {
        try {
          out.add([encode(entry.key), encode(entry.value)]);
        } on TissueNucleusNotSerializable {
          if (!lenient) rethrow;
          anyDropped = true;
        }
      }
      if (anyDropped) skipped.add('elements');
      return out;
    case 'value':
      try {
        return encode((nucleus.container.store as ValueContainer).value);
      } on TissueNucleusNotSerializable {
        if (!lenient) rethrow;
        skipped.add('elements');
        return null;
      }
  }
  throw TissueNucleusDecodeError('unknown nucleus kind: $kind');
}

/// Encodes a single element: JSON primitives pass through, `Cell`s encode
/// as `{"__cell__": id}` references, everything else fails loudly.
/// Each element gets a fresh traversal context: cycles are detected
/// within one element, and shared-but-acyclic references across elements
/// remain encodable.
Object? _encodeElement(Object? element, int maxDepth) {
  if (element == null) return null;
  if (element is Cell) {
    if (element.id.isEmpty) {
      throw StateError('cell element with empty id: ${element.runtimeType}');
    }
    return {'__cell__': element.id};
  }
  return _jsonEncodeValue(element, _EncodeContext(maxDepth));
}

/// Marker key inside the decoder's skip-wrapper record. The wrapper is
/// `(value, {'__nucleus_skip__': true, 'wire': [...], 'decode': [...]})`.
const String _kSkipWrapperMarker = '__nucleus_skip__';

/// Whether [skipped] is the decoder's skip wrapper. The marked shape is
/// authoritative; the marker-less shape (a Map whose `wire` or `decode` value is
/// a List, no marker) is accepted for one minor version for backwards
/// compatibility. A user value like `{'wire': 1}` is therefore not mistaken
/// for a wrapper.
bool _isSkipWrapper(Object? skipped) {
  if (skipped is! Map) return false;
  if (skipped[_kSkipWrapperMarker] == true) return true;
  return skipped['wire'] is List || skipped['decode'] is List;
}

/// Encodes the nucleus `user` value. The decode-side positional wrapper
/// record `(value, skipped)` is unwrapped so decode → encode round-trips.
Object? _encodeUserValue(Object? user, TissueNucleus<dynamic> nucleus,
    {required int maxDepth}) {
  if (user == null) return null;
  if (user is (Object?, Object?)) {
    final dynamic record = user;
    try {
      final skipped = record.$2;
      if (_isSkipWrapper(skipped)) {
        return _encodeUserValue(record.$1 as Object?, nucleus,
            maxDepth: maxDepth);
      }
    } on NoSuchMethodError {
      // Not the codec wrapper — fall through to the loud failure.
    }
  }
  try {
    return _jsonEncodeValue(user, _EncodeContext(maxDepth));
  } on StateError {
    throw TissueNucleusNotSerializable('user', nucleus);
  }
}

/// The wire `__skipped__` list carried by a decoded user wrapper, if any.
List<String> _wireSkippedOf(Object? user) {
  if (user is! (Object?, Object?)) return const [];
  final dynamic record = user;
  try {
    final skipped = record.$2;
    if (_isSkipWrapper(skipped) && skipped['wire'] is List) {
      return (skipped['wire'] as List).whereType<String>().toList();
    }
  } on NoSuchMethodError {
    return const [];
  }
  return const [];
}

/// The decode-side skip fields carried by a decoded user wrapper, if any
/// (This provenance survives re-encode via `__decode_skipped__`).
List<String> _decodeSkippedOf(Object? user) {
  if (user is! (Object?, Object?)) return const [];
  final dynamic record = user;
  try {
    final skipped = record.$2;
    if (_isSkipWrapper(skipped) && skipped['decode'] is List) {
      return [
        for (final entry in (skipped['decode'] as List))
          if (entry is Map && entry['field'] is String)
            entry['field'] as String,
      ];
    }
  } on NoSuchMethodError {
    return const [];
  }
  return const [];
}

/// Deep-encodes [value] into a JSON-safe tree; throws [StateError] for
/// unsupported types, for a cycle (a `List` or `Map` reachable from itself),
/// and when the container nesting exceeds `ctx.maxDepth`. Positional records
/// (arity 1–3) encode as JSON arrays; named records and larger records are
/// not JSON-encodable.
///
/// Shared-but-acyclic references are allowed: the visited set is cleaned up
/// in `finally` after each container completes, so `[shared, shared]`
/// encodes both references. Only mutable containers are tracked — records
/// are immutable and can only cycle through a `List` or `Map`, which this
/// guard covers; tracking records would break legitimate shared records.
Object? _jsonEncodeValue(Object? value, [_EncodeContext? ctx]) {
  if (value == null) return null;
  if (value is String || value is num || value is bool) return value;
  if (value is List) {
    ctx ??= _EncodeContext(_kDefaultMaxDepth);
    if (ctx.depth >= ctx.maxDepth) {
      throw StateError('max depth exceeded: ${ctx.maxDepth}');
    }
    if (ctx.seen.contains(value)) {
      throw StateError('cyclic value: ${value.runtimeType}');
    }
    ctx.seen.add(value);
    ctx.depth++;
    try {
      return [for (final item in value) _jsonEncodeValue(item, ctx)];
    } finally {
      ctx.depth--;
      ctx.seen.remove(value);
    }
  }
  if (value is Map) {
    ctx ??= _EncodeContext(_kDefaultMaxDepth);
    if (ctx.depth >= ctx.maxDepth) {
      throw StateError('max depth exceeded: ${ctx.maxDepth}');
    }
    if (ctx.seen.contains(value)) {
      throw StateError('cyclic value: ${value.runtimeType}');
    }
    ctx.seen.add(value);
    ctx.depth++;
    try {
      return {
        for (final entry in value.entries)
          '${entry.key}': _jsonEncodeValue(entry.value, ctx),
      };
    } finally {
      ctx.depth--;
      ctx.seen.remove(value);
    }
  }
  if (value is DateTime) {
    final utc = value.toUtc();
    return DateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute,
            utc.second, utc.millisecond)
        .toIso8601String();
  }
  // Documented limitation: positional records (arity 1–3) encode as JSON
  // arrays and decode as `List<dynamic>`; the record shape is not preserved.
  // See the "Round-trip precision" sections of encode/decodeTissueNucleus.
  if (value is (Object?,)) {
    final dynamic record = value;
    return [_jsonEncodeValue(record.$1, ctx)];
  }
  if (value is (Object?, Object?)) {
    final dynamic record = value;
    return [
      _jsonEncodeValue(record.$1, ctx),
      _jsonEncodeValue(record.$2, ctx),
    ];
  }
  if (value is (Object?, Object?, Object?)) {
    final dynamic record = value;
    return [
      _jsonEncodeValue(record.$1, ctx),
      _jsonEncodeValue(record.$2, ctx),
      _jsonEncodeValue(record.$3, ctx),
    ];
  }
  throw StateError('not JSON-encodable: ${value.runtimeType}');
}

// ─────────────────────────────────────────────────────────────────────────────
// Decoder internals
// ─────────────────────────────────────────────────────────────────────────────

/// Resolves a governance `{"tag": ...}` record to a [TestTissue].
TestTissue<dynamic, Tissue<dynamic>> _decodeRule(
  Object? tagJson,
  TissueNucleusGovernanceResolver? governanceResolver, {
  required bool lenient,
  required TestTissue<dynamic, Tissue<dynamic>> fallback,
  required List<String> skipped,
}) {
  if (tagJson is! Map) {
    throw TissueNucleusDecodeError('missing or malformed testRule',
        field: 'testRule');
  }
  final tag = tagJson['tag'];
  if (tag is! String) {
    throw TissueNucleusDecodeError(
        'missing or malformed testRule tag: ${tag is Object ? tag : 'absent'} '
        '(expected a string)',
        field: 'testRule');
  }
  switch (tag) {
    case 'allowAll':
      return TestTissue.allowAll;
    case 'readOnly':
      return TestTissue.readOnly;
  }
  final resolved = governanceResolver?.call(tag) ??
      TissueNucleusGovernanceRegistry.lookup(tag);
  if (resolved != null) return resolved;
  if (lenient) {
    skipped.add('testRule');
    return fallback;
  }
  throw TissueNucleusDecodeError('unresolvable testRule tag: $tag',
      field: 'testRule');
}

/// Decodes a wire context record back to a [Context].
Context _decodeContext(Object? contextJson, {required int maxDepth}) {
  if (contextJson is! Map) {
    throw TissueNucleusDecodeError('missing or malformed context',
        field: 'context');
  }
  final Map<String, dynamic> map;
  try {
    map = Map<String, dynamic>.from(contextJson);
  } catch (e) {
    // A non-string key cannot become a `String` key without data loss.
    throw TissueNucleusDecodeError('malformed context',
        cause: e, field: 'context');
  }
  if (map['__system__'] == true) return Context.system;
  // A PulseContextCodec payload carries a `lineage` key.
  if (map.containsKey('lineage')) {
    try {
      return PulseContextCodec.fromJson(Map<String, Object?>.from(map));
    } catch (e) {
      throw TissueNucleusDecodeError('malformed context',
          cause: e, field: 'context');
    }
  }
  final entries = map['__context__'];
  if (entries is Map) {
    final governance = <GovernanceEntry<Ontology, dynamic>>[];
    for (final entry in entries.entries) {
      Ontology<dynamic>? dimension;
      for (final candidate in Ontology.values) {
        if (candidate.name == entry.key) {
          dimension = candidate;
          break;
        }
      }
      if (dimension != null) {
        // Normalize each context value through the depth-checked
        // decoder before handing it to Context.fromEntries.
        governance.add(GovernanceEntry<Ontology, dynamic>(
            dimension,
            _jsonDecodeValue<dynamic>(entry.value,
                ctx: _DecodeContext(maxDepth, 'context'))));
      }
    }
    try {
      return Context.fromEntries(governance);
    } catch (e) {
      throw TissueNucleusDecodeError('malformed context',
          cause: e, field: 'context');
    }
  }
  throw TissueNucleusDecodeError('unsupported context encoding',
      field: 'context');
}

/// The [Container] for a wire container tag, validated against [kind].
Container _containerOfTag(Object? tag, String kind) {
  final Container resolved;
  if (tag == null) {
    resolved = _containerOfDefaultTag(kind);
  } else {
    if (tag is! String) {
      throw TissueNucleusDecodeError('malformed container tag',
          field: 'container');
    }
    resolved = switch (tag) {
      'growableTrue' => Container.growableTrue,
      'growableFalse' => Container.growableFalse,
      'set' => Container.set,
      'identitySet' => Container.identitySet,
      'map' => Container.map,
      'identityMap' => Container.identityMap,
      'queue' => Container.queue,
      'value' => Container.value,
      'finalValue' => Container.finalValue,
      _ => throw TissueNucleusDecodeError('unknown container tag: $tag',
          field: 'container'),
    };
  }
  final valid = switch (kind) {
    'list' => identical(resolved, Container.growableTrue) ||
        identical(resolved, Container.growableFalse),
    'set' => identical(resolved, Container.set) ||
        identical(resolved, Container.identitySet),
    'map' => identical(resolved, Container.map) ||
        identical(resolved, Container.identityMap),
    'queue' => identical(resolved, Container.queue),
    _ => identical(resolved, Container.value) ||
        identical(resolved, Container.finalValue),
  };
  if (!valid) {
    throw TissueNucleusDecodeError(
        'container tag $tag does not match kind $kind',
        field: 'container');
  }
  return resolved;
}

/// The framework default [Container] for [kind].
Container _containerOfDefaultTag(String kind) => switch (kind) {
      'list' => Container.growableTrue,
      'set' => Container.set,
      'map' => Container.map,
      'queue' => Container.queue,
      'value' => Container.value,
      _ => Container.iterable,
    };

/// Decodes the queue capacity; non-queue kinds ignore the field. A queue
/// capacity must be `-1` (unlimited) or `>= 0`; anything smaller is
/// nonsensical and rejected.
int _decodeCapacity(Object? capacityJson, String kind) {
  if (kind != 'queue') return TestTissue.unlimitedLength;
  if (capacityJson == null) return TestTissue.unlimitedLength;
  if (capacityJson is! int) {
    throw TissueNucleusDecodeError('malformed capacity: expected an int',
        field: 'capacity');
  }
  if (capacityJson < TestTissue.unlimitedLength) {
    throw TissueNucleusDecodeError(
        'invalid capacity: $capacityJson (must be -1 for unlimited or >= 0)',
        field: 'capacity');
  }
  return capacityJson;
}

/// The [Synapses] for a wire tag; defaults to enabled.
Synapses _synapsesOf(Object? synapsesJson) {
  if (synapsesJson == null || synapsesJson == 'enabled') {
    return Synapses.enabled;
  }
  if (synapsesJson == 'disabled') return Synapses.disabled;
  throw TissueNucleusDecodeError('unknown synapses tag: $synapsesJson',
      field: 'synapses');
}

/// Decodes the shape-specific `elements` payload.
dynamic _decodeElements<E>(Object? elementsJson, String kind,
    {required CellResolver? cellResolver,
    required bool lenient,
    required List<String> skipped,
    required int maxDepth}) {
  switch (kind) {
    case 'list':
    case 'set':
    case 'queue':
      if (elementsJson == null) return <E>[];
      if (elementsJson is! List) {
        throw TissueNucleusDecodeError('malformed elements for kind: $kind',
            field: 'elements');
      }
      return [
        for (final raw in elementsJson)
          _decodeElement<E>(raw, kind,
              cellResolver: cellResolver,
              lenient: lenient,
              skipped: skipped,
              maxDepth: maxDepth),
      ];
    case 'map':
      if (elementsJson == null) return <MapEntry<dynamic, E>>[];
      if (elementsJson is Map) {
        final out = <MapEntry<dynamic, E>>[];
        for (final entry in elementsJson.entries) {
          try {
            out.add(MapEntry(
                _castOrDecodeError<String>(entry.key,
                    field: 'elements', detail: 'map key must be a string'),
                _decodeElement<E>(entry.value, kind,
                    cellResolver: cellResolver,
                    lenient: lenient,
                    skipped: skipped,
                    maxDepth: maxDepth)));
          } on TissueNucleusDecodeError {
            if (!lenient) rethrow;
            skipped.add('elements');
          }
        }
        return out;
      }
      if (elementsJson is List) {
        final out = <MapEntry<dynamic, E>>[];
        for (final raw in elementsJson) {
          if (raw is! List || raw.length != 2) {
            throw TissueNucleusDecodeError(
                'malformed map entry: expected [k, v]',
                field: 'elements');
          }
          try {
            final key = _decodeElement<dynamic>(raw[0], kind,
                cellResolver: cellResolver,
                lenient: lenient,
                skipped: skipped,
                maxDepth: maxDepth);
            final value = _decodeElement<E>(raw[1], kind,
                cellResolver: cellResolver,
                lenient: lenient,
                skipped: skipped,
                maxDepth: maxDepth);
            out.add(MapEntry(key, value));
          } on TissueNucleusDecodeError {
            if (!lenient) rethrow;
            skipped.add('elements');
          }
        }
        return out;
      }
      throw TissueNucleusDecodeError('malformed elements for kind: map',
          field: 'elements');
    case 'value':
      return _decodeElement<E>(elementsJson, kind,
          cellResolver: cellResolver,
          lenient: lenient,
          skipped: skipped,
          maxDepth: maxDepth);
  }
  throw TissueNucleusDecodeError('unknown nucleus kind: $kind', field: 'kind');
}

/// Decodes one element as [E]. A `{"__cell__": id}` reference resolves
/// through [cellResolver]; an unresolved cell is `null` for List/Set/Queue/
/// Value (both modes — a `null` that does not satisfy [E] raises
/// [TissueNucleusDecodeError]) and throws [TissueNucleusDecodeError] for Map
/// keys/values (strict rethrows, lenient skips the whole entry).
E _decodeElement<E>(Object? raw, String kind,
    {required CellResolver? cellResolver,
    required bool lenient,
    required List<String> skipped,
    required int maxDepth}) {
  if (raw is Map && raw.containsKey('__cell__')) {
    final id = raw['__cell__'];
    if (id is! String) {
      throw TissueNucleusDecodeError('malformed cell reference',
          field: 'elements');
    }
    final cell = cellResolver?.call(id);
    if (cell != null) {
      return _castOrDecodeError<E>(cell,
          field: 'elements', detail: 'resolved cell does not match E');
    }
    if (kind == 'map') {
      throw TissueNucleusDecodeError('unresolved cell reference: $id',
          field: 'elements');
    }
    return _castOrDecodeError<E>(null,
        field: 'elements', detail: 'unresolved cell becomes null, not E');
  }
  return _castOrDecodeError<E>(
      _jsonDecodeValue<E>(raw, ctx: _DecodeContext(maxDepth, 'elements')),
      field: 'elements',
      detail: 'element does not match E');
}

/// Deep-decodes a JSON tree into maps with string keys.
///
/// The `if (value is E) return value;` fast path short-circuits when [E] is
/// `dynamic` or `Object?`, meaning map keys are *not* normalized by this
/// function in those cases. This is correct because `jsonDecode` already
/// produces string-keyed maps and standard JSON containers; only callers who
/// construct the input `Map<String, dynamic>` manually from non-string-keyed
/// data need to normalize keys themselves before calling the codec.
///
/// The fast path still *traverses* containers (without allocating a
/// normalized copy) so the depth limit applies uniformly to typed and
/// untyped decodes; a cyclic caller-constructed map exhausts any finite
/// depth, so no separate cycle detector is needed.
///
/// A nested value that cannot become [E] raises
/// [TissueNucleusDecodeError] on `ctx.field` (never a `TypeError`).
/// Nesting deeper than `ctx.maxDepth` raises [TissueNucleusDecodeError] in
/// **both** strict and lenient modes — depth is structural, not a missing
/// reference.
Object? _jsonDecodeValue<E>(Object? value, {_DecodeContext? ctx}) {
  final fastPath = value is E;
  if (fastPath && value is! Map && value is! List) return value;
  if (value is Map) {
    ctx ??= _DecodeContext(_kDefaultMaxDepth, 'elements');
    if (ctx.depth >= ctx.maxDepth) {
      throw TissueNucleusDecodeError('max depth exceeded: ${ctx.maxDepth}',
          field: ctx.field);
    }
    ctx.depth++;
    try {
      if (fastPath) {
        for (final entry in value.entries) {
          _jsonDecodeValue<E>(entry.value, ctx: ctx);
        }
        return value;
      }
      return {
        for (final entry in value.entries)
          '${entry.key}': _castOrDecodeError<E>(
              _jsonDecodeValue<E>(entry.value, ctx: ctx),
              field: ctx.field,
              detail: 'nested value does not match E'),
      };
    } finally {
      ctx.depth--;
    }
  }
  if (value is List) {
    ctx ??= _DecodeContext(_kDefaultMaxDepth, 'elements');
    if (ctx.depth >= ctx.maxDepth) {
      throw TissueNucleusDecodeError('max depth exceeded: ${ctx.maxDepth}',
          field: ctx.field);
    }
    ctx.depth++;
    try {
      if (fastPath) {
        for (final item in value) {
          _jsonDecodeValue<E>(item, ctx: ctx);
        }
        return value;
      }
      return [
        for (final item in value) _jsonDecodeValue<E>(item, ctx: ctx),
      ];
    } finally {
      ctx.depth--;
    }
  }
  return _castOrDecodeError<E>(value,
      field: ctx?.field ?? 'elements', detail: 'value does not match E');
}

/// The single cast gate for decoder paths. Every decode-side cast goes
/// through here so a malformed document raises [TissueNucleusDecodeError]
/// — never a `TypeError`.
T _castOrDecodeError<T>(
  Object? value, {
  required String field,
  String? detail,
}) {
  if (value is T) return value;
  throw TissueNucleusDecodeError(
    detail ?? 'expected $T, got ${value.runtimeType}',
    field: field,
  );
}

/// Instantiates the decoded nucleus of the given [kind] with a fresh root
/// nucleus carrying the decoded semantic facts.
///
/// The shape-specific `TissueXxx.fromNucleus` call activates the nucleus and
/// commits the decoded [elements] into its physical storage; the tissue is
/// discarded and the (now storage-bearing) nucleus is returned.
///
/// The element type [E] is threaded through so the returned nucleus is honestly typed —
/// `TissueNucleusBase<E, Iterable<E>, Tissue<E>>`. The test rule's own type
/// parameters are not reconstructible from the wire, hence the dynamic
/// hand-off below.
TissueNucleusBase<E, Iterable<E>, Tissue<E>> _instantiate<E>(String kind,
    {required dynamic elements,
    required Container container,
    required int capacity,
    required Synapses synapses,
    required TestTissue<dynamic, Tissue<dynamic>> testRule,
    required Context context,
    required Cell? bind,
    required Object? user,
    required List<String> wireSkipped,
    required List<String> preExistingDecodeSkipped,
    required List<String> decodeSkipped}) {
  // Accumulated decode history (most recent last) survives re-encode.
  final effectiveUser = _decodedUserRecord(user,
      wire: wireSkipped,
      decode: [...preExistingDecodeSkipped, ...decodeSkipped]);
  switch (kind) {
    case 'list':
      final nucleus = TissueListNucleus.create<E, TissueList<E>>(
          container: container,
          testRule: testRule as dynamic,
          context: context,
          synapses: synapses,
          bind: bind,
          user: effectiveUser as dynamic);
      TissueList.fromNucleus(nucleus,
          elements: _castOrDecodeError<List<E>>(elements, field: 'elements'));
      return nucleus;
    case 'set':
      final nucleus = TissueSetNucleus.create<E, TissueSet<E>>(
          container: container,
          testRule: testRule as dynamic,
          context: context,
          synapses: synapses,
          bind: bind,
          user: effectiveUser as dynamic);
      TissueSet.fromNucleus(nucleus,
          elements: _castOrDecodeError<List<E>>(elements, field: 'elements'));
      return nucleus;
    case 'map':
      final nucleus =
          TissueMapNucleus.create<dynamic, E, TissueMap<dynamic, E>>(
              container: container,
              testRule: testRule as dynamic,
              context: context,
              synapses: synapses,
              bind: bind,
              user: effectiveUser as dynamic);
      TissueMap.fromNucleus(nucleus,
          entries: _castOrDecodeError<List<MapEntry<dynamic, E>>>(elements,
              field: 'elements'));
      return nucleus;
    case 'queue':
      final nucleus = TissueQueueNucleus.create<E, TissueQueue<E>>(
          capacity: capacity,
          container: container,
          testRule: testRule as dynamic,
          context: context,
          synapses: synapses,
          bind: bind,
          user: effectiveUser as dynamic);
      TissueQueue.fromNucleus(nucleus,
          elements: _castOrDecodeError<List<E>>(elements, field: 'elements'));
      return nucleus;
    case 'value':
      final nucleus = TissueValueNucleus.create<E, TissueValue<E>>(
          container: container,
          testRule: testRule as dynamic,
          context: context,
          synapses: synapses,
          bind: bind,
          user: effectiveUser as dynamic);
      TissueValue.fromNucleus(nucleus,
          value: _castOrDecodeError<E>(elements, field: 'elements'));
      return nucleus;
  }
  throw TissueNucleusDecodeError('unknown nucleus kind: $kind', field: 'kind');
}

/// Builds the decoded user record. The decoded user value is wrapped as a
/// **positional** record so the nucleus's `Record?` user slot stays
/// structurally valid; skip metadata rides in the record's second field and
/// is readable as `user[1]` with `wire` and `decode` keys (and via
/// [TissueNucleusSkippedReport.skippedReport]). The second field carries the
/// [_kSkipWrapperMarker] so wrapper-shaped user values are never
/// misidentified.
Record? _decodedUserRecord(Object? user,
    {required List<String> wire, required List<String> decode}) {
  if (user == null && wire.isEmpty && decode.isEmpty) return null;
  final skipped = <String, dynamic>{
    _kSkipWrapperMarker: true,
    'wire': wire,
    'decode': [
      for (final field in decode)
        {'field': field, 'reason': 'unresolved_reference'},
    ],
  };
  return (user, skipped);
}

/// Unwraps the decode-side positional user wrapper, returning the plain
/// decoded value (used when an override supersedes the skip metadata).
Object? _unwrapDecodedUser(Object? user) {
  if (user is! (Object?, Object?)) return user;
  final dynamic record = user;
  try {
    final skipped = record.$2;
    if (_isSkipWrapper(skipped)) {
      return record.$1 as Object?;
    }
  } on NoSuchMethodError {
    return user;
  }
  return user;
}

/// The wire synapses tag of [json], or enabled.
Synapses _synapsesFromJson(Map<String, dynamic> json) {
  final config = json['config'];
  if (config is Map && config['synapses'] == 'disabled') {
    return Synapses.disabled;
  }
  return Synapses.enabled;
}

/// The skip metadata recorded on a decoded nucleus.
///
/// ### When to use
/// Inspect [TissueNucleusSkippedReport.skippedReport] after a lenient decode to
/// learn exactly what the encoder substituted (`wire`) and what this
/// decoder could not resolve (`decode`):
///
/// ```dart
/// final nucleus = TissueNucleusList.fromJson(json, lenient: true);
/// print(nucleus.skippedReport); // {'wire': [...], 'decode': [...]}
/// ```
///
/// ### Contract
/// The report is present only when a skip occurred. `wire` holds the field
/// categories from the input JSON's `__skipped__` list (a lenient encode);
/// `decode` holds the reference gaps resolved leniently by this decode
/// (accumulated across cycles via `__decode_skipped__`). The same
/// information rides on the nucleus's `user` record as the second positional
/// field, which carries the `__nucleus_skip__` marker. Both sides
/// survive `decode → encode → decode` cycles.
///
/// A positional record in `user` decodes as a `List<dynamic>`  (documented
/// limitation) — the wrapper record is the one exception, and it is only
/// ever produced by the decoder itself.
extension TissueNucleusSkippedReport<E> on TissueNucleus<E> {
  /// The `{'wire': [...], 'decode': [...]}` skip report, or `null` when no
  /// skip occurred.
  Map<String, dynamic>? get skippedReport {
    if (user is (Object?, Object?)) {
      final dynamic record = user;
      try {
        final skipped = record.$2;
        if (_isSkipWrapper(skipped)) {
          return Map<String, dynamic>.from(skipped);
        }
      } on NoSuchMethodError {
        return null;
      }
    }
    return null;
  }
}
