// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The temporary compatibility bridge for the `cell_flutter` 1.x → 2.0
/// migration.
///
/// In 2.0.0 the DevTools symbols (`CellRegistry`, `CellRegistryEntry`,
/// `CellPulseRecord`, `CellInspectorOverlay`) were removed from the main
/// `package:cell_flutter/cell_flutter.dart` barrel. This library re-provides
/// the 1.x import shape — the main barrel **plus** the DevTools surface —
/// so existing code keeps compiling while it migrates:
///
/// ```dart
/// // 1.x import shape, restored by the shim:
/// import 'package:cell_flutter_compat/cell_flutter_compat.dart';
/// ```
///
/// **This is a temporary bridge, not a long-term solution.** Migrate to
///
/// ```dart
/// import 'package:cell_flutter/cell_flutter.dart';
/// import 'package:cell_flutter/devtools.dart'; // only if you use DevTools
/// ```
///
/// The library is deprecated as a whole; importing it produces a
/// deprecation warning. `cell_flutter_lints` 1.2 additionally ships the
/// `cell_compat_dual_import` rule, which warns when this library and the
/// core barrel are imported in the same file.
@Deprecated(
  'cell_flutter_compat is a temporary bridge for the 1.x → 2.0 migration. '
  'Import package:cell_flutter/cell_flutter.dart and (for DevTools) '
  'package:cell_flutter/devtools.dart instead.',
)
library cell_flutter_compat;

export 'package:cell_flutter/cell_flutter.dart';
export 'package:cell_flutter/devtools.dart';
