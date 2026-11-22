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

class _AnimatedCardState extends State<AnimatedCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppTheme.shortAnimation,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.02).animate(
      CurvedAnimation(parent: _controller, curve: AppTheme.defaultCurve),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleHover(bool isHovered) {
    setState(() {
      _isHovered = isHovered;
      if (isHovered) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final borderRadius =
        widget.borderRadius ??
        (theme.cardTheme.shape is RoundedRectangleBorder
            ? (theme.cardTheme.shape as RoundedRectangleBorder).borderRadius
            : BorderRadius.circular(AppTheme.radiusLarge));
    final cardBorderRadius = borderRadius is BorderRadius
        ? borderRadius
        : BorderRadius.circular(AppTheme.radiusLarge);

    return MouseRegion(
      onEnter: (_) => _handleHover(true),
      onExit: (_) => _handleHover(false),
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) => Transform.scale(
          scale: _scaleAnimation.value,
          child: Card(
            elevation: _isHovered
                ? (widget.elevation ??
                          theme.cardTheme.elevation ??
                          AppTheme.elevationMedium) +
                      1
                : widget.elevation ??
                      theme.cardTheme.elevation ??
                      AppTheme.elevationMedium,
            color: widget.backgroundColor ?? theme.cardTheme.color,
            surfaceTintColor: theme.cardTheme.surfaceTintColor,
            shape: RoundedRectangleBorder(borderRadius: cardBorderRadius),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              container: true,
              button: widget.onTap != null,
              enabled: widget.onTap != null,
              child: InkWell(
                onTap: widget.onTap,
                onTapDown: (_) => _controller.forward(),
                onTapUp: (_) => _controller.reverse(),
                onTapCancel: () => _controller.reverse(),
                borderRadius: cardBorderRadius,
                focusColor: colorScheme.primary.withValues(alpha: 0.12),
                splashColor: colorScheme.primary.withValues(alpha: 0.12),
                child: Padding(
                  padding:
                      widget.padding ??
                      const EdgeInsets.all(AppTheme.spacing16),
                  child: child,
                ),
              ),
            ),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}
