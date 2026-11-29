// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../cell.dart';

/// The tissue wire version produced by `cell_tissue`'s `Tissue.toJson` /
/// `encodeTissueNucleus`. Read-only on the cell side — the cell library
/// **does not** emit this version. A future `Cell.toJson` can add its own.
const Set<String> _kCellFromJsonWireVersions = {'1.0.0'};

/// The tissue wire kinds the `'1.0.0'` decoder validates but demotes.
const Set<String> _kCellFromJsonWireKinds = {
  'list',
  'set',
  'map',
  'queue',
  'value',
};

/// Decodes the tissue wire (`__nucleus__: '1.0.0'`) into a plain [Cell],
/// demoting the collection.
///
/// Kept and preserved: `governance.testRule`, `governance.context`,
/// `governance.bind`, `config.synapses`, `user` (unwrapped if a skip wrapper
/// is present), and skip provenance (surfaced via [onSkipped]).
///
/// Dropped: `kind`, `config.container`, `config.capacity`, `elements`, and
/// the tissue receptor — a plain [Cell] has none of them.
Cell _cellFromJson(
  Map<String, dynamic> json, {
  CellResolver? cellResolver,
  CellNucleusGovernanceResolver? governanceResolver,
  bool lenient = false,
  TestCell lenientFallbackTestRule = TestCell.readOnly,
  void Function(List<String> skipped)? onSkipped,
  TestCell? testRule,
  Context? context,
  Cell? bind,
  Object? user,
}) {
  // 1. Structural checks — throw in both modes.
  final version = json['__nucleus__'];
  if (version is! String || !_kCellFromJsonWireVersions.contains(version)) {
    throw CellDecodeError(
        'missing or unsupported __nucleus__ version: $version '
        '(this decoder accepts $_kCellFromJsonWireVersions)',
        field: '__nucleus__');
  }
  final kind = json['kind'];
  if (kind is! String || !_kCellFromJsonWireKinds.contains(kind)) {
    throw CellDecodeError('unknown nucleus kind: $kind', field: 'kind');
  }

  // 2. Governance — only this can degrade in lenient mode.
  final gov = _castOrCellDecodeError<Map>(json['governance'],
      field: 'governance', detail: 'missing or malformed governance');
  final skipped = <String>[];
  final decodedRule = _decodeCellRule(gov['testRule'], governanceResolver,
      lenient: lenient, fallback: lenientFallbackTestRule, skipped: skipped);
  final decodedContext = _decodeCellContext(gov['context']);
  final bindId = gov['bind'];
  if (bindId != null && bindId is! String) {
    throw CellDecodeError('malformed bind: expected a cell id string',
        field: 'bind');
  }
  final decodedBind = bindId is String ? cellResolver?.call(bindId) : null;

  // 3. Synapses (config.container/capacity/elements are demoted).
  final decodedSynapses = _synapsesFromTissueJson(json);

  // 4. User — unwrap the tissue skip wrapper if present; read skip
  //    provenance from the wire.
  final userResult = _decodeUserFromTissueJson(json['user'], json);

  // 5. Override resolution (null = keep). To force a default, pass the
  //    explicit value — there is no sentinel on this surface.
  final effectiveRule = testRule ?? decodedRule;
  final effectiveContext = context ?? decodedContext;
  final effectiveBind = bind ?? decodedBind;
  final effectiveUser = user ?? userResult.user;

  // 6. Assemble the nucleus. The receptor is the pass-through default: the
  //    tissue wire encodes only the default; a custom receptor requires
  //    [Cell.fromNucleus].
  final Cell cell;
  try {
    final nucleus = Nucleus(
      testRule: effectiveRule,
      context: effectiveContext,
      bind: effectiveBind,
      receptor: Receptor.passThrough,
      synapses: decodedSynapses,
      forceLock: false,
      user: _asUserRecord(effectiveUser),
    );
    cell = Cell.fromNucleus(nucleus);
  } catch (e) {
    throw CellDecodeError('decoded governance cannot be activated',
        cause: e, field: 'governance');
  }

  // 7. Skip reporting (de-duplicated union).
  final allSkipped = <String>{
    ...userResult.wireSkipped,
    ...userResult.decodeSkipped,
    ...skipped,
  }.toList();
  if (lenient && allSkipped.isNotEmpty) {
    onSkipped?.call(allSkipped);
  }
  return cell;
}

/// Resolves a governance `{"tag": ...}` record to a [TestCell].
///
/// `TestTissue` tags (registered on the tissue side) resolve to their
/// [TestCell] supertype — the element predicate is not reconstructible on
/// a plain [Cell] (documented demotion loss).
TestCell _decodeCellRule(
  Object? tagJson,
  CellNucleusGovernanceResolver? governanceResolver, {
  required bool lenient,
  required TestCell fallback,
  required List<String> skipped,
}) {
  if (tagJson is! Map) {
    throw CellDecodeError('missing or malformed testRule', field: 'testRule');
  }
  final tag = tagJson['tag'];
  if (tag is! String) {
    throw CellDecodeError(
        'missing or malformed testRule tag: ${tag is Object ? tag : 'absent'} '
        '(expected a string)',
        field: 'testRule');
  }
  switch (tag) {
    case 'allowAll':
      return TestCell.allowAll;
    case 'readOnly':
      return TestCell.readOnly;
  }
  final resolved = governanceResolver?.call(tag) ??
      CellNucleusGovernanceRegistry.lookup(tag);
  if (resolved != null) return resolved;
  if (lenient) {
    skipped.add('testRule');
    return fallback;
  }
  throw CellDecodeError('unresolvable testRule tag: $tag', field: 'testRule');
}

