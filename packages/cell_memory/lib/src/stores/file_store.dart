// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../clock.dart';
import '../envelope.dart';
import '../id.dart';
import '../keyed_serializer.dart';
import '../store.dart';
import '../store_lifecycle.dart';

/// A persistent [MemoryStore] that stores one JSON file per record in
/// a directory: `<root>/<id>.json`.
///
/// ### Guarantees
/// A torn file is never read as a record: writes go to a uniquely
/// named `.tmp` file, are flushed, and are atomically renamed over the
/// record. Reads never mutate the directory. A lone `.tmp` reads as
/// absent — it was never acknowledged, so it is not a record. Stale
/// `.tmp` files are swept on `list`. Concurrent processes cannot
/// clobber each other's temp files because each temp name is unique;
/// compare-and-swap is **in-process only**
/// (`crossProcessCas: false`), which the class claims and no more.
///
/// ### Errors
/// Every failure is a typed error: unreadable bytes, invalid UTF-8,
/// malformed JSON, an unknown schema or a bad id are [MemoryCorrupt];
/// filesystem failures (including directory creation) are
/// [MemoryIoException]; a lost CAS race is [MemoryConflict]; calls
/// after close are `StateError`.
final class FileMemoryStore implements MemoryStore {
  /// Opens a directory-based store where each record is stored as
  /// `<root>/<id>.json`.
  ///
  /// [clock] decides expiry; tests pass a [ManualMemoryClock].
  FileMemoryStore.directory(
    Directory root, {
    MemoryClock clock = const SystemMemoryClock(),
  })  : _root = root,
        _clock = clock;

  final Directory _root;

  final MemoryClock _clock;

  /// The per-id execution chains, case-folded so two id cases cannot
  /// interleave on case-insensitive filesystems.
  final KeyedSerializer _serializer = KeyedSerializer(foldCase: true);

  final StoreLifecycle _lifecycle = StoreLifecycle('FileMemoryStore is closed');

  /// Cached names already present on disk, for the case-collision
  /// check without a directory scan per call. Repopulated by `list`
  /// and swept lazily.
  final Set<String> _nameIndex = {};

  static const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

  /// Validates an ID for compatibility with the filesystem.
  ///
  /// Checks the ID against [MemoryIdGrammar] and explicitly rejects
  /// Windows-reserved device names (e.g., `CON`, `NUL`) to prevent
  /// I/O failures on Windows hosts.
  static void checkId(String id) {
    MemoryIdGrammar.check(id, rejectWindowsReservedNames: true);
  }

  @override
  String get name => 'file';

  @override
  MemoryStoreCapabilities get capabilities =>
      const MemoryStoreCapabilities(crossProcessCas: false);

  File _fileFor(String id) {
    checkId(id);
    return File('${_root.path}${Platform.pathSeparator}$id.json');
  }

  File _tmpFor(String id) {
    checkId(id);
    final unique = _randomHex(8);
    return File('${_root.path}${Platform.pathSeparator}$id.json.$unique.tmp');
  }

  static final Random _random = Random();

