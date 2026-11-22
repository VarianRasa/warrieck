const minimumCoveragePercent = 40.0;

class CoverageSummary {
  const CoverageSummary({required this.coveredLines, required this.totalLines});

  final int coveredLines;
  final int totalLines;

  double get percent => totalLines == 0 ? 0 : coveredLines * 100 / totalLines;

  bool meetsThreshold(double threshold) =>
      totalLines > 0 && percent >= threshold;
}

CoverageSummary parseLcovCoverage(String report) {
  var includeFile = false;
  var totalLines = 0;
  var coveredLines = 0;

  for (final line in report.split(RegExp(r'\r?\n'))) {
    if (line.startsWith('SF:')) {
      final path = line.substring(3).replaceAll('\\', '/');
      final normalizedPath = path.startsWith('./') ? path.substring(2) : path;
      final fileName = normalizedPath.split('/').last;
      includeFile =
          normalizedPath.startsWith('lib/') &&
          fileName.endsWith('.dart') &&
          !fileName.endsWith('.g.dart') &&
          !fileName.endsWith('.freezed.dart') &&
          fileName != 'firebase_options.dart';
      continue;
    }

    if (line == 'end_of_record') {
      includeFile = false;
      continue;
    }

    if (!includeFile || !line.startsWith('DA:')) continue;

    final values = line.substring(3).split(',');
    if (values.length < 2) {
      throw FormatException('Invalid LCOV line record: $line');
    }
    final hits = int.tryParse(values[1]);
    if (hits == null) {
      throw FormatException('Invalid LCOV hit count: $line');
    }

    totalLines++;
    if (hits > 0) coveredLines++;
  }

  return CoverageSummary(coveredLines: coveredLines, totalLines: totalLines);
}
