import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/app_image.dart';
import '../widgets/catalog_components.dart';
import '../widgets/operation_banner.dart';

enum _DetailSection { skins, transforms, about }

class HeroDetailScreen extends StatefulWidget {
  final HeroEntry hero;

  const HeroDetailScreen({super.key, required this.hero});

  @override
  State<HeroDetailScreen> createState() => _HeroDetailScreenState();
}

class _HeroDetailScreenState extends State<HeroDetailScreen> {
  _DetailSection _section = _DetailSection.skins;

  HeroEntry get hero => widget.hero;

  // Preserve upstream pack resolution, including its fallback ordering.
  String _findSkinUrl(HeroEntry hero, Skin skin) {
    for (final item in hero.defaultSkins) {
      if (item.skinInfo == skin.id) return item.sc;
    }
    for (final group in hero.skinToSkin) {
      for (final item in group) {
        if (item.skinInfo == skin.id) return item.sc;
      }
    }
    if (hero.skinToSkin.isNotEmpty && hero.skinToSkin.first.isNotEmpty) {
      return hero.skinToSkin.first.first.sc;
    }
    return '';
  }

  Skin? _skinForId(int? id) {
    if (id == null) return null;
    for (final skin in hero.skins) {
      if (skin.id == id) return skin;
    }
    return null;
  }

