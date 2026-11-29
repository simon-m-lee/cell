// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';
import 'dart:io';

import '../envelope.dart';
import '../id.dart';
import '../store.dart';
import '../store_lifecycle.dart';

/// A persistent implementation of [MemoryStore] that stores data as JSON files
/// using `dart:io`.
///
/// This store provides atomic-style file updates and optimistic concurrency
/// control for local filesystems. It supports two modes: a directory-based
/// store where each record is its own file, and a single-file store for
/// managing a specific record.
///
/// ### When to use
/// - **Local Persistence**: The standard choice for mobile applications,
///   desktop tools, or server-side state that must survive process restarts.
/// - **Human-Readable Storage**: Use this when you want the underlying data
///   to be inspectable or editable using standard text editors.
///
/// ### How it works
/// - **Atomic Write Protocol**: To prevent data corruption during crashes,
///   the store writes to a `.tmp` file first. It then flushes the buffer to
///   ensure the OS has received the bytes before renaming the `.tmp` file
///   to the final `.json` name.
/// - **Conflict Resolution**: It performs a read-compare-write cycle using
///   the [MemoryStoreCas] utility to ensure that updates are only applied
///   if the record's revision matches the expected version.
/// - **Case Sensitivity Handling**: On case-insensitive filesystems (like
///   Windows or macOS), the store uses lowercased keys for its internal
///   locks to prevent two different ID cases from modifying the same
///   physical file simultaneously.
///
/// ### Constraints
/// - **In-Process Locking**: Concurrency is managed within the current Dart
///   process. If two different processes or containers access the same
///   directory, the last rename operation will win, potentially overwriting
///   changes. For multi-process locking, a different backend (like Firestore)
///   is recommended.
final class FileMemoryStore implements MemoryStore {
  /// Opens a directory-based store where each record is stored as
  /// `<root>/<id>.json`.
  ///
  /// ### When to use
  /// Use this for collections of data where IDs are mapped to filenames.
  FileMemoryStore.directory(Directory root) : _root = root, _singleFile = null;

  /// Opens a store that manages exactly one record in the specified [file].
  ///
  /// ### When to use
  /// Use this for singleton configuration files or single-record caches.
  ///
  /// ### How it works
  /// The `write` operation requires the envelope's ID to match the existing
  /// record's ID (if present). `read(id)` returns data only if the provided
  /// [id] matches the ID stored inside the file.
  FileMemoryStore.file(File file) : _root = null, _singleFile = file;

  final Directory? _root;

  final File? _singleFile;

  final Map<String, Future<void>> _chains = {};

  final StoreLifecycle _lifecycle = StoreLifecycle('FileMemoryStore is closed');

  /// Validates an ID for compatibility with the filesystem.
  ///
  /// ### How it works
  /// Checks the ID against [MemoryIdGrammar] and explicitly rejects
  /// Windows-reserved device names (e.g., `CON`, `NUL`) to prevent
  /// I/O failures on Windows hosts.
  static void checkId(String id) {
    MemoryIdGrammar.check(id, rejectWindowsReservedNames: true);
  }

  File _fileFor(String id) {
    final root = _root;
    if (root == null) {
      throw StateError(
          'single-file mode does not address records by path id');
    }
    checkId(id);
    return File('${root.path}${Platform.pathSeparator}$id.json');
  }

  File _tmpFor(String id) {
    final root = _root;
    if (root == null) {
      throw StateError(
          'single-file mode does not address records by path id');
    }
    checkId(id);
    return File('${root.path}${Platform.pathSeparator}$id.json.tmp');
  }

  String _chainKey(String id) => id.toLowerCase();

  Future<T> _perId<T>(String id, Future<T> Function() run) {
    final key = _chainKey(id);
    final previous = _chains[key] ?? Future<void>.value();
    final completer = previous.then((_) => run());
    final chain = completer.then<void>((_) {}, onError: (_) {});
    _chains[key] = chain;
    chain.whenComplete(() {
      if (identical(_chains[key], chain)) _chains.remove(key);
    });
    return completer;
  }

