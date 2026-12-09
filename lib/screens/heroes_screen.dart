import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../brand/app_brand.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/app_image.dart';
import '../widgets/catalog_components.dart';
import '../widgets/injector_mark.dart';
import 'hero_detail_screen.dart';

class HeroesScreen extends StatefulWidget {
  const HeroesScreen({super.key});

  @override
  State<HeroesScreen> createState() => _HeroesScreenState();
}

class _HeroesScreenState extends State<HeroesScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _role;

  static const _baseClasses = [
    'Assassin',
    'Fighter',
    'Mage',
    'Marksman',
    'Support',
    'Tank',
  ];

  static List<String> _roleTokens(String role) =>
      role.split(RegExp(r'[\s/]+')).where((t) => t.isNotEmpty).toList();

  List<String> _roles(List<HeroEntry> heroes) {
    final seen = heroes
        .expand((hero) => _roleTokens(hero.heroInfo.role))
        .toSet();
    return _baseClasses.where(seen.contains).toList();
  }

  List<HeroEntry> _filtered(List<HeroEntry> heroes) {
    final query = _query.trim().toLowerCase();
    final list = heroes.where((hero) {
      final matchesRole =
          _role == null || _roleTokens(hero.heroInfo.role).contains(_role);
      final matchesQuery =
          query.isEmpty || hero.heroInfo.name.toLowerCase().contains(query);
      return matchesRole && matchesQuery;
    }).toList();
    list.sort(
      (a, b) => a.heroInfo.name.toLowerCase().compareTo(
        b.heroInfo.name.toLowerCase(),
      ),
    );
    return list;
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _role = null;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final heroes = state.heroes;
    final roles = _roles(heroes);
    final filtered = _filtered(heroes);
    final filtering = _query.isNotEmpty || _role != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth > 1160
                ? (constraints.maxWidth - 1120) / 2
                : 20.0;
            final availableWidth = constraints.maxWidth - horizontal * 2;
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final columns = availableWidth < 280 || textScale > 1.7
                ? 1
                : math.max(2, (availableWidth / 240).floor());
            final cardWidth = (availableWidth - (columns - 1) * 14) / columns;

            return RefreshIndicator(
              onRefresh: () async {
                if (!state.loading) await state.reloadHeroes();
              },
              child: CustomScrollView(
                key: const PageStorageKey('hero-catalog'),
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizontal, 18, horizontal, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const InjectorMark(size: 38),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppBrand.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'HERO CATALOG',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                            letterSpacing: 1.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton.filledTonal(
                                tooltip: 'Refresh hero catalog',
                                onPressed: state.loading
                                    ? null
                                    : state.reloadHeroes,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Choose a hero.',
                            style: theme.textTheme.headlineLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.3,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Find a new look for your next match.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            controller: _search,
                            onChanged: (value) =>
                                setState(() => _query = value),
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) =>
                                FocusScope.of(context).unfocus(),
                            decoration: InputDecoration(
                              hintText: 'Search heroes',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 22,
                              ),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _search.clear();
                                        setState(() => _query = '');
                                      },
                                    ),
                              filled: true,
                              fillColor: colors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 17,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: colors.outlineVariant,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: colors.outlineVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  if (roles.length > 1)
                    SliverToBoxAdapter(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: horizontal),
                        child: Row(
                          children: [
                            _RoleChip(
                              label: 'All heroes',
                              selected: _role == null,
                              onSelected: () => setState(() => _role = null),
                            ),
                            for (final role in roles)
                              _RoleChip(
                                label: role,
                                selected: _role == role,
                                onSelected: () => setState(() => _role = role),
                              ),
                          ],
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      24,
                      horizontal,
                      14,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              filtering ? 'Your results' : 'The collection',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${filtered.length} ${filtered.length == 1 ? 'hero' : 'heroes'}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (state.loading && heroes.isNotEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        0,
                        horizontal,
                        14,
                      ),
                      sliver: const SliverToBoxAdapter(
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    ),
                  if (state.heroCatalogFromDisk && !state.loading &&
                      state.loadError == null)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 14),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Saved catalog · refresh when connected',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  if (state.loadError != null && heroes.isNotEmpty)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        0,
                        horizontal,
                        14,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Couldn’t refresh. Showing the loaded collection.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ),
                    ),
                  if (state.loading && heroes.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (state.loadError != null && heroes.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: CatalogFeedback(
                        icon: Icons.cloud_off_rounded,
                        title: 'The collection couldn’t load.',
                        message: state.loadError!,
                        actionLabel: 'Try again',
                        onAction: state.reloadHeroes,
                      ),
                    )
                  else if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: CatalogFeedback(
                        icon: Icons.search_off_rounded,
                        title: filtering
                            ? 'No matching heroes.'
                            : 'No heroes yet.',
                        message: filtering
                            ? 'Try a different name or reset the class filter.'
                            : 'Refresh the catalog to check for available heroes.',
                        actionLabel: filtering
                            ? 'Reset filters'
                            : 'Refresh catalog',
                        onAction: filtering
                            ? _clearFilters
                            : state.reloadHeroes,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        horizontal,
                        0,
                        horizontal,
                        28,
                      ),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          mainAxisExtent:
                              cardWidth * .96 + 118 * textScale.clamp(1, 2),
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => HeroCard(
                            key: ValueKey(filtered[index].heroInfo.id),
                            hero: filtered[index],
                          ),
                          childCount: filtered.length,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _RoleChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        chipAnimationStyle: ChipAnimationStyle(
          selectAnimation: AnimationStyle(
            duration: catalogMotionDuration(context),
            reverseDuration: catalogMotionDuration(context),
          ),
          enableAnimation: AnimationStyle(
            duration: catalogMotionDuration(context),
            reverseDuration: catalogMotionDuration(context),
          ),
        ),
        onSelected: (_) => onSelected(),
        selectedColor: colors.primary,
        backgroundColor: colors.surface,
        labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: selected ? colors.onPrimary : colors.onSurfaceVariant,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      ),
    );
  }
}

