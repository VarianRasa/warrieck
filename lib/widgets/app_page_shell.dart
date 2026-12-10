import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/constants.dart';
import '../providers/workout_history_provider.dart';
import '../services/workout_statistics_service.dart';

/// The Neo-Brutal page world (docs/warrieck_design_system.md + Figma):
/// a persistent left rail on wide screens, content scrolling beside it;
/// on compact screens a bottom navigation bar. Screens keep owning their
/// [Scaffold]/body — [NeoScaffold] is used at the top of each screen's
/// build method instead of a plain Scaffold so the rail spans the full
/// viewport height next to the workspace header, exactly like the Figma
/// frames. The legacy [AppPageShell]/[TimerPageShell] remain pure layout
/// helpers (padding + max-width centering) with no frame of their own.
///
/// [framed] is retained for API compatibility: the new world has no inset
/// sheet, so both values render the same flat region.

class NeoScaffold extends StatelessWidget {
  final Widget body;
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBackButton;
  final PreferredSizeWidget? appBar;
  final bool useHeaderBand;

  const NeoScaffold({
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.showBackButton = false,
    this.appBar,
    this.useHeaderBand = true,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final bool showRail = width >= AppTheme.railCollapsedBreakpoint;
    final bool collapsed = showRail && width < AppTheme.railBreakpoint;

    final Widget workspace;
    if (appBar != null) {
      workspace = Scaffold(appBar: appBar, body: body);
    } else if (useHeaderBand && title != null) {
      workspace = Scaffold(
        body: Column(
          children: [
            AppHeaderBand(
              title: title!,
              subtitle: subtitle,
              leading: showBackButton ? const HeaderBackButton() : null,
              actions: actions,
            ),
            Expanded(child: body),
          ],
        ),
      );
    } else {
      workspace = Scaffold(body: body);
    }

    if (!showRail) {
      return _NeoBottomNav(child: workspace);
    }
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NavigationRail(collapsed: collapsed),
          Expanded(child: workspace),
        ],
      ),
    );
  }
}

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
    if (padding != null) return padding!.resolve(TextDirection.ltr);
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
          return ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(child: padded),
          );
        }
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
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

/// A full-height responsive shell for setup and active timer content.
/// Timer content is centred vertically against the viewport rather than
/// scrolled from the top.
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
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: innerPadding,
                vertical: verticalPadding,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    // At the largest text scales the header band can leave
                    // less height than the padding alone; clamp so the
                    // constraints stay valid and the scroll view takes over.
                    minHeight: constraints.maxHeight.isFinite
                        ? (constraints.maxHeight - verticalPadding * 2).clamp(
                            0,
                            double.infinity,
                          )
                        : 0,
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

/// Persistent left rail from the Figma frames: brand mark, four section
/// links, and a streak status footer. Active state follows the current
/// GoRouter location; sections use `go` so the back stack stays flat.
String? _routerPath(BuildContext context) {
  try {
    return GoRouterState.of(context).uri.path;
  } catch (_) {
    // Screens pumped in widget tests without a GoRouter have no location;
    // the rail simply highlights Dashboard.
    return null;
  }
}

class _NavigationRail extends ConsumerWidget {
  final bool collapsed;

  const _NavigationRail({required this.collapsed});

  static const _destinations = <({IconData icon, String label, String path})>[
    (icon: Icons.grid_view_rounded, label: 'Dashboard', path: '/'),
    (
      icon: Icons.timer_outlined,
      label: 'Interval Timer',
      path: '/tabata-setup',
    ),
    (icon: Icons.history_rounded, label: 'Workout History', path: '/history'),
    (icon: Icons.settings_outlined, label: 'Settings', path: '/settings'),
  ];

