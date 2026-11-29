// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

part of '../../cell_tissue.dart';

/// Resolves a `Cell.id` to a live [Cell] for the tissue codec.
///
/// ### When to use
/// Pass a [TissueResolver] to [decodeTissueNucleus] / `TissueXxx.fromJson` so
/// that `Cell` elements, Map keys, and the upstream `bind` recorded on the
/// wire are re-linked to the live cells of the current process.
///
/// ### Contract
/// Return the live cell for [id], or `null` when the id is not present in the
/// current graph. The null paths are deliberately asymmetric per field:
///
/// * **Elements (List/Set/Queue/Value):** an unresolved cell becomes a
///   `null` element in both modes.
/// * **Map keys/values:** strict mode throws [TissueNucleusDecodeError]; lenient
///   mode skips the entry and reports it.
/// * **`bind`:** an unresolved bind id yields `bind == null` in both modes.
///
/// Losing an element is a data gap; losing a governance reference can be a
/// security hole — which is why governance resolution (see
/// [TissueNucleusGovernanceResolver]) fails closed.
///
/// ### Non-obvious
/// [TissueResolver] extends `CellResolver` (from `package:cell`), so a single
/// instance can be passed to both [decodeTissueNucleus] **and**
/// `Cell.fromJson`'s `cellResolver:` parameter — the tissue package and the
/// cell package share one resolver contract.
///
/// **Breaking change from 1.2.0:** this was previously a function typedef
/// (`typedef TissueResolver = Cell? Function(String id);`). A bare lambda
/// at a `cellResolver:` call site no longer type-checks; wrap it:
///
/// ```dart
/// // before (1.2.0):
/// decodeTissueNucleus(json, cellResolver: (id) => graph[id]);
///
/// // after (2.0.0):
/// decodeTissueNucleus(json, cellResolver: TissueResolver((id) => graph[id]));
/// // or, without the tissue-specific name:
/// decodeTissueNucleus(json, cellResolver: FunctionCellResolver((id) => graph[id]));
/// ```
class TissueResolver extends CellResolver {
  /// The wrapped lookup function.
  final Cell? Function(String id) _resolve;

  /// Creates a resolver from [_resolve].
  TissueResolver(this._resolve);

  @override
  Cell? resolveCell(String id) => _resolve(id);
}

/// Resolves a governance tag (`registered:<key>`) to a [TestTissue].
///
/// ### When to use
/// Pass a resolver to [decodeTissueNucleus] / `TissueNucleusXxx.fromJson` when the wire
/// record carries a `registered:` test‑rule tag that was written by an
/// encoder outside this process.
///
/// ### Contract
/// The `tag` argument is the **full wire tag**, including the `registered:`
/// prefix — e.g. `'registered:positiveInt'`. To delegate to a bare-key map,
/// strip the prefix yourself (or use
/// [TissueNucleusGovernanceRegistry.bareKeyOf]):
///
/// ```dart
/// governanceResolver: (tag) =>
///     myRules[TissueNucleusGovernanceRegistry.bareKeyOf(tag)],
/// ```
///
/// The predefined tags `allowAll` and `readOnly` are resolved by the codec
/// without consulting this resolver. For any other tag the codec calls the
/// resolver (and, as a fallback, the in-process [TissueNucleusGovernanceRegistry]).
/// Returning `null` means "cannot resolve":
///
/// * **Strict mode:** [TissueNucleusDecodeError].
/// * **Lenient mode:** `lenientFallbackTestRule` (default
///   [TestTissue.readOnly] — fail-closed) and the loss is recorded in
///   `__skipped__`.
typedef TissueNucleusGovernanceResolver = TestTissue<dynamic, Tissue<dynamic>>?
    Function(String tag);

