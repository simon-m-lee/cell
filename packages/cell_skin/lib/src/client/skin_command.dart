// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The command pulse family of `SkinClient`.
///
/// Commands are the cell's internal control signals: payload is `null`, the
/// reply completer lives on the subclass, and each pulse reports **itself**
/// as its `type` tag — the framework hands instructions a step wrapper whose
/// runtime type is not the command class, so classification must go through
/// `pulse.type`.
library;

import 'dart:async';

import 'package:cell/cell.dart';

import '../manifest/skin_manifest.dart';
import '../security/skin_auth.dart';
import '../wire/wire_message.dart';

/// The action vocabulary of a [SkinClient].
enum SkinAction { apply, manifest, verify, adopt }

/// The sealed command family.
///
/// - Payload is always `null`; the completer lives on the subclass.
/// - [SkinCommand.of] classifies through `pulse.type` — never through a
///   runtime-type check on the pulse itself.
/// - The classifier maps everything that is not a command (governed commits,
///   domain pulses) to [SkinAction.adopt].
sealed class SkinCommand<T> extends PulseBase<T> {
  SkinCommand({super.onObservation}) : super(payload: null);

  /// The framework's step wrapper delegates `type` through to the wrapped
  /// pulse — reporting `this` is what makes classification work.
  @override
  dynamic get type => this;

  @override
  Iterator<PulseBase> get iterator => [this].iterator;

  /// Classifies [pulse]: command instance → its action; anything else →
  /// [SkinAction.adopt].
  static SkinAction of(Pulse pulse) {
    final tag = pulse.type;
    if (tag is SkinApplyCommand) return SkinAction.apply;
    if (tag is SkinManifestCommand) return SkinAction.manifest;
    if (tag is SkinVerifyCommand) return SkinAction.verify;
    return SkinAction.adopt;
  }
}

/// The membrane-apply command: one `(cellId, function)` invocation.
final class SkinApplyCommand extends SkinCommand<Never> {
  SkinApplyCommand({
    required this.request,
    required this.reply,
    required this.wireType,
    this.requestContext,
    this.principal,
    super.onObservation,
  });

  /// The wire request to cross the membrane.
  final WireRequest request;

  /// The public method's reply channel; completes with the mapped
  /// `ApplyOutcome` or with the original error (`SkinError`,
  /// `TimeoutException`, …) — instruction failures are never remapped.
  final Completer<ApplyOutcome<Object?>?> reply;

  /// The wire pulse type for [SkinMembrane.request].
  final String wireType;

  /// The request's provenance, resolved by the public method.
  final PulseContext? requestContext;

  /// The in-process caller, when the public method was given one.
  final SkinPrincipal? principal;
}

/// The manifest-fetch command.
final class SkinManifestCommand extends SkinCommand<SkinManifest> {
  SkinManifestCommand({required this.reply, super.onObservation});

  /// Completes with the fetched [SkinManifest] or the original error.
  final Completer<SkinManifest> reply;
}

/// The ledger-verify command.
final class SkinVerifyCommand extends SkinCommand<void> {
  SkinVerifyCommand({required this.reply, super.onObservation});

  /// Completes with `null` on success or the original error.
  final Completer<void> reply;
}
