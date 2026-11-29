// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of 'skin_client_cell.dart';

/// A synthetic membrane adapter over a remote transport.
///
/// This is **not** a cell and owns no reactivity: it is a slot value whose
/// [request] delegates to the transport closure and whose [responses] is the
/// bound cell's observation stream. The members a real membrane derives from
/// its graph (bindings, router, egress) are absent — they throw or return
/// neutral values; the remote is not the authority.
class _RemoteMembrane implements SkinMembrane {
  _RemoteMembrane({
    required this.boundCellId,
    required this.transport,
    required this.observeStream,
  });

  /// The remote cell's address this adapter is bound to.
  final String boundCellId;

  /// The physical seam: one wire message out, one wire message back.
  final Future<WireMessage> Function(WireMessage message, String type)
      transport;

  /// The bound cell's observation stream factory.
  final Stream<Pulse<WireMessage>> Function(String cellId) observeStream;

  bool _closed = false;

  @override
  Future<WireMessage> request(
    WireMessage message, {
    required String type,
    PulseContext? context,
    Duration timeout = const Duration(seconds: 30),
    DateTime? deadline,
    SkinPrincipal? principal,
  }) {
    if (_closed) {
      return Future<WireMessage>.error(
          const SkinError('closed', 'the remote transport is closed'));
    }
    return transport(message, type);
  }

  @override
  Stream<Pulse<WireMessage>> get responses => observeStream(boundCellId);

  @override
  int get routerQueueDepth => 0;

  @override
  int get routerInFlight => 0;

  @override
  bool get isClosed => _closed;

  @override
  final IdempotencyStore idempotency = MemoryIdempotencyStore();

  @override
  bool isExposed(String cellId) => cellId == boundCellId;

  @override
  Future<bool> mayRead(SkinPrincipal principal, String cellId) =>
      Future.value(cellId == boundCellId);

  @override
  SkinManifest get manifest => throw UnsupportedError(
      'RemoteClient: the remote manifest is not available.');

  @override
  Ledger? get ledger => null;

  @override
  Future<void> close() async {
    _closed = true;
  }

  // The real membrane's graph-derived parts. The remote owns none of them;
  // touching any of these is a programming error, not a supported path.
  @override
  CellGraph get graph =>
      throw UnsupportedError('RemoteClient: no graph behind the transport.');

  @override
  SkinBindingTable get bindings => throw UnsupportedError(
      'RemoteClient: no binding table behind the transport.');

  @override
  SkinWhitelist? get whitelist => null;

  @override
  IngressHandle<Pulse<WireMessage>> get inbound => throw UnsupportedError(
      'RemoteClient: no inbound cell behind the transport.');

  @override
  Cell get router =>
      throw UnsupportedError('RemoteClient: no router behind the transport.');

  @override
  SkinRouter get dispatcher =>
      throw UnsupportedError('RemoteClient: no router behind the transport.');

  @override
  Map<String, EgressHandle<Pulse>> get egress => const {};

  @override
  Cell get mux =>
      throw UnsupportedError('RemoteClient: no mux behind the transport.');

  @override
  EgressHandle<Pulse<WireMessage>> get outbound => throw UnsupportedError(
      'RemoteClient: no outbound handle behind the transport.');
}

/// A [SkinClient] whose membrane slot is a [_RemoteMembrane]: a local
/// handle representing a distant somatic entity behind a remote membrane.
///
/// The remote is **not the authority**: only the apply action exists
/// (`modifiable` is narrowed to the framework `apply` and the apply
/// tear-off), `manifest` and `verify` are sealed, `observe` reads the bound
/// stream, and `ledger` is unsupported. Deputies inherit the whole narrowing
/// pipeline.
final class RemoteClient extends SkinClient {
  RemoteClient._(super.nucleus) : super._();

  /// The remote address this handle is bound to.
  String get boundCellId => (_nucleus.membrane as _RemoteMembrane).boundCellId;

  /// The physical transport seam.
  Future<WireMessage> Function(WireMessage message, String type)
      get transport => (_nucleus.membrane as _RemoteMembrane).transport;

  /// Creates an in-process remote handle bound to [client]'s membrane and
  /// observing [cellId] through [SkinClient.observe].
  factory RemoteClient.inProcess(SkinClient client, String cellId) {
    final membrane = _RemoteMembrane(
      boundCellId: cellId,
      transport: (message, type) =>
          client.membrane.request(message, type: type),
      observeStream: client.observe,
    );
    final runtime = SkinClientRuntime();
    final SkinClientSlots slots = (membrane: membrane, runtime: runtime);
    return RemoteClient._(SkinClientNucleus(
      slots: slots,
      receptor: Receptor<Cell>.instruction(
        Instruction<Cell, Pulse, Pulse>.chain([SkinClient._dispatcher()]),
      ),
    ));
  }

  /// Creates a remote handle over an arbitrary transport.
  factory RemoteClient.remote({
    required String boundCellId,
    required Future<WireMessage> Function(WireMessage message, String type)
        transport,
    required Stream<Pulse<WireMessage>> Function(String cellId) observeStream,
  }) {
    final membrane = _RemoteMembrane(
      boundCellId: boundCellId,
      transport: transport,
      observeStream: observeStream,
    );
    final runtime = SkinClientRuntime();
    final SkinClientSlots slots = (membrane: membrane, runtime: runtime);
    return RemoteClient._(SkinClientNucleus(
      slots: slots,
      receptor: Receptor<Cell>.instruction(
        Instruction<Cell, Pulse, Pulse>.chain([SkinClient._dispatcher()]),
      ),
    ));
  }

  /// The remote capability manifest: the apply action only. The remote is
  /// not the authority — there is no manifest fetch and no verify.
  @override
  Iterable<Function> get modifiable => {apply<dynamic>, _applyCmd};

  /// Sealed — the remote is not the authority.
  @override
  Future<SkinManifest> manifest() => throw UnsupportedError(
      'RemoteClient: manifest() is not available on a remote handle.');

  /// Sealed — the remote is not the authority.
  @override
  Future<void> verify() => throw UnsupportedError(
      'RemoteClient: verify() is not available on a remote handle.');

  /// The bound cell's observation stream (the remote's external echo).
  @override
  Stream<Pulse<WireMessage>> observe(String cellId) =>
      (_nucleus.membrane as _RemoteMembrane).responses;

  /// Unsupported — the remote exposes no ledger.
  @override
  Stream<Pulse<WireMessage>> ledger({int since = -1}) => throw SkinError(
      'not_supported', 'RemoteClient: the remote exposes no ledger.');
}
