import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/screens/cosmetics_screen.dart';
import 'package:sykepticals_injector/screens/favorites_screen.dart';
import 'package:sykepticals_injector/screens/restore_screen.dart';
import 'package:sykepticals_injector/screens/settings_screen.dart';
import 'package:sykepticals_injector/state/app_state.dart';
import 'package:sykepticals_injector/state/theme_controller.dart';
import 'package:sykepticals_injector/theme/app_theme.dart';

void main() {
  final screens = <String, Widget>{
    'Library': const FavoritesScreen(),
    'Cosmetics': const CosmeticsScreen(),
    'Setup': const RestoreScreen(),
    'Settings': const SettingsScreen(),
  };

  for (final dark in [false, true]) {
    for (final size in [(390.0, 1.0), (320.0, 1.8)]) {
      for (final screen in screens.entries) {
        testWidgets(
          '${screen.key} fits ${size.$1}px at ${size.$2} text scale in ${dark ? 'dark' : 'light'} mode',
          (tester) async {
            final originalErrorHandler = FlutterError.onError;
            final layoutErrors = <FlutterErrorDetails>[];
            FlutterError.onError = (details) {
              layoutErrors.add(details);
              originalErrorHandler?.call(details);
            };
            addTearDown(() => FlutterError.onError = originalErrorHandler);
            await _mount(
              tester,
              screen: screen.value,
              state: _UtilityState(),
              width: size.$1,
              textScale: size.$2,
              dark: dark,
            );
            expect(find.text(screen.key), findsOneWidget);
            expect(tester.takeException(), isNull,
                reason:
                    layoutErrors.map((error) => error.toString()).join('\n'));
            await _scrollToBottom(tester);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('library keeps batch injection behind its confirmation',
      (tester) async {
    final state = _UtilityState();
    await _mount(tester, screen: const FavoritesScreen(), state: state);
    await tester.tap(find.text('Inject all favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Inject all favorites?'), findsOneWidget);
    expect(state.batchCalls, 0);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(state.batchCalls, 0);
    await tester.tap(find.text('Inject all favorites'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inject all'));
    await tester.pumpAndSettle();
    expect(state.batchCalls, 1);
  });

  testWidgets('cosmetics confirms mark removal and describes retained files',
      (tester) async {
    final state = _UtilityState();
    await _mount(tester, screen: const CosmeticsScreen(), state: state);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Injected'));
    await tester.pumpAndSettle();
    expect(find.text('Remove injection mark?'), findsOneWidget);
    expect(find.textContaining('files stay on disk'), findsOneWidget);
    expect(state.markRemovals, 0);
    await tester.tap(find.text('Remove mark'));
    await tester.pumpAndSettle();
    expect(state.markRemovals, 1);
  });

  testWidgets('advanced restore retains explicit re-injection confirmation',
      (tester) async {
    final state = _UtilityState();
    await _mount(tester, screen: const RestoreScreen(), state: state);
    await _scrollToBottom(tester);
    await tester.ensureVisible(find.text('Reapply active skins'));
    await tester.tap(find.text('Reapply active skins'));
    await tester.pumpAndSettle();
    expect(find.textContaining('re-injects the 2 currently injected'),
        findsOneWidget);
    expect(state.restoreCalls, 0);
    await tester.tap(find.text('Run restore'));
    await tester.pumpAndSettle();
    expect(state.restoreCalls, 1);
  });

  testWidgets(
      'theme controls persist selection and history clear leaves favorites',
      (tester) async {
    final state = _UtilityState();
    final theme =
        await _mount(tester, screen: const SettingsScreen(), state: state);
    await tester.ensureVisible(find.text('Dark'));
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(theme.mode, ThemeMode.dark);
    expect((await SharedPreferences.getInstance()).getString('theme_mode'),
        'dark');
    expect(Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
        Brightness.dark);
    await _scrollToBottom(tester);
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(state.history, isEmpty);
    expect(state.favorites, hasLength(2));
    expect(state.restoreTargetCount, 2);
    expect(find.text('A clean slate'), findsOneWidget);
  });

  testWidgets('unready and busy states retain disabled privileged actions',
      (tester) async {
    final state = _UtilityState()..ready = false;
    await _mount(tester, screen: const FavoritesScreen(), state: state);
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Inject all favorites'))
            .onPressed,
        isNull);
    state.ready = true;
    state.busy = true;
    state.refreshFixture();
    await tester.pump();
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Operation in progress'))
            .onPressed,
        isNull);
    expect(state.batchCalls, 0);
  });

  testWidgets('empty, loading, and error states remain readable and retryable',
      (tester) async {
    final state = _UtilityState()..empty = true;
    await _mount(tester,
        screen: const CosmeticsScreen(),
        state: state,
        width: 320,
        textScale: 1.8);
    expect(find.text('Nothing here just yet'), findsOneWidget);
    state.catalogLoading = true;
    state.refreshFixture();
    await tester.pump();
    expect(find.text('Loading the collection'), findsOneWidget);
    state.catalogLoading = false;
    state.catalogFailure =
        'Unable to reach the cosmetics collection. Please check your connection and try again.';
    state.refreshFixture();
    await tester.pump();
    await _scrollToBottom(tester);
    expect(find.text('Couldn’t load cosmetics'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(state.reloadCalls, 1);
    expect(tester.takeException(), isNull);
  });
}

Future<ThemeController> _mount(
  WidgetTester tester, {
  required Widget screen,
  required _UtilityState state,
  double width = 390,
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(
      {'theme_mode': dark ? 'dark' : 'light'});
  final theme = ThemeController();
  addTearDown(state.dispose);
  addTearDown(theme.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        ChangeNotifierProvider<ThemeController>.value(value: theme),
      ],
      child: Consumer<ThemeController>(
        builder: (context, controller, _) => MaterialApp(
          theme: buildAppTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: controller.mode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: true),
            child: child!,
          ),
          home: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return theme;
}

Future<void> _scrollToBottom(WidgetTester tester) async {
  final scrollable =
      tester.state<ScrollableState>(find.byType(Scrollable).first);
  scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
  await tester.pumpAndSettle();
}

/// Fixture data only: these tests never access the network, root, or game files.
class _UtilityState extends AppState {
  bool ready = true;
  bool busy = false;
  bool empty = false;
  bool catalogLoading = false;
  String? catalogFailure;
  bool historyCleared = false;
  int batchCalls = 0;
  int restoreCalls = 0;
  int markRemovals = 0;
  int reloadCalls = 0;

  void refreshFixture() => notifyListeners();

  @override
  bool get isReady => ready;
  @override
  OperationState get operation => OperationState(running: busy);
  @override
  GameTarget get game => const GameTarget(packageName: 'com.mobile.legends');
  @override
  String get rootState => ready ? 'granted' : 'unknown';
  @override
  String get rootStateLabel => ready ? 'Granted' : 'Not checked';
  @override
  String get rootAccessMessage =>
      'Access is checked for each operation. Your connection status appears here.';
  @override
  int get restoreTargetCount => 2;

  @override
  List<Favorite> get favorites => empty
      ? []
      : const [
          Favorite(
              heroName: 'Lunox',
              heroId: 101,
              skinName: 'Divine Goddess of the Twilight Realm'),
          Favorite(heroName: 'Gusion', heroId: 102, skinName: 'Cosmic Gleam'),
        ];
  @override
  bool isActiveSkin(int heroId, String skinName) => heroId == 101;
  @override
  List<History> get history => historyCleared
      ? []
      : const [
          History(
              heroName: 'Lunox',
              skinName: 'Divine Goddess of the Twilight Realm',
              timestamp: 1796814000000),
          History(
              heroName: 'Gusion',
              skinName: 'Cosmic Gleam',
              timestamp: 1796810000000),
        ];
  @override
  List<CosmeticItem> cosmetics(CosmeticCategory category) => empty
      ? []
      : const [
          CosmeticItem(title: 'A Very Long Celestial Recall Effect'),
          CosmeticItem(title: 'Starlight Arrival'),
        ];
  @override
  bool isCosmeticLoading(CosmeticCategory category) => catalogLoading;
  @override
  String? cosmeticError(CosmeticCategory category) => catalogFailure;
  @override
  bool isCosmeticInjected(CosmeticCategory category, String title) =>
      title.startsWith('A Very Long');
  @override
  Future<void> loadCosmetics(CosmeticCategory category) async {}
  @override
  Future<void> reloadCosmetics(CosmeticCategory category) async {
    reloadCalls++;
  }

  @override
  Future<void> injectAllFavorites() async {
    batchCalls++;
  }

  @override
  Future<void> advancedRestore() async {
    restoreCalls++;
  }

  @override
  Future<void> restoreCosmetic(
      CosmeticCategory category, CosmeticItem item) async {
    markRemovals++;
  }

  @override
  Future<void> clearHistory() async {
    historyCleared = true;
    notifyListeners();
  }
}