  String _activePath(BuildContext context) {
    final location = _routerPath(context) ?? '/';
    if (location.startsWith('/history')) return '/history';
    if (location.startsWith('/settings')) return '/settings';
    if (location.contains('-setup') || location.startsWith('/workout-timer')) {
      return '/tabata-setup';
    }
    return '/';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final active = _activePath(context);
    final history = ref.watch(workoutHistoryProvider);
    final stats = history.maybeWhen(
      data: (entries) => WorkoutStatisticsService.calculate(entries),
      orElse: () => null,
    );
    final streak = stats?.currentStreakDays ?? 0;

    return Container(
      width: collapsed ? AppTheme.railCollapsedWidth : AppTheme.railWidth,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        border: Border(
          right: BorderSide(
            color: scheme.outlineVariant,
            width: AppTheme.hairlineWidth,
          ),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? AppTheme.spacing12 : AppTheme.spacing24,
            vertical: AppTheme.spacing24,
          ),
          child: Column(
            crossAxisAlignment: collapsed
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              _RailBrand(collapsed: collapsed),
              const SizedBox(height: AppTheme.spacing32),
              for (final dest in _destinations)
                _RailLink(
                  icon: dest.icon,
                  label: dest.label,
                  collapsed: collapsed,
                  active: active == dest.path,
                  onTap: () {
                    if ((_routerPath(context) ?? '/') != dest.path) {
                      context.go(dest.path);
                    }
                  },
                ),
              const Spacer(),
              if (!collapsed)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    border: Border.all(
                      color: scheme.outlineVariant,
                      width: AppTheme.borderWidth,
                    ),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '$streak-DAY STREAK',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: scheme.primary),
                            ),
                          ),
                          Icon(
                            Icons.local_fire_department_outlined,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTheme.spacing4),
                      Text(
                        stats == null
                            ? 'No sessions yet'
                            : '${stats.sessionCount} sessions all time',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailBrand extends StatelessWidget {
  final bool collapsed;

  const _RailBrand({required this.collapsed});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (collapsed) {
      return Semantics(
        label: 'Warrieck logo',
        image: true,
        child: Image.asset(
          'assets/images/warrieckTimerLogo.png',
          width: 36,
          height: 36,
          fit: BoxFit.contain,
        ),
      );
    }
    return Row(
      children: [
        Semantics(
          label: 'Warrieck logo',
          image: true,
          child: Image.asset(
            'assets/images/warrieckTimerLogo.png',
            width: 32,
            height: 32,
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(width: AppTheme.spacing8),
        Flexible(
          child: Text(
            'Warrieck',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _RailLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool collapsed;
  final bool active;
  final VoidCallback onTap;

  const _RailLink({
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = active
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    final background = active ? scheme.primaryContainer : Colors.transparent;
    final content = collapsed
        ? Icon(icon, size: 22, color: active ? scheme.primary : foreground)
        : Row(
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: AppTheme.spacing8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
    final link = Semantics(
      button: true,
      selected: active,
      // The expanded link already carries its label as visible text; only
      // the collapsed icon-only link needs an explicit semantics label.
      label: collapsed ? label : null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : AppTheme.spacing16,
            vertical: collapsed ? AppTheme.spacing12 : AppTheme.spacing12,
          ),
          decoration: BoxDecoration(color: background),
          alignment: collapsed
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          child: content,
        ),
      ),
    );
    if (collapsed) {
      return Tooltip(message: label, child: link);
    }
    return link;
  }
}

/// Bottom navigation for compact screens (below the rail breakpoint):
/// Dashboard, Interval Timer, Workout History, Settings.
class _NeoBottomNav extends StatelessWidget {
  final Widget child;

  const _NeoBottomNav({required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final location = _routerPath(context) ?? '/';
    int index = 0;
    if (location.startsWith('/history')) {
      index = 2;
    } else if (location.startsWith('/settings')) {
      index = 3;
    } else if (location.contains('-setup') ||
        location.startsWith('/workout-timer')) {
      index = 1;
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant,
              width: AppTheme.hairlineWidth,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) {
            const paths = ['/', '/tabata-setup', '/history', '/settings'];
            if (paths[value] != location) context.go(paths[value]);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.grid_view_rounded),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              label: 'Interval Timer',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}

/// Header band for framed pages: optional leading control (back button),
/// title, subtitle, and trailing actions, divided from content by a 1px
/// slate rule — the workspace header of every Figma frame.
class AppHeaderBand extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailingTag;
  final Widget? leading;
  final List<Widget> actions;

  const AppHeaderBand({
    super.key,
    required this.title,
    this.subtitle,
    this.trailingTag,
    this.leading,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= AppTheme.breakpointExpanded
        ? AppTheme.pagePaddingExpanded
        : (width >= AppTheme.breakpointMedium
              ? AppTheme.pagePaddingMedium
              : AppTheme.pagePaddingCompact);
    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontal,
        AppTheme.spacing24,
        horizontal,
        AppTheme.spacing24,
      ),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant,
            width: AppTheme.hairlineWidth,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppTheme.spacing16),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppTheme.spacing4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingTag != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(top: AppTheme.spacing8),
                child: Text(
                  trailingTag!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          for (final action in actions) action,
        ],
      ),
    );
  }
}

/// Square outlined back button used by detail/form headers. Keeps the
/// system back behavior (`maybePop`) so edge gestures and routes survive.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Back',
      child: InkWell(
        onTap: () {
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            context.go('/');
          }
        },
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
              color: scheme.outlineVariant,
              width: AppTheme.borderWidth,
            ),
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          ),
          child: Transform.scale(
            scaleX: Directionality.of(context) == TextDirection.rtl ? -1 : 1,
            child: Icon(Icons.arrow_back, size: 20, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// The squared 2px-framed panel used for every card in the new world.
class NeoPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  const NeoPanel({super.key, required this.child, this.padding, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);
    return Container(
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainer,
        border: Border.all(
          color: scheme.outlineVariant,
          width: AppTheme.borderWidth,
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: content,
    );
  }
}

/// Trailing mono tag used at panel corners ("TABATA", "ADVANCED", "ACTIVE").
class NeoTag extends StatelessWidget {
  final String text;
  final Color? color;

  const NeoTag(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: color ?? scheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Full-width cyan primary action of the Figma frames (Start Workout,
/// New Routine, Save Workout). 2px radius, ink-on-cyan label.
class NeoPrimaryButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  final IconData? icon;

  const NeoPrimaryButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacing24,
          vertical: AppTheme.spacing12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        ),
      ),
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
