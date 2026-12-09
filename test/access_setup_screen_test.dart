import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/screens/restore_screen.dart';
import 'package:sykepticals_injector/state/app_state.dart';
import 'package:sykepticals_injector/theme/app_theme.dart';

void main() {
  testWidgets('choosing Shizuku does not request access until the user asks',
      (tester) async {
    final state = _SetupState();
    await _mount(tester, state);
    expect(state.accessMethod, AccessMethod.root);
    expect(state.requests, isEmpty);

    await tester.tap(find.byKey(const ValueKey('access-method-shizuku')));
    await tester.pumpAndSettle();
    expect(state.accessMethod, AccessMethod.shizuku);
    expect(state.methodChanges, 1);
    expect(state.requests, isEmpty);
    expect(find.text('Request Shizuku access'), findsOneWidget);
    expect(find.text('Open Shizuku'), findsOneWidget);

    final authorization = Completer<String>();
    state.authorization = authorization;
    await tester.ensureVisible(find.text('Request Shizuku access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request Shizuku access'));
    await tester.pump();
    expect(state.requests, [AccessMethod.shizuku]);
    expect(find.text('Checking Shizuku access...'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Checking Shizuku access...'))
          .onPressed,
      isNull,
    );
    await _scrollToTop(tester);
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('access-method-root')))
          .onTap,
      isNull,
    );

    authorization.complete('granted');
    await tester.pumpAndSettle();
    expect(state.isReady, isTrue);
    expect(find.text('Recheck Shizuku access'), findsOneWidget);
    expect(state.requests, [AccessMethod.shizuku]);
    expect(state.methodChanges, 1);
  });

  testWidgets('Open Shizuku is explicit and reports an unavailable launcher',
      (tester) async {
    final state = _SetupState()
      ..method = AccessMethod.shizuku
      ..status = 'not_running'
      ..canOpenShizuku = false;
    await _mount(tester, state);
    expect(state.opens, 0);
    expect(state.requests, isEmpty);
    expect(find.text('Start the Shizuku service, then request access.'),
        findsOneWidget);
    await tester.ensureVisible(find.text('Open Shizuku'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Shizuku'));
    await tester.pumpAndSettle();
    expect(state.opens, 1);
    expect(state.requests, isEmpty);
    expect(find.textContaining('Could not open Shizuku.'), findsOneWidget);
    expect(state.accessMethod, AccessMethod.shizuku);
  });

  testWidgets('operations, authorization, and switching lock the method choice',
      (tester) async {
    final state = _SetupState();
    await _mount(tester, state);
    for (final phase in ['operation', 'authorization', 'switching']) {
      state
        ..busy = phase == 'operation'
        ..requesting = phase == 'authorization'
        ..switching = phase == 'switching';
      state.refreshFixture();
      await tester.pump();
      expect(
        tester
            .widget<InkWell>(
                find.byKey(const ValueKey('access-method-shizuku')))
            .onTap,
        isNull,
        reason: '$phase must prevent switching backends',
      );
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      await _scrollToTop(tester);
    }
    expect(state.methodChanges, 0);
    expect(state.requests, isEmpty);
  });

  testWidgets('Shizuku restore explains external-only cleanup before running',
      (tester) async {
    final state = _SetupState()
      ..method = AccessMethod.shizuku
      ..status = 'granted';
    await _mount(tester, state);
    await _scrollToBottom(tester);
    expect(find.textContaining('Private game repair markers require Root.'),
        findsOneWidget);
    await tester.ensureVisible(find.text('Reapply active skins'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reapply active skins'));
    await tester.pumpAndSettle();
    expect(find.text('External restore?'), findsOneWidget);
    expect(find.textContaining('Clears the external repair marker'),
        findsOneWidget);
    expect(find.textContaining('are kept when using Shizuku'), findsOneWidget);
    expect(state.restoreCalls, 0);
    await tester.tap(find.text('Run restore'));
    await tester.pumpAndSettle();
    expect(state.restoreCalls, 1);
  });

  for (final dark in [false, true]) {
    for (final size in [(390.0, 1.0), (320.0, 1.8)]) {
      testWidgets(
          'Shizuku setup fits ${size.$1}px at ${size.$2} scale in ${dark ? 'dark' : 'light'} mode',
          (tester) async {
        final state = _SetupState()
          ..method = AccessMethod.shizuku
          ..status = 'not_running';
        await _mount(tester, state,
            width: size.$1, textScale: size.$2, dark: dark);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Shizuku setup guide'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Shizuku setup guide'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _scrollToBottom(tester);
        expect(tester.takeException(), isNull);
        expect(state.requests, isEmpty);
      });
    }
  }
}

Future<void> _mount(
  WidgetTester tester,
  _SetupState state, {
  double width = 390,
  double textScale = 1,
  bool dark = true,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: dark ? buildDarkTheme() : buildAppTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const RestoreScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollToBottom(WidgetTester tester) async {
  final scrollable =
      tester.state<ScrollableState>(find.byType(Scrollable).first);
  scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
  await tester.pumpAndSettle();
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final scrollable =
      tester.state<ScrollableState>(find.byType(Scrollable).first);
  scrollable.position.jumpTo(0);
  await tester.pumpAndSettle();
}

/// UI fixtures only. No permission prompt, shell, game file, or network access.
class _SetupState extends AppState {
  AccessMethod method = AccessMethod.root;
  String status = 'unknown';
  bool busy = false;
  bool requesting = false;
  bool switching = false;
  bool canOpenShizuku = true;
  int opens = 0;
  int methodChanges = 0;
  int restoreCalls = 0;
  final List<AccessMethod> requests = [];
  Completer<String>? authorization;

  void refreshFixture() => notifyListeners();

  @override
  AccessMethod get accessMethod => method;
  @override
  String get accessMethodLabel =>
      method == AccessMethod.root ? 'Root' : 'Shizuku';
  @override
  String get accessState => status;
  @override
  String get accessStateLabel => switch (status) {
        'granted' => 'Granted',
        'not_running' => 'Service not running',
        'permission_required' => 'Permission required',
        _ => 'Not checked',
      };
  @override
  String get accessMessage => status == 'not_running'
      ? 'Start the Shizuku service, then request access.'
      : 'Request access when you are ready.';
  @override
  bool get requestingAccess => requesting;
  @override
  bool get switchingAccessMethod => switching;
  @override
  GameTarget get game => const GameTarget(packageName: 'com.mobile.legends');
  @override
  bool get isReady => status == 'granted' && !requesting && !switching;
  @override
  OperationState get operation => OperationState(running: busy);
  @override
  int get restoreTargetCount => 2;
  @override
  Future<void> setAccessMethod(AccessMethod value) async {
    methodChanges++;
    method = value;
    status = value == AccessMethod.shizuku ? 'permission_required' : 'unknown';
    notifyListeners();
  }

  @override
  Future<void> requestAccess() async {
    requests.add(method);
    requesting = true;
    notifyListeners();
    status = authorization == null ? 'granted' : await authorization!.future;
    requesting = false;
    notifyListeners();
  }

  @override
  Future<bool> openShizuku() async {
    opens++;
    return canOpenShizuku;
  }

  @override
  Future<void> advancedRestore() async => restoreCalls++;
}
