// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// expect_lint fixtures for cell_compat_dual_import.

// The dual import and the deprecated shim are the point of this fixture:
// the analyzer-level diagnostics are suppressed here so only the
// custom_lint rule is observable at the expect_lint marker.
// ignore_for_file: unused_import, unnecessary_import, deprecated_member_use

import 'package:cell_flutter/cell_flutter.dart';
// expect_lint: cell_compat_dual_import
import 'package:cell_flutter_compat/cell_flutter_compat.dart';

// NOT a lint: core-only import.
import 'package:cell_flutter/devtools.dart';

class DualImportFixture {
  void run() {
    final cell = Cell.state<int>(initial: 1);
    CellFlutterDevTools.register('dual', cell.cell);
  }
}
