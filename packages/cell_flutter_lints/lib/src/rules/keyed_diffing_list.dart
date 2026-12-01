// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart' show DiagnosticSeverity;
import 'package:analyzer/error/listener.dart' show DiagnosticReporter;
import 'package:custom_lint_builder/custom_lint_builder.dart';

const _code = LintCode(
  name: 'cell_keyed_diffing_list',
  problemMessage: 'CellListView.builder with per-item CellBuilder content '
      'rebuilds rows by index. Use CellListView.diffed(keyOf: ...) (or '
      '.keyed(itemKey: ...)) so item state survives reorders and mutations.',
  errorSeverity: DiagnosticSeverity.INFO,
);

/// Detects a `CellListView.builder` whose `itemBuilder` composes per-item
/// `CellBuilder`s — stateful per-row content in a non-diffing list
/// (RFC-005). Syntactic by design; `.diffed`/`.keyed` are the fix.
class KeyedDiffingListRule extends DartLintRule {
  /// Creates the `cell_keyed_diffing_list` rule.
  KeyedDiffingListRule() : super(code: _code);

  @override
  void run(
    CustomLintResolver resolver,
    DiagnosticReporter reporter,
    CustomLintContext context,
  ) {
    context.registry.addInstanceCreationExpression((node) {
      final type = node.constructorName.type;
      final ctor = node.constructorName.name;
      if (type.name.lexeme != 'CellListView') return;
      if (ctor != null && ctor.name != 'builder') return;
      if (ctor == null) return; // unnamed constructor does not exist

      final builderArg = node.argumentList.arguments
          .whereType<NamedExpression>()
          .where((a) => a.name.label.name == 'itemBuilder')
          .firstOrNull;
      if (builderArg == null) return;

      final visitor = _PerItemCellBuilderFinder();
      builderArg.expression.accept(visitor);
      if (visitor.found) {
        reporter.atNode(node.constructorName, _code);
      }
    });
  }
}

class _PerItemCellBuilderFinder extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'CellBuilder') {
      found = true;
    }
    super.visitInstanceCreationExpression(node);
  }
}
