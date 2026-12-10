import 'package:flutter/material.dart';

import '../constants/constants.dart';

/// Decoration of a Neo-Brutal panel: a flat container framed by a bold 2px
/// slate border at zero radius. (File name kept from the previous paper
/// system to avoid churn across call sites; the look is fully replaced.)
BoxDecoration paperPanelDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: scheme.surfaceContainer,
    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
    border: Border.all(
      color: scheme.outlineVariant,
      width: AppTheme.borderWidth,
    ),
  );
}

/// A label-left / value-right row divided from its neighbours by a 1px
/// slate line — the setting rows of the Figma studio ("Rounds … 8").
class HairlineRow extends StatelessWidget {
  final String label;
  final String value;
  final bool showDivider;

  const HairlineRow({
    super.key,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacing16,
        vertical: AppTheme.spacing12,
      ),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outlineVariant,
                  width: AppTheme.hairlineWidth,
                ),
              )
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// The horizontal tick ruler printed above the countdown. [progress]
/// (0–1, when known) marks the current tick in accent; [restMarkers]
/// prints a small "R" under each rest start.
class TickStrip extends StatelessWidget {
  final Color accentColor;

  /// Fraction of elapsed phase time, or null for a neutral preview ruler.
  final double? progress;
  final List<double> restMarkers;

  const TickStrip({
    super.key,
    required this.accentColor,
    this.progress,
    this.restMarkers = const [],
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 36,
      width: double.infinity,
      child: CustomPaint(
        painter: _TickStripPainter(
          tickColor: scheme.onSurfaceVariant.withValues(alpha: 0.55),
          accentColor: accentColor,
          markerColor: scheme.onSurfaceVariant,
          progress: progress,
          restMarkers: restMarkers,
        ),
      ),
    );
  }
}

class _TickStripPainter extends CustomPainter {
  final Color tickColor;
  final Color accentColor;
  final Color markerColor;
  final double? progress;
  final List<double> restMarkers;

  const _TickStripPainter({
    required this.tickColor,
    required this.accentColor,
    required this.markerColor,
    this.progress,
    this.restMarkers = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 7.0;
    final count = (size.width / spacing).floor();
    if (count <= 0) return;
    final markerX = progress == null
        ? null
        : (progress!.clamp(0.0, 1.0) * size.width);
    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 2;
    final accentPaint = Paint()
      ..color = accentColor
      ..strokeWidth = 3;
    for (var i = 0; i <= count; i++) {
      final x = i * spacing;
      final tall = i % 5 == 0;
      final isAccent = markerX != null && (x - markerX).abs() <= spacing / 2;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, tall ? 20 : 13),
        isAccent ? accentPaint : tickPaint,
      );
    }
    for (final marker in restMarkers) {
      final painter = TextPainter(
        text: TextSpan(
          text: 'R',
          style: TextStyle(
            color: markerColor,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(marker.clamp(0.0, 1.0) * size.width, 22));
    }
  }

  @override
  bool shouldRepaint(covariant _TickStripPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.tickColor != tickColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.restMarkers != restMarkers;
  }
}
