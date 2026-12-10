import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/constants.dart';
import 'paper_panel.dart';

/// The countdown well from the Figma Interval Timer Studio: a recessed
/// obsidian clock panel (surfaceContainerLowest) framed by a bold 2px
/// border, carrying the tick ruler and the oversized Source Code Pro
/// tabular numerals. The phase label sits below the well next to its icon.
class TimerDisplay extends StatelessWidget {
  final String time;
  final String? label;
  final String? supportingText;
  final Color? accentColor;
  final IconData? icon;
  final bool prominent;

  /// Elapsed fraction of the current phase (0–1) for the tick marker;
  /// null renders a neutral ruler (setup preview).
  final double? progress;

  /// Fractions where rest phases begin, printed as "R" under the ruler.
  final List<double> restMarkers;

  const TimerDisplay({
    super.key,
    required this.time,
    this.label,
    this.supportingText,
    this.accentColor,
    this.icon,
    this.prominent = true,
    this.progress,
    this.restMarkers = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = accentColor ?? scheme.primary;

    return Semantics(
      container: true,
      liveRegion: true,
      label: [
        if (label != null) label!,
        time,
        if (supportingText != null) supportingText!,
      ].join(', '),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              border: Border.all(
                color: scheme.outlineVariant,
                width: AppTheme.borderWidth,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.spacing16,
                AppTheme.spacing12,
                AppTheme.spacing16,
                AppTheme.spacing20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TickStrip(
                    accentColor: accent,
                    progress: progress,
                    restMarkers: restMarkers,
                  ),
                  const SizedBox(height: AppTheme.spacing8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      time,
                      textAlign: TextAlign.center,
                      style:
                          GoogleFonts.sourceCodePro(
                            fontSize: prominent ? 96 : 64,
                            fontWeight: FontWeight.w700,
                            letterSpacing: prominent ? -2 : -1.5,
                            height: 1,
                            color: scheme.onSurface,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (label != null || icon != null || supportingText != null) ...[
            const SizedBox(height: AppTheme.spacing12),
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: accent),
                  const SizedBox(width: AppTheme.spacing8),
                ],
                if (label != null)
                  Text(
                    label!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                const SizedBox(width: AppTheme.spacing12),
                Expanded(
                  child: Divider(
                    color: scheme.outlineVariant,
                    thickness: AppTheme.hairlineWidth,
                    height: 1,
                  ),
                ),
                if (supportingText != null) ...[
                  const SizedBox(width: AppTheme.spacing12),
                  Flexible(
                    child: Text(
                      supportingText!,
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
