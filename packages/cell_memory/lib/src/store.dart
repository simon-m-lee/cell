// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'envelope.dart';
import 'policy.dart' show MemoryWritePolicy;

/// A revision-generation pair naming the exact record a writer read.
typedef MemoryVersion = ({int revision, String generation});

/// The document a writer proposes before the store assigns the next
/// revision.
///
/// The draft carries everything the committed envelope will carry
/// except [MemoryEnvelope.revision] and [MemoryEnvelope.updatedAt] —
/// the store assigns both inside its atomic section, through
/// [MemoryCas.decide].
final class MemoryDraft {
  /// Creates a write draft.
  MemoryDraft({
    required this.id,
    this.generation,
    required this.codec,
    required this.codecVersion,
    required this.payload,
    this.expiresAt,
    this.sourceCellId,
    this.meta,
  });

  /// The record id.
  final String id;

  /// The generation to carry. Null on a create — the store mints one
  /// inside the atomic section; updates must carry the baseline
  /// generation.
  final String? generation;

  /// The codec name.
  final String codec;

  /// The codec version.
  final int codecVersion;

  /// The JSON-compatible payload.
  final Object? payload;

  /// The expiry stamp, when a `ttl` is configured.
  final DateTime? expiresAt;

  /// The domain cell id, refreshed on every write.
  final String? sourceCellId;

  /// Open extension map.
  final Map<String, Object?>? meta;
}

/// What a store backend can actually guarantee.
///
/// The runtime reads these before relying on a behavior. An
/// application can warn instead of assuming: a store without
/// `crossProcessCas` only protects writers inside this process, and a
/// store without `nativeTtl` still enforces expiry through the
/// runtime's read-side filter.
final class MemoryStoreCapabilities {
  /// Creates a capability declaration.
  const MemoryStoreCapabilities({
    this.crossProcessCas = false,
    this.serverClock = false,
    this.nativeTtl = false,
    this.recommendedPolicy,
  });

  /// Whether compare-and-swap survives concurrent processes.
  final bool crossProcessCas;

  /// Whether the backend supplies its own commit clock (a server-side
  /// timestamp), rather than trusting the writer's clock.
  final bool serverClock;

  /// Whether the backend itself drops expired rows, rather than the
  /// runtime filtering them on read.
  final bool nativeTtl;

  /// A store-recommended write policy, when the backend has a
  /// preferred cadence (for example a Firestore backend that
  /// recommends debouncing). Null means the default policy is fine.
  final MemoryWritePolicy? recommendedPolicy;
}

/// The durable backend contract for `cell_memory`.
///
/// Contract clauses (all enforced by the conformance battery):
///
/// - **C1** [read] is side-effect free and returns a defensive copy. A
///   decoded value never aliases a stored row.
/// - **C2** [write] is atomic per id and runs [MemoryCas.decide]
///   inside the atomic section. The store assigns the revision.
/// - **C3** Expired is equivalent to absent for read, write, CAS and
///   list. Creating over an expired row succeeds.
/// - **C4** Typed errors only: [MemoryCorrupt], [MemoryConflict],
///   [MemoryIoException] and `StateError` after close. Invalid UTF-8
///   is [MemoryCorrupt].
/// - **C5** Ids are validated against `MemoryIdGrammar` before any
///   IO, in every mode.
/// - **C6** [close] is idempotent, drains admitted calls, and later
///   calls throw `StateError`.
/// - **C7** [list] is a settled snapshot, excludes expired rows, and
///   names malformed entries in a [MemoryCorrupt].
/// - **C8** Cross-process atomicity is claimed only if
///   [MemoryStoreCapabilities.crossProcessCas] is true.
///
/// ### When to use
/// Implement [MemoryStore] when writing a new durable backend, or take
/// a `MemoryStore` parameter to stay backend-agnostic. The shipped
/// backends honour the same contract unchanged.
///
/// Do **not** use [MemoryStore] as the primary user surface.
/// Application code depends on `MemoryCell`, which consumes a store
/// internally.
///
/// ### Non-obvious
/// - **The store assigns revisions.** A writer proposes a [MemoryDraft]
///   and an expected [MemoryVersion]; the store decides `commit`,
///   `alreadyApplied` or `conflict` through [MemoryCas.decide] and
///   numbers the committed envelope itself. Caller numbering bugs are
///   impossible.
/// - **One rule engine.** Every backend runs the same pure
///   `MemoryCas.decide`, so the conflict rules cannot drift between
///   backends.
abstract interface class MemoryStore {
  /// The backend's display name.
  String get name;

