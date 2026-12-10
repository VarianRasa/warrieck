import 'package:flutter/material.dart';
import '../constants/constants.dart';

class AnimatedCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final double? elevation;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;

  const AnimatedCard({
    super.key,
    required this.child,
    this.onTap,
    this.backgroundColor,
    this.elevation,
    this.padding,
    this.borderRadius,
  });

  @override
  State<AnimatedCard> createState() => _AnimatedCardState();
}

class _AnimatedCardState extends State<AnimatedCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cardBorderRadius =
        widget.borderRadius ?? BorderRadius.circular(AppTheme.radiusSmall);

    // Neo-Brutal panels stay put: hover lights the 2px frame cyan instead
    // of scaling or lifting the card.
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Card(
        elevation: 0,
        color: widget.backgroundColor ?? theme.cardTheme.color,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: cardBorderRadius,
          side: BorderSide(
            color: _isHovered
                ? colorScheme.primary
                : colorScheme.outlineVariant,
            width: AppTheme.borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          container: true,
          button: widget.onTap != null,
          enabled: widget.onTap != null,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: cardBorderRadius,
            focusColor: colorScheme.primary.withValues(alpha: 0.12),
            splashColor: colorScheme.primary.withValues(alpha: 0.12),
            child: Padding(
              padding:
                  widget.padding ?? const EdgeInsets.all(AppTheme.spacing16),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
