import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

const maxCyclomaticComplexity = 23;

class FunctionComplexity {
  const FunctionComplexity({required this.name, required this.complexity});

  final String name;
  final int complexity;
}

List<FunctionComplexity> analyzeDartComplexity(String source) {
  final parsed = parseString(content: source);
  if (parsed.errors.isNotEmpty) {
    throw FormatException(
      'Could not parse Dart source: ${parsed.errors.first.message}',
    );
  }

  final collector = _ExecutableCollector();
  parsed.unit.accept(collector);
  return collector.results;
}

class _ExecutableCollector extends RecursiveAstVisitor<void> {
  final List<FunctionComplexity> results = <FunctionComplexity>[];

  void _measure(String name, FunctionBody body) {
    final visitor = _ComplexityVisitor();
    body.accept(visitor);
    results.add(FunctionComplexity(name: name, complexity: visitor.score));
    body.accept(this);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _measure(node.name.lexeme, node.functionExpression.body);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _measure(node.name.lexeme, node.body);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _measure('anonymous@${node.offset}', node.body);
  }
}

class _ComplexityVisitor extends RecursiveAstVisitor<void> {
  int score = 1;

  @override
  void visitIfStatement(IfStatement node) {
    score++;
    super.visitIfStatement(node);
  }

  @override
  void visitForStatement(ForStatement node) {
    score++;
    super.visitForStatement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    score++;
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    score++;
    super.visitDoStatement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    score++;
    super.visitConditionalExpression(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    score++;
    super.visitCatchClause(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    final cases = node.members.whereType<SwitchCase>().length;
    score += cases;
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    score++;
    super.visitSwitchExpressionCase(node);
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    if (node.guardedPattern.whenClause == null) score++;
    super.visitSwitchPatternCase(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (const {'&&', '||', '??'}.contains(node.operator.lexeme)) score++;
    super.visitBinaryExpression(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {}

  @override
  void visitMethodDeclaration(MethodDeclaration node) {}

  @override
  void visitFunctionExpression(FunctionExpression node) {}
}

void main() {
  final dartFiles = Directory('lib')
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'));
  var functionCount = 0;
  var maxFound = 0;
  final violations = <String>[];

  for (final file in dartFiles) {
    final relativePath = file.path.replaceAll('\\', '/');
    try {
      for (final result in analyzeDartComplexity(file.readAsStringSync())) {
        functionCount++;
        if (result.complexity > maxFound) maxFound = result.complexity;
        if (result.complexity > maxCyclomaticComplexity) {
          violations.add(
            '$relativePath: ${result.name} = ${result.complexity}',
          );
        }
      }
    } on FormatException catch (error) {
      stderr.writeln('$relativePath: ${error.message}');
      exitCode = 1;
    }
  }

  stdout.writeln(
    'Checked $functionCount Dart functions; maximum complexity $maxFound; '
    'limit $maxCyclomaticComplexity.',
  );
  for (final violation in violations) {
    stderr.writeln(violation);
  }
  if (violations.isNotEmpty) exitCode = 1;
}