class HeroCard extends StatelessWidget {
  final HeroEntry hero;

  const HeroCard({super.key, required this.hero});

  String get _artwork {
    for (final skin in hero.skins.reversed) {
      if (skin.image.isNotEmpty) return skin.image;
    }
    return hero.heroInfo.portraitIcon;
  }

  bool _isActive(AppState state) {
    if (hero.skins.any(
      (skin) => state.isActiveSkin(hero.heroInfo.id, skin.name),
    )) {
      return true;
    }
    final names = {for (final skin in hero.skins) skin.id: skin.name};
    return hero.skinToSkin.any(
      (group) =>
          group.isNotEmpty &&
          state.isActiveSkin(
            hero.heroInfo.id,
            '${names[group.first.skinInfo] ?? '?'} → ${names[group.last.skinInfo] ?? '?'}',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = _isActive(state);
    final saved = state.favorites.any(
      (favorite) => favorite.heroId == hero.heroInfo.id,
    );
    final role = hero.heroInfo.role
        .split(RegExp(r'[\s/]+'))
        .where((token) => token.isNotEmpty)
        .join(' / ');

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: active ? colors.primary : colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          final duration = catalogMotionDuration(context);
          Navigator.of(context).push(
            PageRouteBuilder<void>(
              transitionDuration: duration,
              reverseTransitionDuration: duration,
              pageBuilder: (_, __, ___) => HeroDetailScreen(hero: hero),
              transitionsBuilder: (_, animation, __, child) => FadeTransition(
                opacity: animation.drive(
                  CurveTween(curve: Curves.easeOutCubic),
                ),
                child: child,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(url: _artwork, fit: BoxFit.cover),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x22000000),
                          Colors.transparent,
                          Color(0x55000000),
                        ],
                      ),
                    ),
                  ),
                  if (active)
                    Positioned(
                      left: 10,
                      top: 10,
                      child: CatalogPill(
                        label: 'Active',
                        icon: Icons.check_rounded,
                        foreground: colors.onPrimary,
                        background: colors.primary,
                      ),
                    ),
                  if (saved)
                    const Positioned(
                      right: 10,
                      bottom: 10,
                      child: CatalogPill(
                        label: 'Saved',
                        icon: Icons.bookmark_rounded,
                        foreground: Colors.white,
                        background: Color(0xC922292F),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hero.heroInfo.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    role.isEmpty ? 'Hero' : role,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${hero.skins.length} ${hero.skins.length == 1 ? 'skin' : 'skins'}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_outward_rounded,
                        size: 17,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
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
