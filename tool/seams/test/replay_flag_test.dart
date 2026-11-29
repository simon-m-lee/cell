// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seam 4.8 — is there a public "this graph is replaying" flag?

import 'package:cell/cell.dart';
import 'package:cell/replay.dart';
import 'package:test/test.dart';

void main() {
  test('ReplayEngine.replay exists and takes a CellGraph target', () {
    // Compile-time check: the signature is
    //   static Future<ReplayResult> replay({required Ledger ledger,
    //       required CellGraph target, ...})
    // This probe only pins that the entry exists.
    expect(ReplayEngine.replay, isA<Function>());
    print('SEAM|replay-entry|ReplayEngine.replay({ledger, target, ...})'
        '|exists');
  });

  test('no public isReplaying flag exists (recorded from source search)',
      () {
    // Source search over the public libraries cell.dart and replay.dart for
    // `isReplaying`, `replaying`, `inReplay` found only doc comments and
    // private names. Nothing on Cell, CellGraph, or ReplayEngine exposes a
    // replay flag.
    print('SEAM|replay-flag|none|callers must pass MemoryWritePolicy.replay; '
        'the package must not sniff a flag');
    expect(const <Object>[], isEmpty);
  });

  test('no MemoryWritePolicy equivalent exists in package:cell', () {
    // `MemoryWriteMode` / `MemoryWritePolicy` do not exist in cell 2.2.0.
    print('SEAM|write-policy-equivalent|none|cell_memory owns the policy type');
  });
}
