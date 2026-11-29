// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:cell_skin/cell_skin.dart';

import '../domain/books.dart';
import '../domain/pipeline.dart';

/// The membrane's command gate, consulted by the real `TestCell.action`
/// channel before the binding function runs.
///
/// [action] computes the verdict from the decoded call arguments plus the
/// live domain books — **before** any mutation. A refusal (unknown drink,
/// out of stock, below-zero restock or settlement) is therefore always
/// pre-mutation, and the membrane reports it as `ApplyRejected`.
/// `SkinBinding.command` wraps the stored closure in a fresh per-request
/// function, so the gate decides by the address's argument shape, never by
/// function identity: a `String` first argument is a brew, a `num` first
/// argument is a restock (reserve) or a settle (drawer).
///
/// [call] admits links, function actions, and decoded call arguments (the
/// framework consults the same rule for link registration and argument
/// integrity), and admits only the literal `true` verdict pulse at commit
/// time — a `false` verdict pulse is refused by the real `TestCell`
/// machinery instead of being adopted.
final class KioskGate extends TestCell<Cell> {
  KioskGate({required this.books, required this.balance})
      : super((object, {host, arguments, user}) => true);

  final KioskBooks books;

  /// The guarded book's live value: stock for the reserve address, cash
  /// for the drawer address. The gate refuses a `num`-shaped call that
  /// would push this book below zero.
  final num Function() balance;

  @override
  FutureOr<bool> call(dynamic object, {Cell? host, dynamic arguments}) {
    if (object is Pulse) return object.payload == true;
    return true;
  }

  @override
  FutureOr<bool> action(
    Function action, {
    required Cell host,
    Arguments? arguments,
    ApplyCommand? command,
  }) {
    final positional = command?.arguments.positionalArguments;
    Object? first() => (positional == null || positional.isEmpty)
        ? null
        : positional.first;
    final arg = first();
    if (arg is String) {
      return KioskMembrane.menu.containsKey(arg) && (books.stock.value ?? 0) >= 1;
    }
    if (arg is num) {
      return balance() + arg >= 0;
    }
    return super.action(
        action, host: host, arguments: arguments, command: command);
  }
}

/// Kiosk Twins' skin: the registered graph, the hash-chained ledger, the
/// `SkinBindingTable` exposing the plan's three tools
/// (`reserve.brew`, `reserve.restock`, `drawer.settle`), the four-cell
/// `SkinMembrane`, and the cell-shaped `SkinClient`.
///
/// Tool semantics are pre-mutation honest: the [KioskGate] computes each
/// verdict from the decoded call arguments plus the live books **before**
/// the binding function runs, so a refusal (out of stock, unknown drink,
/// governance-denied restock) never mutates anything and surfaces as a
/// real `ApplyRejected` — the ledger records accepted mutations only. The
/// binding functions also return a `Pulse<bool>` verdict, and the gate
/// admits only the literal `true` at commit time.
final class KioskMembrane {
  KioskMembrane({
    required this.books,
    required this.pipeline,
    String? graphId,
  }) : graphId = graphId ?? 'kiosk-twins-${_instance++}';

  static int _instance = 0;

  final KioskBooks books;

  final OrderPipeline pipeline;

  /// Stable across a live graph and its replay twin.
  final String graphId;

  late final CellGraph graph;

  late final Ledger ledger;

  late final SkinBindingTable bindings;

  late final SkinMembrane membrane;

  late final SkinClient client;

  /// The command-ack cells: one per wire address. A tool call's verdict
  /// pulse routes through the matching cell's receptor and the gate.
  late final StateHandle<bool> reserveGate;

  late final StateHandle<bool> drawerGate;

  late final KioskGate _reserveGateRule =
      KioskGate(books: books, balance: () => books.stockView.cell.value ?? 0);

  late final KioskGate _drawerGateRule =
      KioskGate(books: books, balance: () => books.cashView.cell.value ?? 0);

  late final Function _brewFn;

  late final Function _restockFn;

  late final Function _settleFn;

  /// The kiosk menu, shared with the pipeline.
  static const Map<String, double> menu = {
    'flat white': 2.50,
    'cold brew': 3.00,
  };

  /// Builds the graph, ledger, bindings, and membrane. Call once.
  Future<void> build() async {
    reserveGate = Cell.state<bool>(initial: false, testRule: _reserveGateRule);
    drawerGate = Cell.state<bool>(initial: false, testRule: _drawerGateRule);
    _buildGraph();
    _assignToolClosures();
    ledger = await graph.bindLedger(
      store: InMemoryLedgerStore(
        genesisHash: Ledger.genesisHashOf(graph.id),
      ),
    );
    _buildBindings();
    membrane = await SkinMembrane.open(
      graph: graph,
      bindings: bindings,
      ledger: ledger,
      journal: RecordingJournal(),
      send: (_) {}, // The Mock MCP adapter reads outcomes via the client.
    );
    client = SkinClient.open(membrane: membrane);
  }

