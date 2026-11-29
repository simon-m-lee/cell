// Copyright (c) 2025-Present Lee Man Hoi Simon. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// MIT or Apache-2.0 license that can be found in the LICENSE file.

part of '../../cell_tissue.dart';

/// The **Explicit Null Test‑Rule Sentinel** for the `TissueNucleusXxx.fromJson`
/// override surface.
///
/// ### When to use
/// Pass it as `testRule:` to explicitly reconstruct the nucleus with **no
/// validation** — `TestTissue.allowAll`:
///
/// ```dart
/// final list = TissueNucleusList.fromJson(json, testRule: nucleusNullTestRule);
/// // list.validate == TestTissue.allowAll
/// ```
///
/// ### Non-obvious
/// This is **not** the lenient fallback. [nucleusNullTestRule] is an explicit
/// override meaning "I want no validation"; the lenient fallback (when
/// `lenient: true` and the JSON's rule cannot be resolved) is
/// `lenientFallbackTestRule`, which defaults to [TestTissue.readOnly]. The
/// two intents differ: one widens, the other fails closed.
///
/// Typed `TestTissue<Never, Never>` so it is assignable to every
/// `TestTissue<E, C extends Tissue<E>>` override parameter (`Never` is the
/// bottom type); the carrier is still distinguishable via `identical`.
const TestTissue<Never, Never> nucleusNullTestRule = _TissueNucleusNullTestRule();

/// The **Explicit Null Bind Sentinel** for the `TissueNucleusXxx.fromJson` override
/// surface. Passing it strips the upstream bind (`bind: null`).
///
/// Typed [Cell] (a `ValueCell<Never>`) so it is assignable to the typed
/// `bind` override parameter while remaining distinguishable via `identical`.
final Cell nucleusNullBind = _TissueNucleusNullBind();

/// The **Explicit Null Container Sentinel** for the `TissueNucleusXxx.fromJson`
/// override surface. Passing it selects the framework default container for
/// the collection kind (e.g. [Container.growableTrue] for a list).
///
/// If you want to preserve the wire's container strategy, omit the
/// `container` argument (or pass `null`). Passing [nucleusNullContainer]
/// always resets to the framework default for the wire kind.
///
/// Typed [Container] so it is assignable to the typed `container` override
/// parameter while remaining distinguishable via `identical`.
const Container nucleusNullContainer = _TissueNucleusNullContainer();

/// The **Explicit Null User Sentinel** for the `TissueNucleusXxx.fromJson` override
/// surface. Passing it strips custom metadata (`user: null`).
const Object nucleusNullUser = _TissueNucleusNullUser();

/// The **Explicit Null Elements Sentinel** for the `TissueNucleusXxx.fromJson`
/// override surface. Passing it reconstructs an empty collection
/// (`[]` for List/Set/Queue, `{}` for Map).
///
/// Typed `Iterable<Never>` so it is assignable to every typed
/// `elements`/`entries` override parameter while remaining distinguishable
/// via `identical`.
const Iterable<Never> nucleusNullElements = _TissueNucleusNullElements();

/// The **Explicit Null Capacity Sentinel** for `TissueNucleusQueue.fromJson`.
/// Passing it reconstructs an unlimited queue (`capacity: -1`).
const Object nucleusNullCapacity = _TissueNucleusNullCapacity();

/// The **Explicit Null Value Sentinel** for `TissueNucleusValue.fromJson`.
/// Passing it reconstructs a [TissueNucleusValue] whose value is `null`.
const Object nucleusNullValue = _TissueNucleusNullValue();

/// Sentinel carrier for [nucleusNullTestRule].
final class _TissueNucleusNullTestRule extends TestTissue<Never, Never> {
  const _TissueNucleusNullTestRule() : super.fromRecord(());

  @override
  String toString() => 'nucleusNullTestRule';
}

/// Sentinel carrier for [nucleusNullBind].
final class _TissueNucleusNullBind extends ValueCell<Never> {
  _TissueNucleusNullBind() : super(initial: null);

  @override
  String toString() => 'nucleusNullBind';
}

/// Sentinel carrier for [nucleusNullContainer].
final class _TissueNucleusNullContainer extends _Container {
  const _TissueNucleusNullContainer()
      : super(
            create: Container._iterableNeverCreate,
            add: Container._iterableNeverAdd,
            remove: Container._iterableNeverRemove);

  @override
  String toString() => 'nucleusNullContainer';
}

/// Sentinel carrier for [nucleusNullUser].
final class _TissueNucleusNullUser {
  const _TissueNucleusNullUser();

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => 3;

  @override
  String toString() => 'nucleusNullUser';
}

/// Sentinel carrier for [nucleusNullElements].
final class _TissueNucleusNullElements extends IterableBase<Never> {
  const _TissueNucleusNullElements();

  @override
  Iterator<Never> get iterator => const <Never>[].iterator;

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => 4;

  @override
  String toString() => 'nucleusNullElements';
}

/// Sentinel carrier for [nucleusNullCapacity].
final class _TissueNucleusNullCapacity {
  const _TissueNucleusNullCapacity();

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => 5;

  @override
  String toString() => 'nucleusNullCapacity';
}

/// Sentinel carrier for [nucleusNullValue].
final class _TissueNucleusNullValue {
  const _TissueNucleusNullValue();

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => 6;

  @override
  String toString() => 'nucleusNullValue';
}
