// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Defines the shared naming conventions and validation rules for identifiers used
/// across all memory backends.
///
/// This library ensures that identifiers used for persistent storage are
/// compatible with various storage environments, including filesystems and
/// cloud databases.
library;

/// A utility class for validating the structure of memory identifiers.
///
/// [MemoryIdGrammar] enforces a consistent naming format for keys or IDs used
/// in storage backends. It ensures that identifiers are safe to use as file
/// names or document IDs by restricting character sets and reserved keywords.
///
/// ### Naming Constraints
/// *   **Length**: Between 1 and 128 characters.
/// *   **Characters**: Only alphanumeric characters, dots (`.`), underscores (`_`),
///     and hyphens (`-`) are allowed.
/// *   **Path Safety**: Identifiers cannot be `.` or `..` and cannot contain
///     directory separators.
///
/// ### Backend Compatibility
/// Different backends have different strictness requirements:
/// *   **Filesystem**: Requires the rejection of Windows-reserved device names
///     (e.g., `CON`, `NUL`).
/// *   **Database (e.g., Firestore)**: Generally more permissive and may accept
///     names that a filesystem would reject.
final class MemoryIdGrammar {
  /// The regular expression defining the allowed character set and length.
  ///
  /// Matches strings containing only `A-Z`, `a-z`, `0-9`, `.`, `_`, and `-`,
  /// with a total length between 1 and 128.
  static final RegExp pattern = RegExp(r'^[A-Za-z0-9._-]{1,128}$');

  /// Identifiers reserved by the Windows operating system.
  ///
  /// These names (e.g., `CON`, `PRN`, `AUX`) are reserved for system devices
  /// and cannot be used as filenames on Windows, even if they have an extension.
  static final RegExp windowsReserved =
  RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])$', caseSensitive: false);

  /// Validates whether the given [id] satisfies the basic grammar rules.
  ///
  /// Returns `true` if the ID is valid. This method does not throw exceptions
  /// and is intended for use in filtering collections or pre-validation logic.
  static bool isValid(String id) =>
      id != '.' && id != '..' && pattern.hasMatch(id);

  /// Validates the [id] and throws an [ArgumentError] if it is invalid.
  ///
  /// This is the authoritative validation check. It should be called before
  /// performing any I/O operations to catch malformed identifiers early.
  ///
  /// ### Parameters
  /// *   [id] — The identifier to validate.
  /// *   [rejectWindowsReservedNames] — If `true`, the validator also rejects
  ///     names reserved by Windows. Enable this for filesystem-based storage.
  ///
  /// ### Throws
  /// *   [ArgumentError] — If the ID is empty, too long, contains invalid
  ///     characters, or is a reserved name.
  static void check(String id, {bool rejectWindowsReservedNames = false}) {
    if (!isValid(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'memory id must match ^[A-Za-z0-9._-]{1,128}\$ and be one path '
            'segment (no separators, not "." or "..")',
      );
    }
    if (rejectWindowsReservedNames && windowsReserved.hasMatch(id)) {
      throw ArgumentError.value(
        id,
        'id',
        'memory id is a reserved device name on Windows',
      );
    }
  }
}