/// Decodes a wire context record back to a [Context].
///
/// Handles the three shapes the tissue encoder produces:
/// * `{'__system__': true}` → [Context.system]
/// * a record with a `lineage` key → `PulseContextCodec.fromJson`
/// * `{'__context__': {dimension: value, ...}}` → [Context.fromEntries]
Context _decodeCellContext(Object? contextJson) {
  if (contextJson is! Map) {
    throw CellDecodeError('missing or malformed context', field: 'context');
  }
  final Map<String, dynamic> map;
  try {
    map = Map<String, dynamic>.from(contextJson);
  } catch (e) {
    throw CellDecodeError('malformed context', cause: e, field: 'context');
  }
  if (map['__system__'] == true) return Context.system;
  // A PulseContextCodec payload carries a `lineage` key.
  if (map.containsKey('lineage')) {
    try {
      return PulseContextCodec.fromJson(Map<String, Object?>.from(map));
    } catch (e) {
      throw CellDecodeError('malformed context', cause: e, field: 'context');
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
      // Unknown dimension names are skipped — the tissue codec behaves the
      // same way.
      if (dimension != null) {
        governance
            .add(GovernanceEntry<Ontology, dynamic>(dimension, entry.value));
      }
    }
    try {
      return Context.fromEntries(governance);
    } catch (e) {
      throw CellDecodeError('malformed context', cause: e, field: 'context');
    }
  }
  throw CellDecodeError('unsupported context encoding', field: 'context');
}

/// The wire synapses tag of [json], or enabled.
///
/// [Synapses] is a closed enum on the wire: only `'disabled'` has a distinct
/// tag; everything else is enabled semantics. Mirrors the tissue encoder.
/// Deliberately duplicated with `cell_tissue` — the cell library must not
/// import it.
Synapses _synapsesFromTissueJson(Map<String, dynamic> json) {
  final config = json['config'];
  if (config is Map && config['synapses'] == 'disabled') {
    return Synapses.disabled;
  }
  return Synapses.enabled;
}

/// Unwraps the tissue decode-side user wrapper and reads skip provenance.
///
/// The tissue decoder wraps the user value as a 2-element positional record
/// `(value, {'__nucleus_skip__': true, 'wire': [...], 'decode': [...]})`.
/// A demoted cell exposes the original value and surfaces the skip
/// provenance via [onSkipped].
///
/// The `__nucleus_skip__: true` marker is **authoritative**: a user value
/// that happens to be a 2-element list whose second element is a Map with
/// `wire`/`decode` keys but **no** marker is **not** unwrapped.
({Object? user, List<String> wireSkipped, List<String> decodeSkipped})
    _decodeUserFromTissueJson(Object? rawUser, Map<String, dynamic> json) {
  Object? user = rawUser;
  final wireSkipped = <String>[];
  final decodeSkipped = <String>[];

  // 4a. User-side skip wrapper (from a prior lenient tissue decode).
  if (rawUser is List && rawUser.length == 2) {
    final wrapper = rawUser[1];
    if (wrapper is Map && wrapper['__nucleus_skip__'] == true) {
      user = rawUser[0];
      if (wrapper['wire'] is List) {
        wireSkipped.addAll((wrapper['wire'] as List).whereType<String>());
      }
      if (wrapper['decode'] is List) {
        for (final entry in wrapper['decode'] as List) {
          if (entry is Map && entry['field'] is String) {
            decodeSkipped.add(entry['field'] as String);
          }
        }
      }
    }
  }

  // 4b. Top-level wire skip list (from a lenient tissue encode).
  final rawWire = json['__skipped__'];
  if (rawWire != null) {
    if (rawWire is! List) {
      throw CellDecodeError('malformed __skipped__: expected an array',
          field: '__skipped__');
    }
    for (final e in rawWire) {
      if (e is String) wireSkipped.add(e);
    }
  }

  // 4c. Top-level decode-skip list (from a prior lenient tissue decode).
  final rawDecode = json['__decode_skipped__'];
  if (rawDecode != null) {
    if (rawDecode is! List) {
      throw CellDecodeError('malformed __decode_skipped__: expected an array',
          field: '__decode_skipped__');
    }
    for (final e in rawDecode) {
      if (e is Map && e['field'] is String) {
        decodeSkipped.add(e['field'] as String);
      }
    }
  }

  return (user: user, wireSkipped: wireSkipped, decodeSkipped: decodeSkipped);
}

/// The single cast gate for decoder paths. Every decode-side cast goes
/// through here so a malformed document raises [CellDecodeError] — never a
/// `TypeError`.
T _castOrCellDecodeError<T>(Object? value,
    {required String field, String? detail}) {
  if (value is T) return value;
  throw CellDecodeError(
    detail ?? 'expected $T, got ${value.runtimeType}',
    field: field,
  );
}

/// Fits a decoded user value into the [Nucleus] `Record?` user slot.
///
/// A caller-supplied record is kept as-is; any other value is wrapped as a
/// 1-field positional record `(value,)` — the nucleus contract requires a
/// record, and the wire cannot preserve the original record arity (positional
/// records encode as JSON arrays).
Record? _asUserRecord(Object? value) {
  if (value == null) return null;
  if (value is Record) return value;
  return (value,);
}
