import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/services/engine_service.dart';
import 'package:sykepticals_injector/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.sykepticals.injector/engine');
  const pathsChannel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const assets =
      '/storage/emulated/0/Android/data/com.mobile.legends/files/dragon2017/assets';
  const oldSkin = Favorite(
    heroName: 'Hero',
    heroId: 1,
    skinName: 'Old',
    skinSc: 'https://example.invalid/old.zip',
  );
  const newSkin = Favorite(
    heroName: 'Hero',
    heroId: 1,
    skinName: 'New',
    skinSc: 'https://example.invalid/new.zip',
  );
  late AppState state;
  late Directory temporary;
  late List<MethodCall> calls;
  late String cachedStatus;
  late bool failExtraction;
  late bool failCleanup;
  late String archivePath;
  Completer<bool>? pendingExtraction;
  Completer<void>? extractionStarted;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temporary = await Directory.systemTemp.createTemp('sykepticals_injector_test_');
    state = AppState();
    calls = [];
    cachedStatus = 'granted';
    failExtraction = false;
    failCleanup = false;
    pendingExtraction = null;
    extractionStarted = null;
    archivePath = 'Art/android/old.unity3d';
    messenger.setMockMethodCallHandler(pathsChannel, (call) async {
      expect(call.method, 'getApplicationSupportDirectory');
      return temporary.path;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'findGame':
          return {
            'packageName': 'com.mobile.legends',
            'assetsDir': assets,
            'dataDir':
                '/data/user/0/com.mobile.legends/files/dragon2017/assets',
          };
        case 'rootState':
          return cachedStatus;
        case 'downloadFile':
          await File(call.arguments['path'] as String)
              .writeAsBytes([0x50, 0x4b, 3, 4]);
          return true;
        case 'listZipEntries':
          return [
            [archivePath, 4],
          ];
        case 'unzip':
          if (pendingExtraction != null) {
            cachedStatus = 'unknown';
            extractionStarted!.complete();
            return pendingExtraction!.future;
          }
          if (failExtraction) {
            cachedStatus = 'denied';
            throw PlatformException(
              code: 'UNZIP',
              message: 'Root access denied',
            );
          }
          return true;
        case 'deleteFiles':
          if (failCleanup) {
            throw PlatformException(code: 'DELETE', message: 'Cleanup refused');
          }
          return true;
        default:
          throw PlatformException(code: 'UNEXPECTED', message: call.method);
      }
    });
    await state.refreshEnv();
  });

  tearDown(() async {
    state.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(pathsChannel, null);
    await temporary.delete(recursive: true);
  });

  test('cache stays under the private persistent directory', () async {
    expect(
      (await EngineService.cacheDir()).path,
      '${temporary.path}/skin_cache',
    );
  });

  test(
      'resume during a pending su operation does not revoke completed authorization',
      () async {
    pendingExtraction = Completer<bool>();
    extractionStarted = Completer<void>();
    final injection = state.injectSkinFromFavorite(newSkin);
    await extractionStarted!.future;
    expect(state.operation.running, isTrue);
    expect(cachedStatus, 'unknown');
    final callsBeforeResume = calls.length;

    await state.refreshEnv();

    expect(calls.length, callsBeforeResume);
    expect(state.rootState, 'granted');
    cachedStatus = 'granted';
    pendingExtraction!.complete(true);
    await injection;

    expect(state.operation.running, isFalse);
    expect(state.operation.message, startsWith('Injected:'));
    expect(state.isReady, isTrue);
  });

  test('a saved pack is applied again without downloading', () async {
    await state.injectSkinFromFavorite(oldSkin);
    expect(state.isActiveSkin(1, 'Old'), isTrue);
    calls.clear();
    await state.injectSkinFromFavorite(oldSkin);
    expect(calls.where((call) => call.method == 'downloadFile'), isEmpty);
    expect(calls.where((call) => call.method == 'unzip'), hasLength(1));
  });

  test('failed access does not discard an already downloaded pack', () async {
    await state.injectSkinFromFavorite(oldSkin);
    failExtraction = true;
    await state.injectSkinFromFavorite(oldSkin);
    failExtraction = false;
    cachedStatus = 'granted';
    await state.refreshEnv();
    calls.clear();
    await state.injectSkinFromFavorite(oldSkin);
    expect(calls.where((call) => call.method == 'downloadFile'), isEmpty);
    expect(state.operation.message, startsWith('Injected:'));
  });

  test('native extraction failure never drives privileged cleanup', () async {
    await state.injectSkinFromFavorite(oldSkin);
    expect(state.isActiveSkin(1, 'Old'), isTrue);
    calls.clear();
    archivePath = 'Art/android/new.unity3d';
    failExtraction = true;

    await state.injectSkinFromFavorite(newSkin);

    expect(state.operation.message, contains('Root access denied'));
    expect(state.rootState, 'denied');
    expect(state.isReady, isFalse);
    expect(state.isActiveSkin(1, 'Old'), isTrue);
    expect(calls.where((call) => call.method == 'deleteFiles'), isEmpty);
    expect(calls.where((call) => call.method == 'requestRootAccess'), isEmpty);
  });

  test(
    'unsafe archive name is refused before extraction or privileged cleanup',
    () async {
      archivePath = '../../other-app/file';

      await state.injectSkinFromFavorite(newSkin);

      expect(state.operation.message, contains('unsafe asset path'));
      expect(calls.where((call) => call.method == 'unzip'), isEmpty);
      expect(calls.where((call) => call.method == 'deleteFiles'), isEmpty);
      expect(state.isActiveSkin(1, 'New'), isFalse);
    },
  );

  test(
    'cleanup failure keeps new files and retains stale paths for retry',
    () async {
      await state.injectSkinFromFavorite(oldSkin);
      calls.clear();
      archivePath = 'Art/android/new.unity3d';
      failCleanup = true;

      await state.injectSkinFromFavorite(newSkin);

      expect(state.isActiveSkin(1, 'New'), isTrue);
      expect(
        state.operation.message,
        contains('Warning: Old-file cleanup failed'),
      );
      final failedCleanup =
          calls.where((call) => call.method == 'deleteFiles').toList();
      expect(failedCleanup.length, 1);
      expect(failedCleanup.single.arguments['paths'], [
        '$assets/Art/android/old.unity3d',
      ]);

      calls.clear();
      failCleanup = false;
      await state.injectSkinFromFavorite(newSkin);

      final retryCleanup =
          calls.where((call) => call.method == 'deleteFiles').toList();
      expect(retryCleanup.length, 1);
      expect(retryCleanup.single.arguments['paths'], [
        '$assets/Art/android/old.unity3d',
      ]);
      expect(state.operation.message, isNot(contains('Warning')));
    },
  );
}