  Future<void> _checkCaseCollision(String id) async {
    final root = _root;
    if (root == null || !await root.exists()) return;
    final target = '$id.json';
    try {
      await for (final entry in root.list()) {
        if (entry is! File) continue;
        final name = entry.uri.pathSegments.last;
        if (name == target) continue;
        if (name.endsWith('.json.tmp')) continue;
        if (!name.toLowerCase().endsWith('.json')) continue;
        if (name.toLowerCase() == target.toLowerCase()) {
          throw MemoryCorrupt('id "$id" collides with existing file "$name"');
        }
      }
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot scan ${root.path}',
          path: root.path, cause: e);
    }
  }

  Future<MemoryEnvelope?> _readFile(File file) async {
    if (!await file.exists()) return null;
    final text = await _readText(file.path);
    return _decode(text, file.path);
  }

  Future<MemoryEnvelope?> _readById(String id) async {
    await _checkCaseCollision(id);
    final file = _fileFor(id);
    final tmp = _tmpFor(id);
    final hasJson = await file.exists();
    final hasTmp = await tmp.exists();
    if (hasJson && hasTmp) {
      await _deleteQuietly(tmp);
    } else if (!hasJson && hasTmp) {
      throw MemoryCorrupt(
          'partial write for "$id": only ${tmp.path} exists');
    } else if (!hasJson) {
      return null;
    }
    final envelope = await _readFile(file);
    if (envelope != null && envelope.id != id) {
      throw MemoryCorrupt(
          'envelope id "${envelope.id}" does not match file "$id"');
    }
    return envelope;
  }

  Future<String> _readText(String path) async {
    try {
      return await File(path).readAsString();
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot read $path', path: path, cause: e);
    }
  }

  MemoryEnvelope _decode(String text, String path) {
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

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Ignored: cleanup errors should not block primary operations.
    }
  }

  static const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

  Future<void> _commit(
      File file,
      File tmp,
      MemoryEnvelope envelope,
      int expectedRevision, {
        required bool singleFile,
      }) async {
    await file.parent.create(recursive: true);
    if (!singleFile) {
      await _checkCaseCollision(envelope.id);
    }

    MemoryEnvelope? existing;
    final hasJson = await file.exists();
    final hasTmp = await tmp.exists();
    if (hasJson && hasTmp) await _deleteQuietly(tmp);
    if (hasJson) {
      existing = await _readFile(file);
    } else if (hasTmp) {
      await _deleteQuietly(tmp);
    }
    if (singleFile && existing != null && existing.id != envelope.id) {
      throw MemoryCorrupt(
          'single-file store already holds "${existing.id}"; cannot '
              'write "${envelope.id}" into the same file');
    }
    final storedRevision = existing?.revision ?? 0;
    if (MemoryStoreCas.isIdempotentRetry(existing, envelope, expectedRevision)) {
      return;
    }
    MemoryStoreCas.checkRevision(storedRevision, expectedRevision,
        stored: existing);
    MemoryStoreCas.checkGeneration(existing, envelope, expectedRevision);
    MemoryStoreCas.checkNumbering(envelope, expectedRevision);
    await _writeJsonFile(tmp, envelope);
    try {
      await tmp.rename(file.path);
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot rename ${tmp.path} over ${file.path}',
          path: file.path, cause: e);
    }
    await _deleteQuietly(tmp);
  }

  Future<void> _writeJsonFile(File file, MemoryEnvelope envelope) async {
    final json = _pretty.convert(envelope.toJson());
    try {
      final raf = await file.open(mode: FileMode.write);
      try {
        await raf.writeFrom(utf8.encode(json));
        await raf.flush();
      } finally {
        await raf.close();
      }
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot write ${file.path}',
          path: file.path, cause: e);
    }
  }

  /// Reads a record from the file system.
  ///
  /// ### How it works
  /// In directory mode, it resolves the file path from the ID and reads the
  /// JSON. If a `.tmp` file is found alongside a valid `.json` file, the
  /// `.tmp` file is deleted as it represents a failed previous write.
  @override
  Future<MemoryEnvelope?> read(String id) async {
    return _lifecycle.run(() => _perId(id, () {
      final single = _singleFile;
      if (single != null) {
        return _readSingle(id);
      }
      return _readById(id);
    }));
  }

  Future<MemoryEnvelope?> _readSingle(String id) async {
    final envelope = await _readFile(_singleFile!);
    if (envelope == null || envelope.id == id) return envelope;
    return null;
  }

  /// Writes a record to the file system using atomic replacement.
  ///
  /// ### How it works
  /// 1. Compares the current file revision with [expectedRevision].
  /// 2. Serializes the [envelope] to a `.tmp` file and flushes it to disk.
  /// 3. Renames the `.tmp` file to the target `.json` name.
  ///
  /// ### Errors
  /// Throws [MemoryConflict] if the revision check fails.
  /// Throws [MemoryIoException] if filesystem permissions or hardware issues
  /// prevent the write or rename.
  @override
  Future<void> write(MemoryEnvelope envelope,
      {required int expectedRevision}) async {
    return _lifecycle.run(() => _perId(envelope.id, () {
      final single = _singleFile;
      if (single != null) {
        return _commit(
          single,
          File('${single.path}.tmp'),
          envelope,
          expectedRevision,
          singleFile: true,
        );
      }
      return _commit(
        _fileFor(envelope.id),
        _tmpFor(envelope.id),
        envelope,
        expectedRevision,
        singleFile: false,
      );
    }));
  }

  /// Deletes a record file from the storage directory.
  ///
  /// ### How it works
  /// Deletes both the primary `.json` file and any associated `.tmp` file
  /// for the given [id]. This operation is idempotent; it succeeds if the
  /// files do not exist.
  @override
  Future<void> remove(String id) async {
    return _lifecycle.run(() => _perId(id, () async {
      final single = _singleFile;
      if (single != null) {
        final envelope = await _readSingle(id);
        if (envelope == null) return;
        try {
          if (await single.exists()) await single.delete();
        } on FileSystemException catch (e) {
          throw MemoryIoException('cannot delete ${single.path}',
              path: single.path, cause: e);
        }
        await _deleteQuietly(File('${single.path}.tmp'));
        return;
      }
      final file = _fileFor(id);
      final tmp = _tmpFor(id);
      try {
        if (await file.exists()) await file.delete();
        if (await tmp.exists()) await tmp.delete();
      } on FileSystemException catch (e) {
        throw MemoryIoException('cannot delete ${file.path}',
            path: file.path, cause: e);
      }
    }));
  }

  /// Lists all record IDs currently stored in the directory.
  ///
  /// ### How it works
  /// Scans the directory for files ending in `.json`. It waits for any
  /// in-flight writes to finish before performing the scan to ensure a
  /// settled snapshot of the storage state.
  ///
  /// ### Errors
  /// Throws [MemoryCorrupt] if it encounters a file with an invalid ID
  /// or a case-sensitivity collision.
  @override
  Future<List<String>> list() async {
    final prior = _lifecycle.inflight;
    return _lifecycle.run(() async {
      await Future.wait(prior);
      return _listBody();
    });
  }

  Future<List<String>> _listBody() async {
    final single = _singleFile;
    if (single != null) {
      final envelope = await _readFile(single);
      if (envelope == null) return const [];
      if (!MemoryIdGrammar.isValid(envelope.id)) {
        throw MemoryCorrupt(
            'stored envelope id "${envelope.id}" fails the memory id grammar');
      }
      return [envelope.id];
    }
    final root = _root!;
    if (!await root.exists()) return const [];
    final ids = <String>[];
    final bad = <String>[];
    try {
      await for (final entry in root.list()) {
        if (entry is! File) continue;
        final name = entry.uri.pathSegments.last;
        if (name.endsWith('.json.tmp')) continue;
        if (!name.endsWith('.json')) continue;
        final id = name.substring(0, name.length - '.json'.length);
        if (MemoryIdGrammar.isValid(id)) {
          ids.add(id);
        } else {
          bad.add(name);
        }
      }
    } on FileSystemException catch (e) {
      throw MemoryIoException('cannot list ${root.path}',
          path: root.path, cause: e);
    }
    final seen = <String, String>{};
    for (final id in List<String>.of(ids)) {
      final key = id.toLowerCase();
      final prior = seen[key];
      if (prior != null) {
        bad.add('$id.json (collides with $prior.json)');
        ids.remove(id);
      } else {
        seen[key] = id;
      }
    }
    if (bad.isNotEmpty) {
      bad.sort();
      throw MemoryCorrupt('bad ids in ${root.path}: ${bad.join(', ')}');
    }
    return ids;
  }

  /// Closes the store and prevents further I/O.
  @override
  Future<void> close() async => _lifecycle.close();
}