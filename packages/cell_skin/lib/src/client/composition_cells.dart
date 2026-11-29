// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Composition cells over a [SkinClient].
///
/// None of these extends `CellBase`: they are `Cell.state` / `Cell.observe`
/// compositions. `ManifestCell` reflects the latest manifest; `LedgerCell`
/// and `EgressCell` hand the client's own filtered stream accessors to an
/// observer effect with start/stop handles.
library;

import 'dart:async';

import 'package:cell/cell.dart';

import '../manifest/skin_manifest.dart';
import '../wire/wire_message.dart';
import 'skin_client_cell.dart';

/// A state cell reflecting the latest [SkinManifest] a client observed.
///
/// This is **not** a command surface: it observes the client's manifest
/// events. Fetching a manifest is the client's `manifest()` command; this
/// cell only mirrors the result.
abstract final class ManifestCell {
  /// Binds a `Cell.state<SkinManifest?>` to [client]'s manifest events.
  ///
  /// The returned handle starts observing immediately. The observer is
  /// retained by the client's registry for the client's lifetime; use the
  /// returned state cell to read the latest manifest.
  static StateHandle<SkinManifest?> bindTo(SkinClient client) {
    final cell = Cell.state<SkinManifest?>(initial: null);
    Cell.observe<Pulse<WireMessage>>(
      source: client,
      effect: (pulse) {
        final payload = pulse.payload;
        if (payload is WireManifestResponse) {
          // A ledger scope (the graph's  wrapper) requires every
          // committed ValueCell payload to be JSON-encodable; a manifest is
          // not. Schedule the update in the root zone so it commits outside
          // the ambient scope (measured at cell 2.2.0).
          Zone.root.scheduleMicrotask(() => cell.update(payload.manifest));
        }
      },
      initiallyStarted: true,
    );
    return cell;
  }
}

/// An observer composition over the client's ledger entries.
abstract final class LedgerCell {
  /// Observes [client]'s ledger entries after [since] and dispatches only
  /// those to [effect]. The client's own filtered stream is the source; the
  /// `Cell.observe` handle is the start/stop carrier.
  static EgressHandle<Pulse<WireMessage>> bindTo(
    SkinClient client, {
    int since = -1,
    required void Function(Pulse<WireMessage>) effect,
  }) {
    final subscription = client.ledger(since: since).listen(effect);
    final observe = Cell.observe<Pulse<WireMessage>>(
      source: client,
      effect: (pulse) {
        final payload = pulse.payload;
        if (payload is WireLedgerEntry && payload.entry.seq > since) {
          effect(pulse);
        }
      },
      initiallyStarted: true,
    );
    final stop = observe.stop;
    return (
      cell: observe.cell,
      start: observe.start,
      stop: () {
        subscription.cancel();
        stop();
      },
    );
  }
}

/// An observer composition over one cell's egress.
abstract final class EgressCell {
  /// Observes [client]'s state-change stream for [cellId] and dispatches
  /// only those to [effect] — pulses for any other cell never reach the
  /// effect.
  static EgressHandle<Pulse<WireMessage>> bindTo(
    SkinClient client,
    String cellId, {
    required void Function(Pulse<WireMessage>) effect,
  }) {
    final filter = '${SkinPulseTypes.egressPrefix}$cellId';
    final subscription = client.observe(cellId).listen(effect);
    final observe = Cell.observe<Pulse<WireMessage>>(
      source: client,
      effect: (pulse) {
        if (pulse.type == filter && pulse.payload is WireStateChange) {
          effect(pulse);
        }
      },
      initiallyStarted: true,
    );
    final stop = observe.stop;
    return (
      cell: observe.cell,
      start: observe.start,
      stop: () {
        subscription.cancel();
        stop();
      },
    );
  }
}
