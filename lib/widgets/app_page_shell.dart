import 'package:flutter/material.dart';

import '../constants/constants.dart';

/// Constrains page content while keeping padding and scrolling consistent.
class AppPageShell extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;
  final Alignment alignment;

  const AppPageShell({
    super.key,
    required this.child,
    this.maxWidth = AppTheme.pageMaxWidth,
    this.scrollable = true,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  EdgeInsets _pagePadding(double width) {
    if (padding != null) {
      return padding!.resolve(TextDirection.ltr);
    }
    if (width >= AppTheme.breakpointExpanded) {
      return const EdgeInsets.all(AppTheme.pagePaddingExpanded);
    }
    if (width >= AppTheme.breakpointMedium) {
      return const EdgeInsets.all(AppTheme.pagePaddingMedium);
    }
    return const EdgeInsets.all(AppTheme.pagePaddingCompact);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
        final padded = Padding(
          padding: _pagePadding(constraints.maxWidth),
          child: content,
        );

        if (!scrollable) {
          return SafeArea(child: padded);
        }

        return SafeArea(
          child: SingleChildScrollView(padding: EdgeInsets.zero, child: padded),
        );
      },
    );
  }
}

/// A full-height responsive shell for setup and active timer content.
class TimerPageShell extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const TimerPageShell({
    super.key,
    required this.child,
    this.maxWidth = AppTheme.timerMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontalPadding = width >= AppTheme.breakpointExpanded
            ? AppTheme.pagePaddingExpanded
            : width >= AppTheme.breakpointMedium
            ? AppTheme.pagePaddingMedium
            : AppTheme.pagePaddingCompact;
        final verticalPadding = width >= AppTheme.breakpointMedium
            ? AppTheme.spacing24
            : AppTheme.spacing16;

        return Container(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - verticalPadding * 2,
                    maxWidth: maxWidth,
                  ),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
