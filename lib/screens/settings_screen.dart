import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../brand/app_brand.dart';
import '../state/app_state.dart';
import '../state/theme_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/injector_mark.dart';
import '../widgets/utility_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmClearPacks(BuildContext context, AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Remove offline packs?'),
        content: const Text('This removes downloaded ZIPs from this app only. '
            'Your catalog, favorites, history and installed skins remain. '
            'You will need to download the packs again before applying them.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove downloads'),
          ),
        ],
      ),
    );
    if (confirmed == true) await state.clearOfflinePacks();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = context.watch<ThemeController>();
    final history = state.history.take(50).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const PageStorageKey('settings-scroll'),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            const UtilityPageHeader(
              eyebrow: 'Your preferences',
              title: 'Settings',
              description: 'Set the tone. Keep track of your changes.',
              trailing: UtilityIconBadge(icon: Icons.settings_outlined),
            ),
            const SizedBox(height: 24),
            const _AboutCard(),
            const SizedBox(height: 28),
            const UtilitySectionHeading(
              title: 'Appearance',
              subtitle: 'Choose your preferred look.',
            ),
            const SizedBox(height: 14),
            UtilityCard(
              padding: const EdgeInsets.all(14),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final vertical = constraints.maxWidth < 230 ||
                      MediaQuery.textScalerOf(context).scale(14) > 21;
                  final options = [
                    for (final mode in [
                      ThemeMode.system,
                      ThemeMode.light,
                      ThemeMode.dark,
                    ])
                      _ThemeOption(
                        mode: mode,
                        selected: theme.mode == mode,
                        compact: !vertical,
                        onTap: () => theme.setMode(mode),
                      ),
                  ];
                  if (vertical) {
                    return Column(
                      children: [
                        for (var i = 0; i < options.length; i++) ...[
                          if (i != 0) const SizedBox(height: 10),
                          options[i],
                        ],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        if (i != 0) const SizedBox(width: 10),
                        Expanded(child: options[i]),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                theme.mode == ThemeMode.system
                    ? 'Follows your device’s light or dark appearance.'
                    : '${theme.mode == ThemeMode.dark ? 'Dark' : 'Light'} appearance is saved for your next visit.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: context.appOnSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 28),
            const UtilitySectionHeading(
              title: 'Offline storage',
              subtitle: 'Keep your last catalog and downloaded skin packs.',
            ),
            const SizedBox(height: 14),
            UtilityCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Catalogs stay available until you refresh them. Downloaded '
                    'packs are saved in private app storage (up to 2 GB), '
                    'without automatic expiry. Save favorites offline in Library.',
                    style: TextStyle(color: context.appOnSurfaceVariant,
                        fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: state.operation.running
                        ? null
                        : () => _confirmClearPacks(context, state),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Clear downloaded packs'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            UtilitySectionHeading(
              title: 'Recent activity',
              subtitle: history.isEmpty
                  ? 'Your injection history lives here.'
                  : 'Showing your latest ${history.length} skin changes.',
              trailing: state.history.isEmpty
                  ? null
                  : UtilityStatusPill(
                      label: '${state.history.length}',
                      icon: Icons.history_rounded,
                      color: context.appOnSurfaceVariant,
                    ),
            ),
            const SizedBox(height: 14),
            if (history.isEmpty)
              const UtilityEmptyState(
                icon: Icons.history_rounded,
                title: 'A clean slate',
                message:
                    'Your applied skins will appear here, with the hero and the time of each change.',
              )
            else
              UtilityCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < history.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Divider(
                            height: 1,
                            color: context.appCardBorder,
                          ),
                        ),
                      _HistoryTile(
                        heroName: history[i].heroName,
                        skinName: history[i].skinName,
                        timestamp: history[i].timestamp,
                      ),
                    ],
                    Divider(height: 1, color: context.appCardBorder),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                      child: Column(
                        children: [
                          TextButton.icon(
                            onPressed: () => state.clearHistory(),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Clear history'),
                          ),
                          Text(
                            'Your active skins and favorites are kept.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.appOnSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) => UtilityCard(
        borderColor: context.appPrimary.withValues(alpha: 0.25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const InjectorMark(size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        AppBrand.name,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Developed by ${AppBrand.developer}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: context.appPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const UtilityStatusPill(label: 'v${AppBrand.version}'),
                UtilityStatusPill(
                  label: 'Root + Shizuku',
                  icon: Icons.shield_outlined,
                  color: context.appOnSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Browse skins and cosmetics, save your favorites, and manage your Mobile Legends assets with Root or Shizuku. Choose your access method in Setup.',
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: context.appOnSurfaceVariant,
              ),
            ),
          ],
        ),
      );
}

class _ThemeOption extends StatelessWidget {
  final ThemeMode mode;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.mode,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  String get _label => switch (mode) {
        ThemeMode.system => 'System',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };
  IconData get _icon => switch (mode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.appPrimary : context.appOnSurfaceVariant;
    final text = Text(
      _label,
      style: TextStyle(
        color: selected ? context.appOnSurface : context.appOnSurfaceVariant,
        fontSize: 12,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '$_label theme',
      child: Material(
        color: selected
            ? context.appPrimary.withValues(alpha: 0.1)
            : context.appSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: BorderSide(
            color: selected
                ? context.appPrimary.withValues(alpha: 0.6)
                : context.appCardBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
            child: compact
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon, size: 25, color: color),
                      const SizedBox(height: 10),
                      text,
                    ],
                  )
                : Row(
                    children: [
                      Icon(_icon, size: 25, color: color),
                      const SizedBox(width: 12),
                      Expanded(child: text),
                      if (selected)
                        Icon(Icons.check_rounded, size: 20, color: color),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final String heroName;
  final String skinName;
  final int timestamp;

  const _HistoryTile({
    required this.heroName,
    required this.skinName,
    required this.timestamp,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UtilityIconBadge(
              icon: Icons.bolt_rounded,
              size: 36,
              color: context.appOnSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    skinName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        heroName,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.appOnSurfaceVariant,
                        ),
                      ),
                      if (timestamp > 0)
                        Tooltip(
                          message: _fullTime(context),
                          child: Text(
                            _formatTime(context),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.appOnSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  String _formatTime(BuildContext context) {
    if (timestamp <= 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final difference = DateTime.now().difference(date);
    if (!difference.isNegative) {
      if (difference.inMinutes < 1) return 'Just now';
      if (difference.inHours < 1) return '${difference.inMinutes}m ago';
      if (difference.inDays < 1) return '${difference.inHours}h ago';
    }
    return MaterialLocalizations.of(context).formatShortDate(date);
  }

  String _fullTime(BuildContext context) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatFullDate(date)} · ${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }
}
