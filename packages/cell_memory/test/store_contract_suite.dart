// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The shared [MemoryStore] conformance battery. Every backend runs it
// so the contract clauses (C1-C8) cannot drift between
// implementations.

import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

import 'support/harness.dart' show testGeneration;

/// The fixed generation shared by the contract cases.
const String suiteGeneration = testGeneration;

/// A second, distinct well-formed generation.
const String suiteGenerationB = 'fedcba9876543210fedcba9876543210';

/// Builds a write draft with the suite generation, so the cases read
/// as protocol statements instead of argument soup.
MemoryDraft env(
  String id,
  Object? payload, {
  String? generation,
  int codecVersion = 1,
  DateTime? expiresAt,
}) =>
    MemoryDraft(
      id: id,
      generation: generation,
      codec: 'json',
      codecVersion: codecVersion,
      payload: payload,
      expiresAt: expiresAt,
    );

/// Runs the contract cases every [MemoryStore] must satisfy.
///
/// Pass exactly one of [create] (synchronous factory) or [createAsync]
/// (asynchronous factory — backends whose open involves IO, like
/// SQLite). The clock-taking variants enable the expiry cases;
/// backends that cannot take an injected clock simply skip them (they
/// still must pass everything else).
void runStoreContractSuite(
  String name,
  MemoryStore Function()? create, {
  MemoryStore Function(MemoryClock clock)? createWithClock,
  Future<MemoryStore> Function()? createAsync,
  Future<MemoryStore> Function(MemoryClock clock)? createAsyncWithClock,
}) {
  assert((create == null) != (createAsync == null),
      'pass exactly one of create or createAsync');

  Future<MemoryStore> openStore() async =>
      createAsync != null ? createAsync() : create!();

  group('$name: store contract', () {
    test('read of a missing id returns null', () async {
      final store = await openStore();
      expect(await store.read('cart'), isNull);
      await store.close();
    });

    test('a create commits revision 1', () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 1));
      expect(committed.revision, 1);
      expect((await store.read('cart'))!.payload, 1);
      await store.close();
    });

    test('expected N installs N+1; a stale writer gets MemoryConflict and '
        'the winner remains', () async {
      final store = await openStore();
      var generation = '';
      for (var r = 1; r <= 4; r++) {
        final committed = await store.write(
          env('cart', r, generation: generation.isEmpty ? null : generation),
          expected: r == 1
              ? null
              : (revision: r - 1, generation: generation),
        );
        generation = committed.generation;
      }
      await store.write(env('cart', 50, generation: generation),
          expected: (revision: 4, generation: generation));
      await expectLater(
        store.write(env('cart', 99, generation: generation),
            expected: (revision: 4, generation: generation)),
        throwsA(isA<MemoryConflict>()),
      );
      final read = await store.read('cart');
      expect(read!.revision, 5);
      expect(read.payload, 50);
      await store.close();
    });

    test('a retry at the same expected revision commits the next revision',
        () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 1));
      final retried = await store.write(
        env('cart', 1, generation: committed.generation),
        expected: (revision: 1, generation: committed.generation),
      );
      expect(retried.revision, 2);
      expect((await store.read('cart'))!.revision, 2);
      await store.close();
    });

    test('the lost-response retry of a create is a successful no-op',
        () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 7));
      final retried = await store.write(
        env('cart', 7, generation: committed.generation),
      );
      expect(retried.revision, 1);
      expect((await store.read('cart'))!.payload, 7);
      await store.close();
    });

    test('a different payload against a stale expected version is a '
        'conflict, not a retry', () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 7));
      await expectLater(
        store.write(env('cart', 8, generation: committed.generation),
            expected: (revision: 0, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      expect((await store.read('cart'))!.payload, 7);
      await store.close();
    });

    test('remove deletes and a second remove succeeds', () async {
      final store = await openStore();
      await store.write(env('cart', 1));
      await store.remove('cart');
      expect(await store.read('cart'), isNull);
      await store.remove('cart');
      await store.close();
    });

    test('remove(ifVersion) refuses a stale version and leaves the row',
        () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 1));
      await expectLater(
        store.remove('cart',
            ifVersion: (revision: 7, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      expect(await store.read('cart'), isNotNull);
      await store.close();
    });

    test('list returns the stored ids', () async {
      final store = await openStore();
      await store.write(env('a', 1));
      await store.write(env('b', 2));
      expect(await store.list(), unorderedEquals(['a', 'b']));
      await store.close();
    });

    test('close is idempotent; later calls throw StateError', () async {
      final store = await openStore();
      final firstClose = store.close();
      final secondClose = store.close();
      await firstClose;
      await secondClose;
      await expectLater(() => store.read('a'), throwsA(isA<StateError>()));
    });

    // ── generation (the ABA protocol) ──────────────────────────────────

    test('create with G, then revision 2 with G', () async {
      final store = await openStore();
      final first = await store.write(env('cart', 1));
      final g = first.generation;
      final second = await store.write(env('cart', 2, generation: g),
          expected: (revision: 1, generation: g));
      expect(second.revision, 2);
      expect(second.generation, g);
      await store.close();
    });

    test('revision 2 with a different generation at the right expected '
        'revision is MemoryConflict; the winner rides on the conflict',
        () async {
      final store = await openStore();
      final first = await store.write(env('cart', 1));
      try {
        await store.write(env('cart', 2, generation: suiteGenerationB),
            expected: (revision: 1, generation: suiteGenerationB));
        fail('expected MemoryConflict');
      } on MemoryConflict catch (conflict) {
        expect(conflict.stored!.generation, first.generation);
      }
      final read = await store.read('cart');
      expect(read!.revision, 1);
      expect(read.payload, 1);
      await store.close();
    });

    test('remove, create a new life, advance it; the stale writer sends the '
        'old generation and conflicts', () async {
      final store = await openStore();
      await store.write(env('cart', 1));
      await store.remove('cart');
      final b1 = await store.write(env('cart', 10));
      await store.write(env('cart', 11, generation: b1.generation),
          expected: (revision: 1, generation: b1.generation));
      await expectLater(
        store.write(env('cart', 99),
            expected: (revision: 1, generation: suiteGeneration)),
        throwsA(isA<MemoryConflict>()),
      );
      final read = await store.read('cart');
      expect(read!.revision, 2);
      expect(read.payload, 11);
      expect(read.generation, b1.generation);
      await store.close();
    });

    test('a retry of the same content at the same revision commits the '
        'next revision', () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 5));
      await store.write(env('cart', 5, generation: committed.generation),
          expected: (revision: 1, generation: committed.generation));
      final read = await store.read('cart');
      expect(read!.revision, 2);
      expect(read.payload, 5);
      await store.close();
    });

    test('retry with the same payload and a new generation conflicts',
        () async {
      final store = await openStore();
      final committed = await store.write(env('cart', 5));
      await expectLater(
        store.write(env('cart', 5, generation: suiteGenerationB),
            expected: (revision: 1, generation: suiteGenerationB)),
        throwsA(isA<MemoryConflict>()),
      );
      expect((await store.read('cart'))!.generation, committed.generation);
      await store.close();
    });

    test('hostile ids are rejected before any IO', () async {
      final store = await openStore();
      for (final bad in ['.', '..', 'a/b', '', 'x' * 129]) {
        expect(
          () => store.read(bad),
          throwsA(isA<ArgumentError>()),
          reason: 'id "$bad" must be rejected',
        );
      }
      expect(await store.read('cart'), isNull);
      await store.close();
    });

    test('reads return defensive copies (payload aliasing is impossible)',
        () async {
      final store = await openStore();
      await store.write(env('cart', [1, 2]));
      final read = await store.read('cart');
      (read!.payload as List).add(3);
      expect((await store.read('cart'))!.payload, [1, 2]);
      await store.close();
    });

    // ── expiry (C3) ────────────────────────────────────────────────────

    final withClock = createWithClock;
    final withAsyncClock = createAsyncWithClock;
    if (withClock == null && withAsyncClock == null) return;

    Future<MemoryStore> openWithClock(MemoryClock clock) async =>
        withAsyncClock != null ? withAsyncClock(clock) : withClock!(clock);

    test('expired rows read as absent and a create succeeds over them',
        () async {
      final clock = ManualMemoryClock();
      final store = await openWithClock(clock);
      await store.write(env('cart', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      expect(await store.read('cart'), isNotNull);

      clock.advance(const Duration(minutes: 6));
      expect(await store.read('cart'), isNull);
      final recreated = await store.write(env('cart', 2));
      expect(recreated.revision, 1);
      await store.close();
    });

    test('expired rows are excluded from list and purgeExpired removes '
        'them', () async {
      final clock = ManualMemoryClock();
      final store = await openWithClock(clock);
      await store.write(env('a', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      await store.write(env('b', 2));

      clock.advance(const Duration(minutes: 6));
      expect(await store.list(), ['b']);
      expect(await store.purgeExpired(), 1);
      expect(await store.list(), ['b']);
      await store.close();
    });

    test('a stale writer after expiry conflicts instead of reviving the '
        'row', () async {
      final clock = ManualMemoryClock();
      final store = await openWithClock(clock);
      final committed = await store.write(env('cart', 1,
          expiresAt: clock.now().add(const Duration(minutes: 5))));
      clock.advance(const Duration(minutes: 6));
      await expectLater(
        store.write(env('cart', 2, generation: committed.generation),
            expected: (revision: 1, generation: committed.generation)),
        throwsA(isA<MemoryConflict>()),
      );
      await store.close();
    });

    test('a new codec version round-trips through the envelope', () async {
      final clock = ManualMemoryClock();
      final store = await openWithClock(clock);
      final committed =
          await store.write(env('cart', 1, codecVersion: 99));
      expect(committed.codecVersion, 99);
      expect((await store.read('cart'))!.codecVersion, 99);
      await store.close();
    });
  });
}