  /// What this backend can guarantee.
  MemoryStoreCapabilities get capabilities;

  /// Reads the envelope stored under [id], or `null` when absent or
  /// expired (C1, C3).
  ///
  /// **Throws:** [MemoryCorrupt] on unreadable or malformed data;
  /// `StateError` after close.
  Future<MemoryEnvelope?> read(String id);

  /// Atomically installs [draft] under the rules of [MemoryCas.decide]
  /// and returns the committed envelope (C2).
  ///
  /// [expected] is the version the writer read: `null` means "the row
  /// must be absent" (a create); otherwise the store compares revision
  /// and generation. The store assigns the next revision and the
  /// commit instant.
  ///
  /// **Throws:** [MemoryConflict] when the decide step refuses the
  /// write (the stored row rides on the exception when available);
  /// [MemoryCorrupt] on a malformed existing row; [MemoryIoException]
  /// on backend IO failure.
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected});

  /// Deletes the durable record for [id].
  ///
  /// Removing an absent id succeeds. When [ifVersion] is given, a
  /// stored row that does not match it throws [MemoryConflict] and is
  /// left in place.
  Future<void> remove(String id, {MemoryVersion? ifVersion});

  /// Ids this store currently holds, as a settled snapshot excluding
  /// expired rows (C3, C7). Order is unspecified.
  Future<List<String>> list();

  /// Removes every expired row and returns how many were removed.
  ///
  /// [now] overrides the store's clock; omitted it reads the store's
  /// own clock.
  Future<int> purgeExpired({DateTime? now});

  /// Closes the store (C6). Idempotent: a second close returns the
  /// first close's future. Late calls throw `StateError`.
  Future<void> close();
}

/// The result of one compare-and-swap decision.
sealed class MemoryCasResult {
  /// Creates a decision result.
  const MemoryCasResult();
}

/// Commit the draft as revision [nextRevision].
final class MemoryCasCommit extends MemoryCasResult {
  /// Creates a commit decision.
  const MemoryCasCommit(this.nextRevision);

  /// The revision the store must assign.
  final int nextRevision;
}

/// The store already holds this exact content: treat the write as
/// having succeeded and return [stored].
final class MemoryCasAlreadyApplied extends MemoryCasResult {
  /// Creates an already-applied decision.
  const MemoryCasAlreadyApplied(this.stored);

  /// The stored row that already matches the draft.
  final MemoryEnvelope stored;
}

/// The write cannot proceed. [stored] carries the row the store
/// holds, when the backend has it in hand.
final class MemoryCasConflict extends MemoryCasResult {
  /// Creates a conflict decision.
  const MemoryCasConflict(this.stored);

  /// The stored row, when available.
  final MemoryEnvelope? stored;
}

