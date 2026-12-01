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
  name: 'cell_prefer_form_controller',
  problemMessage: 'This class aggregates several ValueCells with its own '
      'submit/validate logic. Prefer CellFormController (aggregate, validate, '
      'dirtyFields, isValid, submit) — it federates the cells without a new '
      'state primitive.',
  errorSeverity: DiagnosticSeverity.WARNING,
);

/// Detects hand-rolled multi-cell form state: a class with three or more
/// `ValueCell` fields and a `submit`/`validate` method, but no
/// `CellFormController` member (RFC-005). Syntactic by design.
class PreferFormControllerRule extends DartLintRule {
  /// Creates the `cell_prefer_form_controller` rule.
  PreferFormControllerRule() : super(code: _code);

  @override
  void run(
    CustomLintResolver resolver,
    DiagnosticReporter reporter,
    CustomLintContext context,
  ) {
    context.registry.addClassDeclaration((node) {
      var valueCellFields = 0;
      var hasSubmitOrValidate = false;
      var hasController = false;
      for (final member in node.members) {
        if (member is FieldDeclaration) {
          final type = member.fields.type;
          if (type != null) {
            final text = type.toSource();
            if (RegExp(r'ValueCell').hasMatch(text)) {
              valueCellFields += member.fields.variables.length;
            }
            if (text.contains('CellFormController')) {
              hasController = true;
            }
          }
        } else if (member is MethodDeclaration) {
          final name = member.name.lexeme;
          if (name == 'submit' || name == 'validate') {
            hasSubmitOrValidate = true;
          }
        }
      }
      if (valueCellFields >= 3 && hasSubmitOrValidate && !hasController) {
        reporter.atNode(node, _code);
      }
    });
  }
}
