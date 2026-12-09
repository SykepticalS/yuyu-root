import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.sykepticals.injector/engine');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const game = {
    'packageName': 'com.mobile.legends',
    'assetsDir':
        '/storage/emulated/0/Android/data/com.mobile.legends/files/dragon2017/assets',
    'dataDir': '/data/user/0/com.mobile.legends/files/dragon2017/assets',
  };
  late AppState state;
  late List<String> calls;
  late String cachedStatus;

  setUp(() {
    state = AppState();
    calls = [];
    cachedStatus = 'unknown';
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'findGame' => game,
        'rootState' => cachedStatus,
        'requestRootAccess' => cachedStatus,
        _ => throw PlatformException(code: 'UNEXPECTED', message: call.method),
      };
    });
  });

  tearDown(() {
    state.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'environment refresh does not prompt and unknown root blocks injection',
    () async {
      await state.refreshEnv();
      await state.refreshEnv();
      expect(state.isReady, isFalse);
      expect(state.rootState, 'unknown');
      await state.injectSkinFromFavorite(
        const Favorite(
          heroId: 1,
          skinName: 'Example',
          skinSc: 'https://example.invalid/skin.zip',
        ),
      );
      expect(state.operation.message, contains('grant root access'));
      expect(calls, ['findGame', 'rootState', 'findGame', 'rootState']);
    },
  );

  test(
    'explicit denied then granted requests update readiness immediately',
    () async {
      cachedStatus = 'denied';
      await state.requestRootAccess();
      expect(state.rootState, 'denied');
      expect(state.rootAccessMessage, contains('root manager'));
      expect(state.isReady, isFalse);

      cachedStatus = 'granted';
      await state.requestRootAccess();
      expect(state.rootState, 'granted');
      expect(state.isReady, isTrue);
      expect(state.requestingRoot, isFalse);
      expect(calls.where((name) => name == 'requestRootAccess').length, 2);
    },
  );

  test(
    'pending authorization disables readiness and duplicate requests',
    () async {
      final authorization = Completer<String>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'requestRootAccess') return authorization.future;
        if (call.method == 'findGame') return game;
        throw PlatformException(code: 'UNEXPECTED', message: call.method);
      });

      final first = state.requestRootAccess();
      expect(state.requestingRoot, isTrue);
      expect(state.isReady, isFalse);
      await state.requestRootAccess();
      authorization.complete('granted');
      await first;

      expect(state.requestingRoot, isFalse);
      expect(state.isReady, isTrue);
      expect(calls.where((name) => name == 'requestRootAccess').length, 1);
    },
  );

  test(
    'bridge failure is recoverable and does not leave the request busy',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'ROOT', message: 'Root check failed');
      });
      await state.requestRootAccess();
      expect(state.requestingRoot, isFalse);
      expect(state.rootState, 'error');
      expect(state.environmentError, contains('Root check failed'));
      expect(state.isReady, isFalse);
    },
  );

  test('an older resume snapshot cannot overwrite a newer authorization',
      () async {
    final snapshotStarted = Completer<void>();
    final oldSnapshot = Completer<String>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'findGame') return game;
      if (call.method == 'rootState') {
        snapshotStarted.complete();
        return oldSnapshot.future;
      }
      if (call.method == 'requestRootAccess') return 'granted';
      throw PlatformException(code: 'UNEXPECTED', message: call.method);
    });

    final refresh = state.refreshEnv();
    await snapshotStarted.future;
    await state.requestRootAccess();
    expect(state.isReady, isTrue);

    oldSnapshot.complete('unknown');
    await refresh;

    expect(state.rootState, 'granted');
    expect(state.isReady, isTrue);
    expect(state.environmentError, isNull);
  });

  test('granted root still requires an installed game', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'findGame') return null;
      return 'granted';
    });
    await state.requestRootAccess();
    expect(state.rootState, 'granted');
    expect(state.isReady, isFalse);
  });
}