  String get _bannerImage {
    for (final skin in hero.skins.reversed) {
      if (skin.image.isNotEmpty) return skin.image;
    }
    return hero.heroInfo.portraitIcon;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      bottomNavigationBar:
          state.operation.running || state.operation.message.isNotEmpty
              ? const SafeArea(top: false, child: OperationBanner())
              : null,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth > 1040
              ? (constraints.maxWidth - 1000) / 2
              : 20.0;
          final width = constraints.maxWidth - horizontal * 2;
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final skinColumns = width < 280 || textScale > 1.7
              ? 1
              : math.max(2, (width / 230).floor());
          final skinWidth = (width - (skinColumns - 1) * 14) / skinColumns;
          final transformColumns = width < 650 || textScale > 1.5
              ? 1
              : math.max(2, (width / 340).floor());
          final transformWidth =
              (width - (transformColumns - 1) * 16) / transformColumns;

          return CustomScrollView(
            key: PageStorageKey('hero-detail-${hero.heroInfo.id}'),
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: constraints.maxWidth > 700 ? 310 : 238,
                backgroundColor: const Color(0xFF11171C),
                foregroundColor: Colors.white,
                systemOverlayStyle: const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.light,
                  statusBarBrightness: Brightness.dark,
                ),
                title: Text(
                  hero.heroInfo.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    tooltip: 'Back to heroes',
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: .32),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: MediaQuery.disableAnimationsOf(context)
                      ? CollapseMode.pin
                      : CollapseMode.parallax,
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppImage(url: _bannerImage, fit: BoxFit.cover),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xAA0D1115),
                              Color(0x110D1115),
                              Color(0xDD0D1115),
                            ],
                            stops: [0, .48, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: horizontal,
                        right: horizontal,
                        bottom: 22,
                        child: Row(
                          children: [
                            CatalogPill(
                              label: '${hero.skins.length} skins',
                              icon: Icons.style_outlined,
                              foreground: Colors.white,
                              background: Colors.black.withValues(alpha: .35),
                            ),
                            const SizedBox(width: 8),
                            if (hero.skinToSkin.isNotEmpty)
                              Flexible(
                                child: CatalogPill(
                                  label: '${hero.skinToSkin.length} '
                                      '${hero.skinToSkin.length == 1 ? 'transform' : 'transforms'}',
                                  icon: Icons.swap_horiz_rounded,
                                  foreground: Colors.white,
                                  background: Colors.black.withValues(
                                    alpha: .35,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MAKE IT YOURS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          letterSpacing: 2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        hero.heroInfo.name,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (hero.heroInfo.role.isNotEmpty)
                            CatalogPill(
                              label: hero.heroInfo.role,
                              icon: Icons.shield_outlined,
                            ),
                          if (hero.heroInfo.lane.isNotEmpty)
                            CatalogPill(
                              label: hero.heroInfo.lane,
                              icon: Icons.route_outlined,
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (!state.isReady) ...[
                        _DetailNotice(
                          icon: Icons.lock_outline_rounded,
                          message:
                              'Choose Root or Shizuku in the Setup tab and grant access to enable injection. You can still browse and save skins.',
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: horizontal),
                  child: Row(
                    children: [
                      _SectionTab(
                        label: 'Skins',
                        selected: _section == _DetailSection.skins,
                        onTap: () =>
                            setState(() => _section = _DetailSection.skins),
                      ),
                      if (hero.skinToSkin.isNotEmpty)
                        _SectionTab(
                          label: 'Transforms',
                          selected: _section == _DetailSection.transforms,
                          onTap: () => setState(
                            () => _section = _DetailSection.transforms,
                          ),
                        ),
                      _SectionTab(
                        label: 'Hero info',
                        selected: _section == _DetailSection.about,
                        onTap: () =>
                            setState(() => _section = _DetailSection.about),
                      ),
                    ],
                  ),
                ),
              ),
              if (_section == _DetailSection.skins) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 16),
                  sliver: SliverToBoxAdapter(
                    child: _SectionHeading(
                      title: 'Skin collection',
                      subtitle: 'Save a favorite or apply a new look.',
                    ),
                  ),
                ),
                if (hero.skins.isEmpty)
                  const SliverToBoxAdapter(
                    child: CatalogFeedback(
                      icon: Icons.style_outlined,
                      title: 'No skins listed yet.',
                      message:
                          'This hero’s skins will appear when the catalog is updated.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: skinColumns,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        mainAxisExtent:
                            skinWidth * 1.15 + 150 * textScale.clamp(1, 2),
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final skin = hero.skins[index];
                        final url = _findSkinUrl(hero, skin);
                        return _SkinCard(
                          key: ValueKey('skin-${skin.id}-${skin.name}'),
                          hero: hero,
                          skin: skin,
                          downloadUrl: url,
                          onInject: () => state.injectSkin(
                            hero,
                            skin.name,
                            skin.image,
                            url,
                          ),
                        );
                      }, childCount: hero.skins.length),
                    ),
                  ),
              ] else if (_section == _DetailSection.transforms) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 16),
                  sliver: const SliverToBoxAdapter(
                    child: _SectionHeading(
                      title: 'Skin to skin',
                      subtitle:
                          'Start with a skin you own, then apply its target look.',
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: horizontal),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: transformColumns,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      mainAxisExtent:
                          transformWidth * .56 + 182 * textScale.clamp(1, 2),
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final group = hero.skinToSkin[index];
                      final from = _skinForId(
                        group.isEmpty ? null : group.first.skinInfo,
                      );
                      final to = _skinForId(
                        group.isEmpty ? null : group.last.skinInfo,
                      );
                      final sc = group.isEmpty ? '' : group.last.sc;
                      return _SkinToSkinCard(
                        key: ValueKey('transform-$index'),
                        hero: hero,
                        from: from,
                        to: to,
                        sc: sc,
                        onInject: () => state.injectSkinToSkin(
                          hero,
                          from!.name,
                          to!.name,
                          sc,
                        ),
                      );
                    }, childCount: hero.skinToSkin.length),
                  ),
                ),
              ] else ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 0),
                  sliver: SliverToBoxAdapter(child: _HeroOverview(hero: hero)),
                ),
                if (hero.skill.skillInfo.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizontal, 26, horizontal, 0),
                    sliver: SliverToBoxAdapter(
                      child: _Skills(skill: hero.skill),
                    ),
                  ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 28 + MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SectionTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: catalogMotionDuration(context),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surface,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(30),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected
                            ? colors.onPrimary
                            : colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
          ),
        ],
      );
}

class _DetailNotice extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color color;
  const _DetailNotice({
    required this.icon,
    required this.message,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: .18)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: color, height: 1.5),
              ),
            ),
          ],
        ),
      );
}

class _SkinCard extends StatelessWidget {
  final HeroEntry hero;
  final Skin skin;
  final String downloadUrl;
  final VoidCallback onInject;

