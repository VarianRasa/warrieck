import 'package:flutter/material.dart';

import '../constants/constants.dart';

class TimerDisplay extends StatelessWidget {
  final String time;
  final String? label;
  final String? supportingText;
  final Color? accentColor;
  final IconData? icon;
  final bool prominent;

  const TimerDisplay({
    super.key,
    required this.time,
    this.label,
    this.supportingText,
    this.accentColor,
    this.icon,
    this.prominent = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = accentColor ?? scheme.primary;
    final heroColor = Color.alphaBlend(
      accent.withValues(alpha: 0.13),
      scheme.surfaceContainerLow,
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: [
        if (label != null) label!,
        time,
        if (supportingText != null) supportingText!,
      ].join(', '),
      child: Card(
        color: heroColor,
        surfaceTintColor: accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
          side: BorderSide(color: accent.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacing24,
            vertical: AppTheme.spacing32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != null || icon != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: accent),
                      const SizedBox(width: AppTheme.spacing8),
                    ],
                    if (label != null)
                      Text(
                        label!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                  ],
                ),
              if (label != null || icon != null)
                const SizedBox(height: AppTheme.spacing12),
              Text(
                time,
                textAlign: TextAlign.center,
                style:
                    (prominent
                            ? theme.textTheme.displayLarge
                            : theme.textTheme.displayMedium)
                        ?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                          height: 1,
                        ),
              ),
              if (supportingText != null) ...[
                const SizedBox(height: AppTheme.spacing12),
                Text(
                  supportingText!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
