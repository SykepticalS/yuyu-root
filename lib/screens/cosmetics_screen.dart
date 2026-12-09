import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_image.dart';
import '../widgets/utility_widgets.dart';

class CosmeticsScreen extends StatefulWidget {
  const CosmeticsScreen({super.key});

  @override
  State<CosmeticsScreen> createState() => _CosmeticsScreenState();
}

class _CosmeticsScreenState extends State<CosmeticsScreen> {
  CosmeticCategory _category = CosmeticCategory.newlyAdded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().loadCosmetics(_category);
    });
  }

  void _selectCategory(CosmeticCategory category) {
    if (_category == category) return;
    setState(() => _category = category);
    context.read<AppState>().loadCosmetics(category);
  }

  IconData _categoryIcon(CosmeticCategory category) => switch (category) {
        CosmeticCategory.newlyAdded => Icons.auto_awesome_outlined,
        CosmeticCategory.emotes => Icons.sentiment_satisfied_alt_rounded,
        CosmeticCategory.trails => Icons.waves_rounded,
        CosmeticCategory.recalls => Icons.travel_explore_rounded,
        CosmeticCategory.eliminations => Icons.flash_on_rounded,
        CosmeticCategory.respawns => Icons.restart_alt_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final items = state.cosmetics(_category);
    final loading = state.isCosmeticLoading(_category);
    final error = state.cosmeticError(_category);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          key: PageStorageKey('cosmetics-${_category.id}'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              sliver: SliverToBoxAdapter(
                child: UtilityPageHeader(
                  eyebrow: 'Make it yours',
                  title: 'Cosmetics',
                  description: 'Emotes, effects, and the finishing touches.',
                  trailing: IconButton.outlined(
                    onPressed: state.operation.running || loading
                        ? null
                        : () => state.reloadCosmetics(_category),
                    tooltip: 'Reload cosmetics',
                    icon: const Icon(Icons.refresh_rounded, size: 21),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    for (final category in CosmeticCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: _category == category,
                          showCheckmark: false,
                          avatar: Icon(_categoryIcon(category), size: 16),
                          label: Text(category.label),
                          onSelected: (_) => _selectCategory(category),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              sliver: SliverToBoxAdapter(
                child: UtilitySectionHeading(
                  title: _category.label,
                  trailing: items.isEmpty
                      ? null
                      : UtilityStatusPill(
                          label: '${items.length} items',
                          color: context.appOnSurfaceVariant,
                        ),
                ),
              ),
            ),
            if (items.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverToBoxAdapter(
                  child: loading
                      ? UtilityEmptyState(
                          icon: Icons.downloading_rounded,
                          title: 'Loading the collection',
                          message:
                              'Fetching ${_category.label.toLowerCase()}. Your next look is on its way.',
                        )
                      : error != null
                          ? UtilityEmptyState(
                              icon: Icons.cloud_off_rounded,
                              title: 'Couldn’t load cosmetics',
                              message: error,
                              action: FilledButton.icon(
                                onPressed: state.operation.running
                                    ? null
                                    : () => state.reloadCosmetics(_category),
                                icon:
                                    const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Try again'),
                              ),
                            )
                          : UtilityEmptyState(
                              icon: _categoryIcon(_category),
                              title: 'Nothing here just yet',
                              message: _category == CosmeticCategory.newlyAdded
                                  ? 'No recent additions to show. Try another collection or check again later.'
                                  : 'There are no ${_category.label.toLowerCase()} to show. Try another collection or check again later.',
                            ),
                ),
              )
            else ...[
              if (loading || error != null || state.cosmeticCatalogFromDisk(_category))
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  sliver: SliverToBoxAdapter(
                    child: UtilityNotice(
                      icon: loading
                          ? Icons.downloading_rounded
                          : Icons.cloud_off_rounded,
                      message: loading
                          ? 'Refreshing this collection…'
                          : error != null
                              ? 'Couldn’t refresh. Your previously loaded collection is still available.'
                              : 'Saved catalog · refresh when connected',
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final textScale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final columns = (constraints.crossAxisExtent /
                            (textScale > 1.5 ? 340 : 250))
                        .ceil()
                        .clamp(1, 4);
                    final width =
                        (constraints.crossAxisExtent - (columns - 1) * 12) /
                            columns;
                    return SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 12,
                        mainAxisExtent:
                            width * 0.95 + 108 + (textScale - 1) * 78,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _CosmeticCard(
                          category: _category,
                          item: items[index],
                        ),
                        childCount: items.length,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CosmeticCard extends StatelessWidget {
  final CosmeticCategory category;
  final CosmeticItem item;

  const _CosmeticCard({required this.category, required this.item});

  Future<void> _confirmRestore(BuildContext context) async {
    final state = context.read<AppState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Remove injection mark?'),
        content: Text(
          '${item.title} will be marked as not injected. The files stay on disk until the game repairs them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove mark'),
          ),
        ],
      ),
    );
    if (ok == true) state.restoreCosmetic(category, item);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final injected = state.isCosmeticInjected(category, item.title);
    final injecting =
        state.operation.running && state.operation.message.contains(item.title);
    final available = item.sc.isNotEmpty && item.img.isNotEmpty;
    final canInject = available && state.isReady && !state.operation.running;

    return Container(
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: injected
              ? context.appPrimary.withValues(alpha: 0.45)
              : context.appCardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppImage(url: item.img, fit: BoxFit.cover),
                if (injected)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: UtilityStatusPill(
                      label: 'Injected',
                      icon: Icons.check_rounded,
                      background: context.appSurface.withValues(alpha: 0.96),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 13, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                if (injecting)
                  const FilledButton(onPressed: null, child: Text('Injecting…'))
                else if (injected)
                  Tooltip(
                    message: 'Manage injection mark',
                    child: OutlinedButton(
                      onPressed: state.operation.running
                          ? null
                          : () => _confirmRestore(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Injected'),
                    ),
                  )
                else
                  FilledButton(
                    onPressed: canInject
                        ? () => state.injectCosmetic(category, item)
                        : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(
                      !available
                          ? 'Unavailable'
                          : state.isReady
                              ? 'Inject'
                              : 'Setup required',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
