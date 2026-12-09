import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/operation_banner.dart';
import 'cosmetics_screen.dart';
import 'favorites_screen.dart';
import 'heroes_screen.dart';
import 'restore_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  final List<Widget?> _pages = List<Widget?>.filled(5, null);
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _entry, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    _pages[0] = const HeroesScreen();
  }

  Widget _page(int index) => switch (index) {
        0 => const HeroesScreen(),
        1 => const CosmeticsScreen(),
        2 => const FavoritesScreen(),
        3 => const RestoreScreen(),
        _ => const SettingsScreen(),
      };

  void _select(int index) {
    if (_index == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _index = index;
      _pages[index] ??= _page(index);
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else {
      _entry.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = context.select<AppState, bool>((state) => state.isReady);
    final running =
        context.select<AppState, bool>((state) => state.operation.running);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: FadeTransition(
                opacity: _opacity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      if (_pages[i] != null)
                        Offstage(
                          offstage: _index != i,
                          child: TickerMode(
                              enabled: _index == i, child: _pages[i]!),
                        ),
                  ],
                ),
              ),
            ),
            const OperationBanner(),
            if (!ready && !running && _index != 3)
              Material(
                color: colors.surface,
                child: InkWell(
                  onTap: () => _select(3),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 11),
                    child: Row(
                      children: [
                        Icon(Icons.key_rounded,
                            color: colors.primary, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text('Set up access to start applying skins',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: colors.onSurfaceVariant))),
                        const SizedBox(width: 8),
                        Text('Set up',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: colors.primary)),
                        Icon(Icons.chevron_right_rounded,
                            size: 18, color: colors.primary),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.appCardBorder))),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            animationDuration: AppMotion.duration(context, 180),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              const NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: 'Explore',
                  tooltip: 'Explore heroes and skins'),
              const NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome_rounded),
                  label: 'Cosmetics',
                  tooltip: 'Browse cosmetics'),
              const NavigationDestination(
                  icon: Icon(Icons.bookmarks_outlined),
                  selectedIcon: Icon(Icons.bookmarks_rounded),
                  label: 'Library',
                  tooltip: 'Your saved skins'),
              NavigationDestination(
                icon: Badge(
                    isLabelVisible: !ready,
                    smallSize: 6,
                    backgroundColor: colors.primary,
                    child: const Icon(Icons.tune_rounded)),
                selectedIcon: const Icon(Icons.tune_rounded),
                label: 'Setup',
                tooltip: 'Root, Shizuku, and restore',
              ),
              const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                  tooltip: 'Appearance and activity'),
            ],
          ),
        ),
      ),
    );
  }
}
