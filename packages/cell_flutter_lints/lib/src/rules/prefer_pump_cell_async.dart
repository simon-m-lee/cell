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
  name: 'cell_prefer_pump_cell_async',
  problemMessage: 'Hand-rolled pump loop waiting for an async cell. Use '
      'pumpCellAsync(cell, {timeout}) instead — it advances the widget-test '
      'clock explicitly and fails with a clear message on timeout.',
  errorSeverity: DiagnosticSeverity.WARNING,
);

/// Detects `testWidgets` bodies that hand-roll a pump loop
/// (`while`/`for` calling `tester.pump*`) instead of `pumpCellAsync`
/// (RFC-005). Syntactic by design.
class PreferPumpCellAsyncRule extends DartLintRule {
  /// Creates the `cell_prefer_pump_cell_async` rule.
  PreferPumpCellAsyncRule() : super(code: _code);

  @override
  void run(
    CustomLintResolver resolver,
    DiagnosticReporter reporter,
    CustomLintContext context,
  ) {
    void checkBody(Expression? body) {
      if (body is! FunctionExpression) {
        return;
      }
      final visitor = _PumpLoopVisitor();
      body.body.accept(visitor);
      final node = visitor.node;
      if (node != null) {
        // Report at the loop itself so `// expect_lint:` comments on the
        // line above match (the custom_lint fixture contract).
        reporter.atNode(node, _code);
      }
    }

    // Analyzer-8.4 adaptation (ARCHITECTURE §15): top-level calls with
    // named arguments can surface as MethodInvocation as well as
    // FunctionExpressionInvocation — register for both.
    context.registry.addFunctionExpressionInvocation((node) {
      final function = node.function;
      final name = function is SimpleIdentifier ? function.name : null;
      if (name != 'testWidgets' && name != 'test') {
        return;
      }
      Expression? body;
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedExpression) continue;
        body = argument;
      }
      checkBody(body);
    });

    context.registry.addMethodInvocation((node) {
      if (node.methodName.name != 'testWidgets' &&
          node.methodName.name != 'test') {
        return;
      }
      Expression? body;
      for (final argument in node.argumentList.arguments) {
        if (argument is NamedExpression) continue;
        body = argument;
      }
      checkBody(body);
    });
  }
}

class _PumpLoopVisitor extends RecursiveAstVisitor<void> {
  AstNode? node;

  @override
  void visitWhileStatement(WhileStatement statement) {
    _checkLoopBody(statement.body, statement);
    super.visitWhileStatement(statement);
  }

  @override
  void visitForStatement(ForStatement statement) {
    _checkLoopBody(statement.body, statement);
    super.visitForStatement(statement);
  }

  void _checkLoopBody(Statement body, AstNode loopNode) {
    if (node != null) return;
    final pumps = _PumpCallFinder();
    body.accept(pumps);
    if (pumps.found) {
      node = loopNode;
    }
  }
}

class _PumpCallFinder extends RecursiveAstVisitor<void> {
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _check(node.methodName.name);
    super.visitMethodInvocation(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _check(node.propertyName.name);
    super.visitPropertyAccess(node);
  }

  void _check(String name) {
    if (name == 'pump' || name == 'pumpAndSettle' || name == 'pumpCellAsync') {
      found = true;
    }
  }
}
