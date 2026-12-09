import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_image.dart';
import '../widgets/utility_widgets.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  Future<void> _confirmInjectAll(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Inject all favorites?'),
        content: Text(
          'This will download and inject your ${state.favorites.length} saved '
          'skin(s). Skins already active are skipped. Close Mobile Legends '
          'before continuing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Inject all'),
          ),
        ],
      ),
    );
    if (ok == true) state.injectAllFavorites();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final favorites = state.favorites;
    final activeCount =
        favorites.where((f) => state.isActiveSkin(f.heroId, f.skinName)).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          key: const PageStorageKey('library-scroll'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              sliver: SliverToBoxAdapter(
                child: UtilityPageHeader(
                  eyebrow: 'Your collection',
                  title: 'Library',
                  description: 'The skins you love, always within reach.',
                  trailing: UtilityStatusPill(
                    label: '${favorites.length} saved',
                    icon: Icons.bookmarks_outlined,
                  ),
                ),
              ),
            ),
            if (favorites.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
                sliver: SliverToBoxAdapter(
                  child: UtilityEmptyState(
                    icon: Icons.bookmarks_outlined,
                    title: 'Build your collection',
                    message:
                        'Browse Explore and tap the bookmark on a skin to save '
                        'it here. Your favorites stay together for next time.',
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverToBoxAdapter(
                  child: UtilityCard(
                    borderColor: context.appPrimary.withValues(alpha: 0.25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const UtilitySectionHeading(
                          title: 'Your rotation',
                          subtitle:
                              'Apply your collection in one batch. Already active skins are skipped.',
                          trailing: UtilityIconBadge(
                            icon: Icons.bolt_rounded,
                            size: 40,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            UtilityStatusPill(
                              label: '$activeCount active',
                              icon: Icons.check_circle_outline_rounded,
                              color: context.appSuccess,
                            ),
                            UtilityStatusPill(
                              label:
                                  '${favorites.length - activeCount} to apply',
                              color: context.appOnSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: state.isReady && !state.operation.running
                                ? () => _confirmInjectAll(context)
                                : null,
                            icon: const Icon(Icons.bolt_rounded, size: 19),
                            label: Text(
                              state.operation.running
                                  ? 'Operation in progress'
                                  : 'Inject all favorites',
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: state.operation.running
                                ? null
                                : state.prepareFavoritesOffline,
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Save favorites offline'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Download your saved skins once. Saved packs can be '
                          'applied without a VPN or internet connection.',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.appOnSurfaceVariant,
                          ),
                        ),
                        if (!state.isReady) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Complete access setup to enable injection.',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.appOnSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                sliver: SliverToBoxAdapter(
                  child: UtilitySectionHeading(title: 'Saved skins'),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: favorites.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _FavoriteTile(favorite: favorites[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  final Favorite favorite;

  const _FavoriteTile({required this.favorite});

  String get _key => '${favorite.heroId}:${favorite.skinName}';

  void _showActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => Consumer<AppState>(
        builder: (context, state, _) {
          final injected = state.isActiveSkin(
            favorite.heroId,
            favorite.skinName,
          );
          final canInject = state.isReady && !state.operation.running;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: UtilitySectionHeading(
                      title: favorite.skinName,
                      subtitle: favorite.heroName,
                    ),
                  ),
                  ListTile(
                    enabled: canInject,
                    leading: UtilityIconBadge(
                      icon:
                          injected ? Icons.refresh_rounded : Icons.bolt_rounded,
                    ),
                    title: Text(injected ? 'Re-inject skin' : 'Inject skin'),
                    subtitle: Text(
                      !state.isReady
                          ? 'Complete access setup to enable injection'
                          : state.operation.running
                              ? 'Wait for the current operation to finish'
                              : injected
                                  ? 'Replace the active files with this skin'
                                  : 'Download and apply this skin',
                    ),
                    onTap: canInject
                        ? () {
                            Navigator.pop(sheetContext);
                            state.injectSkinFromFavorite(favorite);
                          }
                        : null,
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    leading: UtilityIconBadge(
                      icon: Icons.bookmark_outline_rounded,
                      color: context.appOnSurfaceVariant,
                    ),
                    title: const Text('Remove from favorites'),
                    subtitle: const Text(
                      'Keeps any active game files in place',
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      state.removeFavorite(favorite.heroId, favorite.skinName);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final injected = state.isActiveSkin(favorite.heroId, favorite.skinName);
    final op = state.operation;
    final active = op.running && op.activeKey == _key;

    return Material(
      color: context.appSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: active
              ? context.appPrimary.withValues(alpha: 0.5)
              : context.appCardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: op.running ? null : () => _showActions(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AppImage(
                url: favorite.skinImage,
                width: 78,
                height: 96,
                radius: 14,
                fit: BoxFit.cover,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      favorite.heroName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appOnSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      favorite.skinName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (active) ...[
                      LinearProgressIndicator(
                        value: op.stepFraction,
                        minHeight: 3,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: context.appPrimary.withValues(
                          alpha: 0.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        op.stepLabel.isEmpty ? 'Working…' : op.stepLabel,
                        style: TextStyle(
                          fontSize: 10,
                          color: context.appPrimary,
                        ),
                      ),
                    ] else if (injected)
                      UtilityStatusPill(
                        label: 'Active',
                        icon: Icons.check_rounded,
                        color: context.appSuccess,
                      )
                    else
                      Text(
                        'Saved skin',
                        style: TextStyle(
                          fontSize: 10,
                          color: context.appOnSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: context.appOnSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
