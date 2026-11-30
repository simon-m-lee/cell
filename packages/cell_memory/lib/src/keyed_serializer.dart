// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

/// A per-id FIFO chain shared by every store backend.
///
/// Two operations on the same id never interleave: the second starts
/// only after the first settles. Different ids run concurrently. The
/// chain itself never rejects — an operation's error reaches its own
/// caller while later work on the id proceeds.
///
/// ### When to use
/// Backends only. The in-memory store uses it for serialization; the
/// file store uses the case-folding variant so `ReadMe` and `readme`
/// cannot both own a row on case-insensitive filesystems.
///
/// Do **not** use in application code.
final class KeyedSerializer {
  /// Creates a serializer.
  ///
  /// With [foldCase] true, keys are compared case-insensitively and
  /// share one chain — the Windows/macOS case-collision guard.
  KeyedSerializer({bool foldCase = false}) : _foldCase = foldCase;

  final bool _foldCase;

  final Map<String, Future<void>> _chains = {};

  String _normalize(String key) => _foldCase ? key.toLowerCase() : key;

  /// Runs [op] at the tail of [key]'s chain and returns its future.
  ///
  /// A synchronous throw from [op] is returned as a rejected future,
  /// never thrown on this stack; the chain always advances.
  Future<T> run<T>(String key, Future<T> Function() op) {
    final normalized = _normalize(key);
    final previous = _chains[normalized] ?? Future<void>.value();
    late final Future<T> result;
    final link = previous.then((_) {
      try {
        return op();
      } catch (error, stack) {
        return Future<T>.error(error, stack);
      }
    });
    result = link;

    // The chain itself must never reject or later work on the id
    // would be skipped; the returned future carries the error to the
    // caller.
    final chain = result.then<void>((_) {}, onError: (_) {});
    _chains[normalized] = chain;

    // Drop the entry once this link is the tail, so long-lived stores
    // do not grow a map entry per id touched.
    chain.whenComplete(() {
      if (identical(_chains[normalized], chain)) _chains.remove(normalized);
    });
    return result;
  }
}