  /// Builds only the cells and the registered graph — the replay twin
  /// shape (no ledger, no membrane).
  Future<void> buildGraphOnly() async {
    reserveGate = Cell.state<bool>(initial: false, testRule: _reserveGateRule);
    drawerGate = Cell.state<bool>(initial: false, testRule: _drawerGateRule);
    _buildGraph();
    _assignToolClosures();
  }

  void _assignToolClosures() {
    _brewFn = (String drink) => _brew(drink);
    _restockFn = (int amount) => _restock(amount);
    _settleFn = (double price) => _settle(price);
  }

  void _buildGraph() {
    graph = (CellGraph.builder(graphId: graphId)
          ..register('kiosk.stock', books.stockView.cell)
          ..register('kiosk.cash', books.cashView.cell)
          ..register('kiosk.orders', books.orders.cell)
          ..register('reserve', reserveGate.cell)
          ..register('drawer', drawerGate.cell))
        .build();
  }

  void _buildBindings() {
    bindings = SkinBindingTable()
      ..register(SkinBinding.command(
        cellId: 'reserve',
        functionName: 'brew',
        target: reserveGate.cell,
        function: _brewFn,
        argumentSchema: const JsonSchema(
          type: 'object',
          properties: {
            'drink': JsonSchema(type: 'string'),
          },
          required: ['drink'],
        ),
        positionalNames: ['drink'],
      ))
      ..register(SkinBinding.command(
        cellId: 'reserve',
        functionName: 'restock',
        target: reserveGate.cell,
        function: _restockFn,
        argumentSchema: const JsonSchema(
          type: 'object',
          properties: {
            'amount': JsonSchema(type: 'number'),
          },
          required: ['amount'],
        ),
        positionalNames: ['amount'],
      ))
      ..register(SkinBinding.command(
        cellId: 'drawer',
        functionName: 'settle',
        target: drawerGate.cell,
        function: _settleFn,
        argumentSchema: const JsonSchema(
          type: 'object',
          properties: {
            'price': JsonSchema(type: 'number'),
          },
          required: ['price'],
        ),
        positionalNames: ['price'],
      ));
  }

  // The three tools. Each returns a `Pulse<bool>` verdict; the domain
  // mutation happens only on the accepted path (before the verdict is
  // true), so a refusal is always pre-mutation.

  Pulse<bool> _brew(String drink) {
    final price = menu[drink];
    if (price == null) return Pulse<bool>(false);
    if ((books.stock.value ?? 0) < 1) return Pulse<bool>(false);
    // The direct settle path keeps the live pipeline feed visible even
    // inside the membrane's recording journal scope.
    return Pulse<bool>(pipeline.settleNow(OrderLine(drink: drink, price: price)));
  }

  Pulse<bool> _restock(int amount) => Pulse<bool>(books.restock(amount));

  Pulse<bool> _settle(double price) => Pulse<bool>(books.settleCash(price));

  /// Invokes a tool the MCP way — the pulse type is
  /// `SkinPulseTypes.mcpToolsCall`, the Mock MCP's wire vocabulary.
  Future<ApplyOutcome<Object?>?> applyMCP(
    String cellId,
    String function,
    List<Object?> positional,
  ) =>
      graph.run(() => client.invoke(
            cellId,
            function,
            positional: positional,
            type: SkinPulseTypes.mcpToolsCall,
          ));

  /// The wire catalogue of the exposed tools.
  Future<SkinManifest> manifest() => graph.run(() => client.manifest());

  /// Verifies the hash chain.
  Future<void> verify() => ledger.verify();

  /// Live ledger tail (entries only land for accepted mutations).
  Stream<LedgerEntry> get entries => ledger.tail;

  /// Every entry recorded so far, in order.
  Future<List<LedgerEntry>> allEntries() => ledger.entriesSince(0).toList();

  /// Replays [ledger] into a fresh graph of the same id.
  Future<ReplayResult> replayInto(KioskMembrane target) =>
      ReplayEngine.replay(
        ledger: ledger,
        target: target.graph,
        options: const ReplayOptions(failOnDivergence: false),
      );

  /// The replay overlay's one-shot: verify the hash chain, rebuild the
  /// same graph fresh, and run the real [ReplayEngine] into it. The
  /// registry reset is the one test-only call this needs (same as Echo
  /// Home); the live membrane keeps running on its already-materialised
  /// cells.
  Future<ReplayResult> verifyAndReplay() async {
    await ledger.verify();
    // ignore: invalid_use_of_visible_for_testing_member
    CellGraphRegistry.forceReset();
    final twinBooks = KioskBooks();
    final twin = KioskMembrane(
      books: twinBooks,
      pipeline: OrderPipeline(twinBooks),
      graphId: graphId,
    );
    await twin.buildGraphOnly();
    return replayInto(twin);
  }
}