  const _SkinCard({
    super.key,
    required this.hero,
    required this.skin,
    required this.downloadUrl,
    required this.onInject,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final favorite = state.isFavorite(hero.heroInfo.id, skin.name);
    final injected = state.isActiveSkin(hero.heroInfo.id, skin.name);
    final injecting = state.operation.running &&
        state.operation.activeKey == '${hero.heroInfo.id}:${skin.name}';
    final available = downloadUrl.isNotEmpty;
    final enabled =
        available && state.isReady && !state.operation.running && !injected;
    final buttonLabel = injected
        ? 'Active'
        : !available
            ? 'Unavailable'
            : !state.isReady
                ? 'Setup required'
                : state.operation.running
                    ? 'Please wait'
                    : 'Inject';

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: injected ? colors.primary : colors.outlineVariant,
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
                AppImage(url: skin.image, fit: BoxFit.cover),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Colors.transparent,
                        Color(0x55000000),
                      ],
                    ),
                  ),
                ),
                if (skin.type.isNotEmpty)
                  Positioned(
                    left: 10,
                    right: 52,
                    top: 11,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: CatalogPill(
                        label: skin.type,
                        foreground: Colors.white,
                        background: const Color(0xA611171C),
                      ),
                    ),
                  ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: IconButton(
                    tooltip: favorite
                        ? 'Remove from favorites'
                        : 'Save to favorites',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xC911171C),
                      foregroundColor:
                          favorite ? const Color(0xFFC1F36B) : Colors.white,
                    ),
                    onPressed: () async {
                      if (favorite) {
                        await state.removeFavorite(hero.heroInfo.id, skin.name);
                      } else {
                        await state.addFavorite(
                          hero,
                          skin.name,
                          skin.image,
                          downloadUrl,
                        );
                      }
                    },
                    icon: Icon(
                      favorite
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_outline_rounded,
                      size: 20,
                    ),
                  ),
                ),
                if (injected)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: CatalogPill(
                      label: 'Active',
                      icon: Icons.check_rounded,
                      foreground: colors.onPrimary,
                      background: colors.primary,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  skin.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  available ? hero.heroInfo.name : 'No pack available',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                if (injecting)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: CatalogProgress(
                      value: state.operation.stepFraction,
                      label: state.operation.stepLabel,
                    ),
                  )
                else
                  FilledButton(
                    onPressed: enabled ? onInject : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: Text(
                      buttonLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

class _SkinToSkinCard extends StatelessWidget {
  final HeroEntry hero;
  final Skin? from;
  final Skin? to;
  final String sc;
  final VoidCallback onInject;

  const _SkinToSkinCard({
    super.key,
    required this.hero,
    required this.from,
    required this.to,
    required this.sc,
    required this.onInject,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final colors = Theme.of(context).colorScheme;
    final label = '${from?.name ?? '?'} → ${to?.name ?? '?'}';
    final injecting = state.operation.running &&
        state.operation.activeKey == '${hero.heroInfo.id}:$label';
    final injected = state.isActiveSkin(hero.heroInfo.id, label);
    final available = sc.isNotEmpty && from != null && to != null;
    final enabled = available && state.isReady && !state.operation.running;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: injected ? colors.primary : colors.outlineVariant,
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: AppImage(
                        url: from?.image ?? '',
                        fit: BoxFit.cover,
                      ),
                    ),
                    Container(width: 3, color: colors.surface),
                    Expanded(
                      child: AppImage(url: to?.image ?? '', fit: BoxFit.cover),
                    ),
                  ],
                ),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 3),
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 21,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
                if (injected)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: CatalogPill(
                      label: 'Active',
                      icon: Icons.check_rounded,
                      foreground: colors.onPrimary,
                      background: colors.primary,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _TransformEndpoint(
                        label: 'FROM',
                        name: from?.name ?? 'Unknown skin',
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: _TransformEndpoint(
                        label: 'TO',
                        name: to?.name ?? 'Unknown skin',
                        highlighted: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                if (injecting)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: CatalogProgress(
                      value: state.operation.stepFraction,
                      label: state.operation.stepLabel,
                    ),
                  )
                else
                  FilledButton(
                    onPressed: enabled ? onInject : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    child: Text(
                      !available
                          ? 'Unavailable'
                          : !state.isReady
                              ? 'Setup required'
                              : state.operation.running
                                  ? 'Please wait'
                                  : injected
                                      ? 'Reapply transform'
                                      : 'Apply transform',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

class _TransformEndpoint extends StatelessWidget {
  final String label;
  final String name;
  final bool highlighted;

  const _TransformEndpoint({
    required this.label,
    required this.name,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: highlighted
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
      ],
    );
  }
}

class _HeroOverview extends StatelessWidget {
  final HeroEntry hero;

  const _HeroOverview({required this.hero});

  @override
  Widget build(BuildContext context) {
    final info = hero.heroInfo;
    final stats = info.baseStats;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final values = [
      ('HP', stats.hp, Icons.favorite_border_rounded),
      ('Mana', stats.mana, Icons.water_drop_outlined),
      ('Physical attack', stats.physicalAttack, Icons.bolt_rounded),
      ('Physical defense', stats.physicalDefense, Icons.shield_outlined),
      ('Move speed', stats.movementSpeed, Icons.speed_rounded),
    ].where((value) => value.$2.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Know your hero',
          subtitle: 'Role, attributes, and abilities at a glance.',
        ),
        const SizedBox(height: 18),
        if (info.quote.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.primary.withValues(alpha: .2)),
            ),
            child: Text(
              '“${info.quote}”',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            children: [
              if (info.specialty.isNotEmpty)
                _InfoRow(label: 'Specialty', value: info.specialty),
              if (info.releaseDate.isNotEmpty)
                _InfoRow(label: 'Released', value: info.releaseDate),
              if (info.price.isNotEmpty)
                _InfoRow(label: 'Price', value: info.price),
              if (info.specialty.isEmpty &&
                  info.releaseDate.isEmpty &&
                  info.price.isEmpty)
                const _InfoRow(
                  label: 'Details',
                  value: 'Not listed in the catalog',
                ),
            ],
          ),
        ),
        if (values.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Base attributes',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final count = constraints.maxWidth < 290 || scale > 1.5
                  ? 1
                  : constraints.maxWidth > 700
                      ? 3
                      : 2;
              final itemWidth =
                  (constraints.maxWidth - (count - 1) * 10) / count;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: values
                    .map(
                      (value) => SizedBox(
                        width: itemWidth,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(value.$3, size: 19, color: colors.primary),
                              const SizedBox(height: 12),
                              Text(
                                value.$2,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                value.$1,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w700, height: 1.4),
              ),
            ),
          ],
        ),
      );
}

class _Skills extends StatelessWidget {
  final Skill skill;

  const _Skills({required this.skill});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Abilities',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5),
          ),
          const SizedBox(height: 14),
          for (var index = 0; index < skill.skillInfo.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            _SkillTile(
              info: skill.skillInfo[index],
              type: index < skill.skillType.length
                  ? skill.skillType[index]
                  : null,
            ),
          ],
        ],
      );
}

class _SkillTile extends StatelessWidget {
  final SkillInfo info;
  final String? type;

  const _SkillTile({required this.info, this.type});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final iconUrl = info.icons.isNotEmpty ? info.icons.first : '';
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: colors.outlineVariant),
    );
    return ExpansionTile(
      backgroundColor: colors.surface,
      collapsedBackgroundColor: colors.surface,
      shape: shape,
      collapsedShape: shape,
      expansionAnimationStyle: AnimationStyle(
        duration: catalogMotionDuration(context),
        reverseDuration: catalogMotionDuration(context),
      ),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
      leading: iconUrl.isEmpty
          ? Icon(Icons.auto_awesome_outlined, color: colors.primary)
          : ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 46,
                height: 46,
                child: AppImage(url: iconUrl, fit: BoxFit.cover),
              ),
            ),
      title: Text(
        info.name,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: type == null || type!.isEmpty
          ? null
          : Text(
              type!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            info.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ),
      ],
    );
  }
}