/// The pure compare-and-swap rule engine every store runs inside its
/// atomic section.
///
/// The rules:
///
/// - `expected == null` and stored absent: commit revision 1.
/// - `expected == null` and stored present: `alreadyApplied` if the
///   content matches at revision 1 (lost-response create), otherwise
///   conflict.
/// - Generation mismatch: conflict (the ABA guard), unless
///   `alreadyApplied`.
/// - `expected.revision == stored.revision`: commit `+1`.
/// - `expected.revision + 1 == stored.revision` with the same
///   content: `alreadyApplied` (lost-response update).
/// - Anything else: conflict.
///
/// Content equality means generation, codec, codec version and
/// canonical payload. Revision and `updatedAt` are excluded.
abstract final class MemoryCas {
  /// Decides whether [draft] may land against [stored], given the
  /// version [expected] the writer read.
  ///
  /// [updatedAt] is the commit instant the store will stamp on a
  /// commit; it takes no part in the decision.
  static MemoryCasResult decide({
    required MemoryEnvelope? stored,
    required MemoryDraft draft,
    MemoryVersion? expected,
    required DateTime updatedAt,
  }) {
    if (expected == null) {
      if (stored == null) return const MemoryCasCommit(1);
      final retried = _matches(stored, draft);
      if (retried && stored.revision == 1) {
        return MemoryCasAlreadyApplied(stored);
      }
      return MemoryCasConflict(stored);
    }

    if (stored == null) {
      return const MemoryCasConflict(null);
    }

    final retried = _matches(stored, draft);
    if (retried && stored.revision == expected.revision + 1) {
      return MemoryCasAlreadyApplied(stored);
    }
    if (stored.generation != expected.generation) {
      return MemoryCasConflict(stored);
    }
    if (stored.revision == expected.revision) {
      return MemoryCasCommit(stored.revision + 1);
    }
    return MemoryCasConflict(stored);
  }

  static bool _matches(MemoryEnvelope stored, MemoryDraft draft) =>
      stored.generation == (draft.generation ?? stored.generation) &&
          stored.codec == draft.codec &&
          stored.codecVersion == draft.codecVersion &&
          _payloadEquals(stored.payload, draft.payload);

  static bool _payloadEquals(Object? a, Object? b) =>
      const JsonPayloadKey().keyOf(a) == const JsonPayloadKey().keyOf(b);
}

/// Base type of the store exception hierarchy.
///
/// Subtypes: [MemoryCorrupt], [MemoryIoException], and
/// [MemoryConflict].
sealed class MemoryStoreException implements Exception {
  /// Creates a store exception.
  const MemoryStoreException(this.message);

  /// A human-readable description.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Stored data is unreadable: bad JSON, an unknown schema, a decode
/// failure, or an envelope that fails strict validation.
///
/// **Not a transient error.** A [MemoryCorrupt] means the durable
/// record is wrong and will remain wrong on retry — only a
/// caller-initiated repair can clear it.
final class MemoryCorrupt extends MemoryStoreException {
  /// Creates a corrupt-data error.
  const MemoryCorrupt(super.message);
}

/// A file or backend IO failure, wrapped with the path when known.
///
/// The underlying error is preserved on [cause]. [retryable] marks
/// transient failures the write policy may retry; `MemoryConflict`
/// and `MemoryCorrupt` are never retried regardless.
final class MemoryIoException extends MemoryStoreException {
  /// Creates an IO error with an optional [path], [cause] and
  /// [retryable] flag.
  MemoryIoException(
    String message, {
    this.path,
    this.cause,
    this.retryable = true,
  }) : super(path == null ? message : '$message (path: $path)');

  /// The path the IO touched, when known.
  final String? path;

  /// The underlying error, when known.
  final Object? cause;

  /// Whether a retry might succeed. Corruption and conflicts are
  /// never retried; transient backend failures are.
  final bool retryable;
}

/// The store holds a different version than the writer expected.
///
/// The store leaves the stored record unchanged. [expected] carries
/// the version the writer read; [stored] carries the row the store
/// holds, when the backend has it in hand.
///
/// **Not a fault in the system** — a conflict is the CAS working as
/// designed. The correct reaction is the conflict policy, never "log
/// and give up".
final class MemoryConflict extends MemoryStoreException {
  /// Creates a conflict for [expected] against the stored row.
  MemoryConflict({
    required this.expected,
    this.stored,
  }) : super(
          expected == null
              ? 'create conflict: the row already exists'
              : 'expected revision ${expected.revision} '
                  '(generation ${expected.generation})',
        );

  /// The version the writer expected; null for a create.
  final MemoryVersion? expected;

  /// The row the store holds, when the backend can hand it over.
  final MemoryEnvelope? stored;
}
