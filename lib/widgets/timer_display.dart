import 'package:flutter/material.dart';

import '../constants/constants.dart';
import 'paper_panel.dart';

/// The countdown readout from the reference comp: a pale mint band carrying
/// the tick ruler and the oversized tabular numerals, with the phase label
/// printed at the band's left edge below it.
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
    final accent = accentColor ?? scheme.secondary;
    final bandColor = Color.alphaBlend(
      accent.withValues(alpha: 0.15),
      scheme.surfaceContainerLowest,
    );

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
              color: bandColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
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
                            (prominent
                                    ? theme.textTheme.displayLarge
                                    : theme.textTheme.displayMedium)
                                ?.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                  fontSize: prominent ? 88 : 56,
                                  letterSpacing: prominent ? -2.5 : -1.5,
                                  height: 1,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                      ),
                    ),
                  ],
                ),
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
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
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
