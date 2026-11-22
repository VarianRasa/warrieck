import 'dart:io';

import 'coverage_threshold.dart';

void main() {
  final reportFile = File('coverage/lcov.info');
  if (!reportFile.existsSync()) {
    stderr.writeln('Coverage report not found: ${reportFile.path}');
    exitCode = 1;
    return;
  }

  try {
    final summary = parseLcovCoverage(reportFile.readAsStringSync());
    stdout.writeln(
      'Application line coverage: ${summary.percent.toStringAsFixed(2)}% '
      '(${summary.coveredLines}/${summary.totalLines}); '
      'minimum: ${minimumCoveragePercent.toStringAsFixed(1)}%',
    );
    if (!summary.meetsThreshold(minimumCoveragePercent)) {
      stderr.writeln('Coverage is below the configured minimum.');
      exitCode = 1;
    }
  } on FormatException catch (error) {
    stderr.writeln('Could not read coverage report: ${error.message}');
    exitCode = 1;
  }
}
