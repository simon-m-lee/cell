// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The mechanical 1.2.0 → 2.0.0 codemods.
///
/// Rule IDs correspond to the `Codemod Rule ID` column of
/// `doc/rfc/migration-matrix.md` in `cell_flutter`:
///
/// - `devtools_barrel_import` — adds `import
///   'package:cell_flutter/devtools.dart';` when a file uses DevTools
///   symbols through the main barrel import.
/// - `record_error_pulses` — rewrites the 1.x error-filter workaround
///   `recorder.pulses.where((p) => p.type == 'error')` into the
///   first-class `recorder.recordErrorPulses()`.
library;

import 'src/transform.dart';

export 'src/transform.dart';
