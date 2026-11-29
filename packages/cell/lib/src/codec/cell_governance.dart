// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../cell.dart';

/// Resolves a governance tag (`registered:<key>`) to a [TestCell].
///
/// ### When to use
/// Pass a resolver to `Cell.fromJson` when the wire record carries a
/// `registered:` test-rule tag that was written by an encoder outside this
/// process — e.g. a `Tissue` encoded in another isolate, another process,
/// or persisted from a prior run.
///
/// ### Contract
/// The `tag` argument is the **full wire tag**, including the `registered:`
/// prefix — e.g. `'registered:positiveInt'`. To delegate to a bare-key map,
/// strip the prefix yourself (or use [CellNucleusGovernanceRegistry.bareKeyOf]):
///
/// ```dart
/// governanceResolver: (tag) =>
///     myRules[CellNucleusGovernanceRegistry.bareKeyOf(tag)],
/// ```
///
/// The predefined tags `allowAll` and `readOnly` are resolved by the codec
/// without consulting this resolver. For any other tag `Cell.fromJson`
/// calls the resolver (and, as a fallback, the in-process
/// [CellNucleusGovernanceRegistry]). Returning `null` means "cannot
/// resolve":
///
/// * **Strict mode:** [CellDecodeError].
/// * **Lenient mode:** `lenientFallbackTestRule` (default
///   [TestCell.readOnly] — fail-closed) and the loss is recorded in
///   `__skipped__`.
///
/// ### Non-obvious
/// Returns `TestCell?` (the supertype), so a tag registered under a
/// `TestTissue` in the tissue package still resolves to a valid cell-side
/// rule — element-level predicates are lost on demotion (documented in
/// `Cell.fromJson`). The resolver is a *lookup*, not a *factory*: it is
/// called once per tag per decode and must be pure.
typedef CellNucleusGovernanceResolver = TestCell? Function(String tag);

/// An in-process registry mapping governance tags (`registered:<key>`) to
/// [TestCell] instances.
///
/// ### When to use
/// Register the named rules that participate in serialisation:
///
/// ```dart
/// final positive = TestCell((v, {host, arguments, user}) => v is int && v >= 0);
/// CellNucleusGovernanceRegistry.register('positiveInt', positive);
/// ```
///
/// After registration, `Cell.fromJson` resolves `{"tag":
/// "registered:positiveInt"}` back to the **same instance** — even when no
/// [CellNucleusGovernanceResolver] is supplied.
///
/// ### Non-obvious
/// * **The registry is in-process.** Cross-process records still need a
///   [CellNucleusGovernanceResolver] that rebuilds the rule from its name.
/// * **Identity matters.** A rule registered under a key must be retrieved
///   by that exact key; keys are compared by `String` equality.
/// * **The registry never widens permissions.** Decoding a tag that is
///   neither predefined nor registered falls back to
///   `lenientFallbackTestRule` in lenient mode (default
///   [TestCell.readOnly]).
/// * **Not isolate-shared.** Each isolate has its own instance and its own
///   lifecycle. [forceReset] is available for tests.
///
/// ### Lifecycle
/// The registry retains rules indefinitely. Every [register] adds an entry
/// that lives until [unregister] or process exit. Long-running processes
/// that register per-request rules (e.g., per-session validation policies)
/// should `unregister` in a `finally` block:
///
/// ```dart
/// CellNucleusGovernanceRegistry.register('session-${id}', rule);
/// try {
///   // ... use the tag ...
/// } finally {
///   CellNucleusGovernanceRegistry.unregister('session-${id}');
/// }
/// ```
abstract final class CellNucleusGovernanceRegistry {
  static final Map<String, TestCell> _rules = {};

  /// The current number of registered rules. Useful for observability and
  /// tests. The value is process-wide within the current isolate.
  static int get size => _rules.length;

  /// Registers [rule] under [tag] for decode-time resolution.
  ///
  /// Re-registering the same tag replaces the previous rule.
  static void register(String tag, TestCell rule) {
    _rules[tag] = rule;
  }

  /// Removes the rule registered under [tag], if any.
  static void unregister(String tag) {
    _rules.remove(tag);
  }

  /// The bare key under which [rule] is registered, or `null` when the rule
  /// is not registered. The full wire tag is `'registered:' + <returned key>`.
  /// Use [bareKeyOf] to strip the prefix from a full tag.
  ///
  /// [TestCell.allowAll] / [TestCell.readOnly] resolve through the codec,
  /// not the registry, and therefore return `null` here.
  static String? tagOf(TestCell rule) {
    if (identical(rule, TestCell.allowAll) ||
        identical(rule, TestCell.readOnly)) {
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
  /// Use this when building a [CellNucleusGovernanceResolver] that
  /// delegates to a bare-key map:
  ///
  /// ```dart
  /// governanceResolver: (tag) =>
  ///     myRules[CellNucleusGovernanceRegistry.bareKeyOf(tag)],
  /// ```
  static String bareKeyOf(String tag) {
    const prefix = 'registered:';
    return tag.startsWith(prefix) ? tag.substring(prefix.length) : tag;
  }

  /// Resolves a full `registered:<key>` tag to its registered rule, or
  /// `null` when the tag is not registered (or does not carry the prefix).
  static TestCell? lookup(String tag) {
    if (!tag.startsWith('registered:')) return null;
    return _rules[tag.substring('registered:'.length)];
  }

  /// Clears the registry (tests only).
  static void forceReset() {
    _rules.clear();
  }
}
