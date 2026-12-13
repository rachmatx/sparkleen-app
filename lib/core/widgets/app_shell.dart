import '../theme/app_icons.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app_card.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (
      label: 'Beranda',
      icon: AppIcons.home_outlined,
      selectedIcon: AppIcons.home_rounded,
    ),
    (
      label: 'Pesanan',
      icon: AppIcons.receipt_long_outlined,
      selectedIcon: AppIcons.receipt_long_rounded,
    ),
    (
      label: 'Profil',
      icon: AppIcons.person_outline_rounded,
      selectedIcon: AppIcons.person_rounded,
    ),
  ];

  void _goBranch(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    // Icon indicator (32) + gap (4) + label line + vertical padding, grown
    // with the user's text scale so labels never clip.
    final labelHeight = MediaQuery.textScalerOf(context).scale(12) * 1.35;
    final barHeight = (32 + 4 + labelHeight + 14).clamp(64.0, 96.0);
    return AppBackdrop(
      child: Scaffold(
        extendBody: true,
        body: navigationShell,
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: BackdropGroup(
            child: AppCard(
              radius: 28,
              blur: 24,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: NavigationBar(
                height: barHeight,
                backgroundColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _goBranch,
                destinations: [
                  for (final (i, d) in _destinations.indexed)
                    _NavDestination(
                      label: d.label,
                      icon: d.icon,
                      selectedIcon: d.selectedIcon,
                      selected: navigationShell.currentIndex == i,
                      onTap: () => _goBranch(i),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon on top inside a soft pill indicator, label underneath.
class _NavDestination extends StatelessWidget {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon, selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final color = selected ? colors.primary : colors.onSurfaceVariant;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          splashColor: colors.primary.withValues(alpha: .08),
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: selected ? 60 : 44,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? colors.primary.withValues(alpha: dark ? .22 : .12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: duration,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween(begin: .85, end: 1.0).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Icon(
                    selected ? selectedIcon : icon,
                    key: ValueKey(selected),
                    size: 22,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: color,
                  fontSize: 12,
                  height: 1.2,
                  letterSpacing: .1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