  static String _randomHex(int bytes) {
    final buffer = List<int>.generate(bytes, (_) => _random.nextInt(256));
    return buffer.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  Future<MemoryEnvelope?> read(String id) {
    checkId(id);
    return _lifecycle.run(() => _serializer.run(id, () async {
      await _checkCaseCollision(id);
      final file = _fileFor(id);
      if (!await file.exists()) return null;
      final envelope = await _readEnvelopeFile(file);
      if (envelope == null) return null; // expired or unacknowledged tmp
      if (envelope.id != id) {
        throw MemoryCorrupt(
            'envelope id "${envelope.id}" does not match file "$id"');
      }
      if (_isExpired(envelope)) return null;
      return envelope;
    }));
  }

  @override
  Future<MemoryEnvelope> write(MemoryDraft draft, {MemoryVersion? expected}) {
    checkId(draft.id);
    return _lifecycle.run(() => _serializer.run(draft.id, () async {
      await _ensureDirectory();
      await _checkCaseCollision(draft.id);

      final file = _fileFor(draft.id);
      MemoryEnvelope? existing;
      if (await file.exists()) {
        existing = await _readEnvelopeFile(file);
        if (existing != null && existing.id != draft.id) {
          throw MemoryCorrupt('envelope id "${existing.id}" does not '
              'match file "${draft.id}"');
        }
        if (existing != null && _isExpired(existing)) {
          existing = null; // expired is equivalent to absent
        }
      }

      final now = _clock.now();
      final decision = MemoryCas.decide(
        stored: existing,
        draft: draft,
        expected: expected,
        updatedAt: now,
      );
      switch (decision) {
        case MemoryCasCommit(:final nextRevision):
          final generation =
              draft.generation ?? MemoryEnvelope.mintGeneration();
          final committed = MemoryEnvelope(
            id: draft.id,
            revision: nextRevision,
            generation: generation,
            updatedAt: now,
            expiresAt: draft.expiresAt,
            codec: draft.codec,
            codecVersion: draft.codecVersion,
            payload: draft.payload,
            sourceCellId: draft.sourceCellId,
            meta: draft.meta,
          );
          await _writeAtomically(file, committed);
          _nameIndex.add('${draft.id}.json');
          return committed;
        case MemoryCasAlreadyApplied(:final stored):
          return stored;
        case MemoryCasConflict(:final stored):
          throw MemoryConflict(expected: expected, stored: stored);
      }
    }));
  }

  @override
  Future<void> remove(String id, {MemoryVersion? ifVersion}) {
    checkId(id);
    return _lifecycle.run(() => _serializer.run(id, () async {
      await _checkCaseCollision(id);
      final file = _fileFor(id);
      if (!await file.exists()) return;
      if (ifVersion != null) {
        final existing = await _readEnvelopeFile(file);
        if (existing != null &&
            !_isExpired(existing) &&
            (existing.revision != ifVersion.revision ||
                existing.generation != ifVersion.generation)) {
          throw MemoryConflict(expected: ifVersion, stored: existing);
        }
      }
      await _delete(file);
      _nameIndex.remove('$id.json');
    }));
  }

  @override
  Future<List<String>> list() {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      if (!await _root.exists()) return const [];
      final ids = <String>[];
      final bad = <String>[];
      _nameIndex.clear();
      try {
        await for (final entry in _root.list()) {
          if (entry is! File) continue;
          final name = entry.uri.pathSegments.last;
          if (name.endsWith('.tmp')) {
            await _deleteQuietly(entry);
            continue;
          }
          if (!name.endsWith('.json')) continue;
          _nameIndex.add(name);
          final id = name.substring(0, name.length - '.json'.length);
          if (!MemoryIdGrammar.isValid(id)) {
            bad.add(name);
            continue;
          }
          final envelope = await _readEnvelopeFile(entry);
          if (envelope == null) continue;
          if (_isExpired(envelope)) continue;
          if (envelope.id != id) {
            bad.add(name);
            continue;
          }
          ids.add(id);
        }
      } on FileSystemException catch (e) {
        throw MemoryIoException('cannot list ${_root.path}',
            path: _root.path, cause: e);
      }
      final seen = <String, String>{};
      for (final id in List<String>.of(ids)) {
        final key = id.toLowerCase();
        final priorId = seen[key];
        if (priorId != null) {
          bad.add('$id.json (collides with $priorId.json)');
          ids.remove(id);
        } else {
          seen[key] = id;
        }
      }
      if (bad.isNotEmpty) {
        bad.sort();
        throw MemoryCorrupt('bad ids in ${_root.path}: ${bad.join(', ')}');
      }
      return ids;
    });
  }

  @override
  Future<int> purgeExpired({DateTime? now}) {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      if (!await _root.exists()) return 0;
      final instant = now ?? _clock.now();
      var removed = 0;
      try {
        await for (final entry in _root.list()) {
          if (entry is! File) continue;
          final name = entry.uri.pathSegments.last;
          if (!name.endsWith('.json')) continue;
          final envelope = await _readEnvelopeFile(entry);
          if (envelope == null) continue;
          if (_isExpired(envelope, instant)) {
            await _delete(entry);
            _nameIndex.remove(name);
            removed++;
          }
        }
      } on FileSystemException catch (e) {
        throw MemoryIoException('cannot purge ${_root.path}',
            path: _root.path, cause: e);
      }
      return removed;
    });
  }

  @override
  Future<void> close() async => _lifecycle.close();

  // ── internals ──────────────────────────────────────────────────────

  Future<void> _ensureDirectory() async {
    try {
      await _root.create(recursive: true);
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot create directory ${_root.path}',
          path: _root.path, cause: e, retryable: false);
    }
  }

  Future<void> _checkCaseCollision(String id) async {
    if (!await _root.exists()) return;
    final target = '$id.json';
    try {
      if (_nameIndex.isEmpty) {
        await for (final entry in _root.list()) {
          if (entry is File) _nameIndex.add(entry.uri.pathSegments.last);
        }
      }
      for (final name in _nameIndex.toList()) {
        if (name == target) continue;
        if (!name.endsWith('.json')) continue;
        if (name.toLowerCase() == target.toLowerCase()) {
          throw MemoryCorrupt('id "$id" collides with existing file "$name"');
        }
      }
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot scan ${_root.path}',
          path: _root.path, cause: e);
    }
  }

  Future<MemoryEnvelope?> _readEnvelopeFile(File file) async {
    final text = await _readText(file.path);
    return _decode(text, file.path);
  }

  Future<String> _readText(String path) async {
    final List<int> bytes;
    try {
      bytes = await File(path).readAsBytes();
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot read $path', path: path, cause: e);
    }
    try {
      return utf8.decode(bytes);
    } on FormatException catch (e) {
      throw MemoryCorrupt('invalid UTF-8 in $path: ${e.message}');
    }
  }

  MemoryEnvelope? _decode(String text, String path) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (e) {
      throw MemoryCorrupt('invalid JSON in $path: ${e.message}');
    }
    if (decoded is! Map<String, Object?>) {
      throw MemoryCorrupt('envelope in $path is not a JSON object');
    }
    try {
      return MemoryEnvelope.fromJson(decoded);
    } on MemoryCorrupt {
      rethrow;
    } catch (e) {
      throw MemoryCorrupt('cannot decode envelope in $path: $e');
    }
  }

  Future<void> _writeAtomically(File file, MemoryEnvelope envelope) async {
    final tmp = _tmpFor(envelope.id);
    final json = _pretty.convert(envelope.toJson());
    try {
      final raf = await tmp.open(mode: FileMode.write);
      try {
        await raf.writeFrom(utf8.encode(json));
        await raf.flush();
      } finally {
        await raf.close();
      }
      await tmp.rename(file.path);
    } on FileSystemException catch (e) {
      await _deleteQuietly(tmp);
      throw MemoryIoException('cannot commit ${file.path}',
          path: file.path, cause: e);
    }
  }

  Future<void> _delete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot delete ${file.path}',
          path: file.path, cause: e);
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Cleanup errors must not block primary operations.
    }
  }

  bool _isExpired(MemoryEnvelope envelope, [DateTime? now]) {
    final expiresAt = envelope.expiresAt;
    if (expiresAt == null) return false;
    return !(now ?? _clock.now()).isBefore(expiresAt);
  }
}
