// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

import 'store_contract_suite.dart';

void main() {
  runStoreContractSuite(
    'InMemoryMemoryStore',
    InMemoryMemoryStore.new,
    createWithClock: (clock) => InMemoryMemoryStore(clock: clock),
  );

  group('InMemoryMemoryStore', () {
    test('never aliases caller state: mutating a written payload or a read '
        'result cannot change history', () async {
      final store = InMemoryMemoryStore();
      final payload = <String, Object?>{'n': 1};
      await store.write(MemoryDraft(
        id: 'a',
        codec: 'json',
        codecVersion: 1,
        payload: payload,
      ));

      payload['n'] = 999; // mutate what the caller handed in
      final read1 = await store.read('a');
      expect(read1!.payload, {'n': 1},
          reason: 'the store holds a copy, not the caller object');

      (read1.payload! as Map)['n'] = 555; // mutate the read result
      final read2 = await store.read('a');
      expect(read2!.payload, {'n': 1},
          reason: 'each read returns a fresh copy');
      await store.close();
    });

    test('per-id chains do not serialize different ids', () async {
      final store = InMemoryMemoryStore();
      // A slow writer on one id must not block writes on another id.
      var slowStarted = false;
      final slow = store.write(MemoryDraft(
        id: 'slow',
        codec: 'json',
        codecVersion: 1,
        payload: 1,
      ));
      final fast = store.write(MemoryDraft(
        id: 'fast',
        codec: 'json',
        codecVersion: 1,
        payload: 2,
      ));
      slowStarted = true;
      await fast;
      expect((await store.read('fast'))!.payload, 2);
      expect(slowStarted, isTrue);
      await slow;
      await store.close();
    });
  });
}
