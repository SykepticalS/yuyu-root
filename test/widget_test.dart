import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sykepticals_injector/brand/app_brand.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/screens/hero_detail_screen.dart';
import 'package:sykepticals_injector/screens/home_shell.dart';
import 'package:sykepticals_injector/state/app_state.dart';
import 'package:sykepticals_injector/state/theme_controller.dart';
import 'package:sykepticals_injector/theme/app_theme.dart';
import 'package:sykepticals_injector/widgets/app_image.dart';
import 'package:sykepticals_injector/widgets/operation_banner.dart';

const _argus = HeroEntry(
  heroInfo: HeroInfo(id: 21, name: 'Argus', role: 'Fighter', lane: 'EXP Lane'),
  skins: [
    Skin(id: 210, name: 'Default'),
    Skin(id: 211, name: 'Darth Vader', type: 'Star Wars'),
  ],
  defaultSkins: [
    DefaultSkin(skinInfo: 211, sc: 'https://example.com/default-vader.zip')
  ],
  skinToSkin: [
    [
      SkinToSkin(skinInfo: 210),
      SkinToSkin(skinInfo: 211, sc: 'https://example.com/transform-vader.zip')
    ],
  ],
);

void main() {
  testWidgets(
      'bottom navigation preserves search and only loads a tab on first visit',
      (tester) async {
    final state = _CatalogState();
    await _mount(tester, state, const HomeShell());
    expect(find.text(AppBrand.name), findsOneWidget);
    expect(state.cosmeticLoads, 0);
    await tester.enterText(find.byType(TextField), 'argus');
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsNothing);
    expect(find.text('Argus'), findsOneWidget);
    await tester.tap(find.byType(NavigationDestination).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsWidgets);
    await tester.tap(find.byType(NavigationDestination).first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'argus');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(NavigationDestination).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NavigationDestination).first);
      await tester.pumpAndSettle();
    }
    expect(state.cosmeticLoads, 1);
    expect(state.rootRequests, 0);
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup remains reachable and opening it does not request root',
      (tester) async {
    final state = _CatalogState()..ready = false;
    await _mount(tester, state, const HomeShell());
    await tester.tap(find.text('Set up'));
    await tester.pumpAndSettle();
    expect(find.text('Request root access'), findsOneWidget);
    expect(state.rootRequests, 0);
    await tester.ensureVisible(find.text('Request root access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request root access'));
    await tester.pumpAndSettle();
    expect(state.rootRequests, 1);
    expect(find.text('Recheck root access'), findsOneWidget);
  });

  testWidgets(
      'skin card favorites and injection keep the selected pack mapping',
      (tester) async {
    final state = _CatalogState();
    await _mount(tester, state, const HeroDetailScreen(hero: _argus));
    final save = find.byTooltip('Save to favorites').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(state.isFavorite(21, 'Darth Vader'), isTrue);
    final inject = find.widgetWithText(FilledButton, 'Inject').last;
    await tester.ensureVisible(inject);
    await tester.tap(inject);
    await tester.pumpAndSettle();
    expect(state.lastSkin, 'Darth Vader');
    expect(state.lastUrl, 'https://example.com/default-vader.zip');
    expect(tester.takeException(), isNull);
  });

  testWidgets('transform displays and sends the correct source and target',
      (tester) async {
    final state = _CatalogState();
    await _mount(tester, state, const HeroDetailScreen(hero: _argus));
    await tester.ensureVisible(find.text('Transforms'));
    await tester.tap(find.text('Transforms'));
    await tester.pumpAndSettle();
    final apply = find.widgetWithText(FilledButton, 'Apply transform');
    await tester.ensureVisible(apply);
    expect(find.text('FROM'), findsOneWidget);
    expect(find.text('TO'), findsOneWidget);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(state.lastFrom, 'Default');
    expect(state.lastSkin, 'Darth Vader');
    expect(state.lastUrl, 'https://example.com/transform-vader.zip');
    expect(tester.takeException(), isNull);
  });

  testWidgets('unready detail cannot invoke an injection', (tester) async {
    final state = _CatalogState()..ready = false;
    await _mount(tester, state, const HeroDetailScreen(hero: _argus));
    await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Setup required').last);
    for (final button in tester.widgetList<FilledButton>(
        find.widgetWithText(FilledButton, 'Setup required'))) {
      expect(button.onPressed, isNull);
    }
    expect(state.lastUrl, isNull);
  });

  for (final dimensions in [(320.0, 1.5), (390.0, 2.0)]) {
    testWidgets(
        'catalog and detail fit ${dimensions.$1}px at ${dimensions.$2}x text',
        (tester) async {
      final state = _CatalogState();
      await _mount(tester, state, const HomeShell(),
          width: dimensions.$1, scale: dimensions.$2);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField), 'argus');
      await tester.pumpAndSettle();
      await tester.drag(
          find.byType(CustomScrollView).first, const Offset(0, -360));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Argus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Argus'));
      await tester.pumpAndSettle();
      expect(find.byType(HeroDetailScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(
          find.byType(CustomScrollView).last, const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final result in [
    (0, 'Couldn’t finish'),
    (1, 'Some skins need attention'),
    (3, 'All set')
  ]) {
    testWidgets(
        'completed batch with ${result.$1} of3 successes is reported honestly',
        (tester) async {
      final state = _CatalogState()
        ..receipt = OperationState(
            message: 'Injected ${result.$1}, skipped0, failed ${3 - result.$1}',
            done: result.$1,
            total: 3);
      await _mount(tester, state, const Scaffold(body: OperationBanner()));
      expect(find.text(result.$2), findsOneWidget);
      if (result.$1 < 3) {
        expect(find.text('All set'), findsNothing);
        await tester.tap(find.text('View details'));
        await tester.pumpAndSettle();
        expect(find.byType(SelectableText), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('offline artwork respects its requested dimensions in a row',
      (tester) async {
    await _mount(
        tester,
        _CatalogState(),
        const Scaffold(
            body: Row(children: [
          AppImage(url: '', width: 78, height: 96),
          Expanded(child: Text('Darth Vader')),
        ])));
    expect(tester.getSize(find.byType(AppImage)), const Size(78, 96));
    expect(tester.takeException(), isNull);
  });
}

Future<void> _mount(WidgetTester tester, _CatalogState state, Widget screen,
    {double width = 390, double scale = 1}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
  final theme = ThemeController();
  addTearDown(state.dispose);
  addTearDown(theme.dispose);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AppState>.value(value: state),
      ChangeNotifierProvider<ThemeController>.value(value: theme)
    ],
    child: MaterialApp(
      theme: buildDarkTheme(),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale), disableAnimations: true),
          child: child!),
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
}

class _CatalogState extends AppState {
  bool ready = true;
  int cosmeticLoads = 0;
  int rootRequests = 0;
  String? lastSkin;
  String? lastFrom;
  String? lastUrl;
  OperationState receipt = const OperationState();
  final List<Favorite> _saved = [];
  @override
  List<HeroEntry> get heroes => const [
        HeroEntry(heroInfo: HeroInfo(id: 1, name: 'Alice', role: 'Mage')),
        _argus
      ];
  @override
  bool get loading => false;
  @override
  bool get isReady => ready;
  @override
  GameTarget get game => const GameTarget(packageName: 'com.mobile.legends');
  @override
  String get rootState => ready ? 'granted' : 'unknown';
  @override
  String get rootStateLabel => ready ? 'Granted' : 'Not checked';
  @override
  OperationState get operation => receipt;
  @override
  List<Favorite> get favorites => _saved;
  @override
  bool isFavorite(int heroId, String skinName) =>
      _saved.any((f) => f.heroId == heroId && f.skinName == skinName);
  @override
  Future<void> addFavorite(
      HeroEntry hero, String skinName, String image, String sc) async {
    _saved.add(Favorite(
        heroId: hero.heroInfo.id,
        heroName: hero.heroInfo.name,
        skinName: skinName,
        skinImage: image,
        skinSc: sc));
    notifyListeners();
  }

  @override
  Future<void> removeFavorite(int heroId, String skinName) async {
    _saved.removeWhere((f) => f.heroId == heroId && f.skinName == skinName);
    notifyListeners();
  }

  @override
  Future<void> loadCosmetics(CosmeticCategory category) async {
    cosmeticLoads++;
  }

  @override
  Future<void> requestRootAccess() async {
    rootRequests++;
    ready = true;
    notifyListeners();
  }

  @override
  Future<void> injectSkin(
      HeroEntry hero, String skinName, String image, String sc) async {
    lastSkin = skinName;
    lastUrl = sc;
  }

  @override
  Future<void> injectSkinToSkin(
      HeroEntry hero, String fromSkin, String toSkin, String sc) async {
    lastFrom = fromSkin;
    lastSkin = toSkin;
    lastUrl = sc;
  }
}
