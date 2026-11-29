// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'skin_client_cell.dart';

/// The skin-typed deputy of a [SkinClient].
///
/// Shares the principal's runtime and membrane through the principal walk.
/// The nucleus has `bind: null`: a pulse delivered to a skin client receptor
/// is an adopt, and linking the deputy to the principal would re-deliver
/// every principal emission into the deputy's receptor — the echo guard
/// would miss it because the source is the principal. The deputy's own
/// registry therefore only hears actions run *through* the deputy; the
/// dispatcher's continuation wrapper mirrors those pulses to the principal's
/// registry instead.
final class _SkinClientDeputy extends SkinClient
    with Deputy<SkinClient> {
  _SkinClientDeputy(
    SkinClient bind, {
    DeputyContext context = DeputyContext.system,
    TestCell testRule = TestCell.allowAll,
    EphemeralPolicy? ephemeralPolicy,
    Synapses synapses = Synapses.enabled,
  })  : _principal = bind,
        super._(SkinClientNucleus.evolve(
          principal: bind._nucleus,
          // No bind: an adopt-cell deputy must not re-adopt every principal
          // emission.
          bind: null,
          // The deputy's own receptor clone, unactivated: `fromNucleus`
          // activates it on the deputy. Never reuse the principal's
          // activated receptor.
          receptor: bind._nucleus.receptor.clone,
          testRule: identical(testRule, TestCell.allowAll)
              ? null
              : TestCell<Cell>.chain([bind._nucleus.testRule, testRule]),
          context: identical(context, DeputyContext.system) ? null : context,
          synapses: synapses,
          ephemeralPolicy: ephemeralPolicy,
        ));

  final SkinClient _principal;

  @override
  SkinClient get unmodifiable => _principal.unmodifiable;

  /// The principal's manifest plus this deputy's own `apply` and tear-offs.
  /// Membership only sets the vetted bit; `CellBase.apply` always runs
  /// `validate.action`, and the deputy's chained rule is what narrows.
  @override
  Iterable<Function> get modifiable => {
        ..._principal.modifiable,
        apply<dynamic>,
        _applyCmd,
        _manifestCmd,
        _verifyCmd,
      };
}

/// Drops every pulse that is not a [SkinCommand].
///
/// `TestCell.readOnly.call` returns `true` for pulses, so it does not stop
/// an adopt on its own; this rule is the adopt half of the unmodifiable
/// view's gate.
final TestCell<Cell> _dropAdopts = TestCell<Cell>(
  (object, {host, arguments, user}) {
    if (object is SkinCommand) return true;
    return object is! Pulse;
  },
);

/// The read-only view of a [SkinClient].
///
/// A skin client deputy sharing the principal's runtime, with `validate`
/// chained to reject every function action and every adopt pulse. The
/// public mutating methods are sealed with [UnsupportedError] *before*
/// `apply`: `TestCell.readOnly` alone cannot stop a method that forgot to
/// call `apply`. `observe`, `ledger`, `events`, and every cache getter stay
/// open — observing is not mutation.
final class UnmodifiableSkinClient extends _SkinClientDeputy {
  UnmodifiableSkinClient._(super.bind)
      : super(testRule: TestCell.readOnly);

  /// The principal's rule, read-only action gating, and adopt dropping.
  @override
  late final TestCell validate = TestCell<Cell>.chain([
    _principal._nucleus.testRule,
    TestCell.readOnly,
    _dropAdopts,
  ]);

  /// Sealed — a read-only view cannot invoke a membrane apply.
  @override
  Future<ApplyOutcome<Object?>?> invoke(
    String cellId,
    String function, {
    List<Object?>? positional,
    Map<String, Object?>? named,
    int? lastSeenSeq,
    String type = SkinPulseTypes.restApplyRequest,
    PulseContext? context,
    SkinPrincipal? principal,
  }) =>
      throw UnsupportedError(
        'SkinClient: cannot call invoke() on the read-only view.',
      );

  /// Sealed — a manifest fetch writes the runtime cache.
  @override
  Future<SkinManifest> manifest() => throw UnsupportedError(
      'SkinClient: cannot call manifest() on the read-only view.');

  /// Sealed — a verify writes the runtime cache.
  @override
  Future<void> verify() => throw UnsupportedError(
      'SkinClient: cannot call verify() on the read-only view.');

  /// Returns `this` — a read-only view is already unmodifiable.
  @override
  SkinClient get unmodifiable => this;

  /// Returns itself for every parameter set — a mutable deputy around the
  /// read-only view would be a write-through hole.
  @override
  FutureOr<SkinClient> deputy({
    EphemeralPolicy? ephemeralPolicy,
    covariant DeputyContext context = DeputyContext.system,
    covariant TestCell testRule = TestCell.allowAll,
    Synapses synapses = Synapses.enabled,
  }) =>
      this;
}
