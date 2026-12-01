// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/error/error.dart' show DiagnosticSeverity;
import 'package:analyzer/error/listener.dart' show DiagnosticReporter;
import 'package:custom_lint_builder/custom_lint_builder.dart';

const _code = LintCode(
  name: 'cell_compat_dual_import',
  problemMessage: 'Both cell_flutter and the cell_flutter_compat shim are '
      'imported. The shim is a temporary bridge — migrate to '
      'package:cell_flutter/cell_flutter.dart (+ devtools.dart) and drop '
      'the compat import.',
  errorSeverity: DiagnosticSeverity.WARNING,
);

const _coreImport = 'package:cell_flutter/cell_flutter.dart';
const _compatImport = 'package:cell_flutter_compat/cell_flutter_compat.dart';

/// Warns when the core barrel and the compat shim are imported in the same
/// file (Phase 2.6c / RFC-005). The shim re-exports the core barrel, so a
/// dual import is redundant at best and double-registration-prone at
/// worst.
class CompatDualImportRule extends DartLintRule {
  /// Creates the `cell_compat_dual_import` rule.
  CompatDualImportRule() : super(code: _code);

  @override
  void run(
    CustomLintResolver resolver,
    DiagnosticReporter reporter,
    CustomLintContext context,
  ) {
    context.registry.addCompilationUnit((node) {
      ImportDirective? compat;
      var core = false;
      for (final directive in node.directives) {
        if (directive is! ImportDirective) continue;
        final uri = directive.uri.stringValue;
        if (uri == _compatImport) {
          compat = directive;
        } else if (uri == _coreImport) {
          core = true;
        }
      }
      if (core && compat != null) {
        reporter.atNode(compat.uri, _code);
      }
    });
  }
}