/// An in-process registry mapping governance tags (`registered:<key>`) to
/// [TestTissue] instances.
///
/// ### When to use
/// Register the named rules that participate in serialisation:
///
/// ```dart
/// final positive = TestTissue<int, TissueNucleusList<int>>(
///     (v, {host, arguments, user}) => v is int && v >= 0);
/// TissueNucleusGovernanceRegistry.register('positiveInt', positive);
/// ```
///
/// After registration, [encodeTissueNucleus] writes the rule as
/// `{"tag": "registered:positiveInt"}` and [decodeTissueNucleus] resolves the tag
/// back to the **same instance** — even when no [TissueNucleusGovernanceResolver]
/// is supplied.
///
/// ### Non-obvious
/// * **The registry is in-process.** Cross-process records still need a
///   [TissueNucleusGovernanceResolver] that rebuilds the rule from its name.
/// * **Identity matters.** A rule registered under a key must be retrieved
///   by that exact key; keys are compared by `String` equality.
/// * **The registry never widens permissions.** Decoding a tag that is
///   neither predefined nor registered falls back to
///   `lenientFallbackTestRule` in lenient mode (default
///   [TestTissue.readOnly]).
///
/// ### Lifecycle
/// The registry retains rules indefinitely. Every [register] adds an entry
/// that lives until [unregister] or process exit. Long-running processes
/// that register per-request rules (e.g., per-session validation policies)
/// should `unregister` in a `finally` block:
///
/// ```dart
/// TissueNucleusGovernanceRegistry.register('session-${id}', rule);
/// try {
///   // ... use the tag ...
/// } finally {
///   TissueNucleusGovernanceRegistry.unregister('session-${id}');
/// }
/// ```
///
/// The registry is **not** isolate-shared; each isolate has its own
/// instance and its own lifecycle. [forceReset] is available for tests.
/// A `WeakReference`-backed storage redesign is a possible future direction.
abstract final class TissueNucleusGovernanceRegistry {
  static final Map<String, TestTissue<dynamic, Tissue<dynamic>>> _rules = {};

  /// The current number of registered rules. Useful for observability and
  /// tests. The value is process-wide within the current isolate.
  static int get size => _rules.length;

  /// Registers [rule] under [tag] for both encode and decode.
  ///
  /// Re-registering the same tag replaces the previous rule.
  static void register(
    String tag,
    TestTissue<dynamic, Tissue<dynamic>> rule,
  ) {
    _rules[tag] = rule;
  }

  /// Removes the rule registered under [tag], if any.
  static void unregister(String tag) {
    _rules.remove(tag);
  }

  /// The bare key under which [rule] is registered, or `null` when the rule
  /// is not registered. The full wire tag is `'registered:' + <returned key>`.
  /// Use [bareKeyOf] to strip the prefix from a full tag.
  /// [TestTissue.allowAll] / [TestTissue.readOnly] resolve through the codec,
  /// not the registry, and therefore return `null` here.
  static String? tagOf(TestTissue<dynamic, Tissue<dynamic>> rule) {
    if (identical(rule, TestTissue.allowAll) ||
        identical(rule, TestTissue.readOnly)) {
      return null;
    }
    for (final entry in _rules.entries) {
      if (identical(entry.value, rule)) return entry.key;
    }
    return null;
  }

  /// The bare key carried by [tag], stripping the `registered:` prefix when
  /// present; returns [tag] unchanged when it does not carry the prefix.
  ///
  /// Use this when building a [TissueNucleusGovernanceResolver] that
  /// delegates to a bare-key map:
  ///
  /// ```dart
  /// governanceResolver: (tag) =>
  ///     myRules[TissueNucleusGovernanceRegistry.bareKeyOf(tag)],
  /// ```
  static String bareKeyOf(String tag) {
    const prefix = 'registered:';
    return tag.startsWith(prefix) ? tag.substring(prefix.length) : tag;
  }

  /// Resolves a full `registered:<key>` tag to its registered rule, or
  /// `null` when the tag is not registered (or does not carry the prefix).
  static TestTissue<dynamic, Tissue<dynamic>>? lookup(String tag) {
    if (!tag.startsWith('registered:')) return null;
    return _rules[tag.substring('registered:'.length)];
  }

  /// Clears the registry (tests only).
  static void forceReset() {
    _rules.clear();
  }
}
