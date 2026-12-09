import 'package:flutter/material.dart';

import '../constants/constants.dart';
import 'paper_panel.dart';

/// Constrains page content while keeping padding and scrolling consistent.
///
/// By default the content sits on the reference "sheet": a flat panel with a
/// 1px ink frame inset from the grey page ground. Nested usages (content
/// already inside a framed shell, e.g. timer views) pass `framed: false`.
class AppPageShell extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;
  final Alignment alignment;
  final bool framed;

  const AppPageShell({
    super.key,
    required this.child,
    this.maxWidth = AppTheme.pageMaxWidth,
    this.scrollable = true,
    this.padding,
    this.alignment = Alignment.topCenter,
    this.framed = true,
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
        final outerPadding = framed
            ? const EdgeInsets.all(AppTheme.panelOuterMargin)
            : EdgeInsets.zero;
        final framedChild = framed
            ? Container(
                decoration: paperPanelDecoration(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                  child: Padding(
                    padding: _pagePadding(constraints.maxWidth),
                    child: content,
                  ),
                ),
              )
            : Padding(
                padding: _pagePadding(constraints.maxWidth),
                child: content,
              );
        final padded = Padding(padding: outerPadding, child: framedChild);

        if (!scrollable) {
          return ColoredBox(
            color: framed
                ? Theme.of(context).scaffoldBackgroundColor
                : Colors.transparent,
            child: SafeArea(child: padded),
          );
        }

        return ColoredBox(
          color: framed
              ? Theme.of(context).scaffoldBackgroundColor
              : Colors.transparent,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.zero,
              child: padded,
            ),
          ),
        );
      },
    );
  }
}

/// A full-height responsive shell for setup and active timer content. The
/// timer sheet is the tallest expression of the reference panel: framed,
/// with the work centred inside the frame.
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
        final innerPadding = width >= AppTheme.breakpointMedium
            ? AppTheme.pagePaddingMedium
            : AppTheme.pagePaddingCompact;
        final verticalPadding = width >= AppTheme.breakpointMedium
            ? AppTheme.spacing24
            : AppTheme.spacing16;

        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.panelOuterMargin),
              child: Container(
                decoration: paperPanelDecoration(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: innerPadding,
                      vertical: verticalPadding,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight:
                              constraints.maxHeight -
                              verticalPadding * 2 -
                              AppTheme.panelOuterMargin * 2,
                          maxWidth: maxWidth,
                        ),
                        child: Center(child: child),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
