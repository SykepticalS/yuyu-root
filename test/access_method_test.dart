import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:sykepticals_injector/api/lumina_api.dart';
import 'package:sykepticals_injector/models/models.dart';
import 'package:sykepticals_injector/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.sykepticals.injector/engine');
  const lifecycle = EventChannel('com.sykepticals.injector/lifecycle');
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const assets =
      '/storage/emulated/0/Android/data/com.mobile.legends/files/dragon2017/assets';
  const game = <String, Object>{
    'packageName': 'com.mobile.legends',
    'assetsDir': assets,
    'dataDir': '/data/user/0/com.mobile.legends/files/dragon2017/assets',
  };
  const oldSkin = Favorite(
      heroName: 'Hero',
      heroId: 1,
      skinName: 'Old',
      skinSc: 'https://example.invalid/old.zip');
  const newSkin = Favorite(
      heroName: 'Hero',
      heroId: 1,
      skinName: 'New',
      skinSc: 'https://example.invalid/new.zip');
  const cosmetic =
      CosmeticItem(title: 'Recall', sc: 'https://example.invalid/recall.zip');

  late AppState state;
  late Directory temporary;
  late List<MethodCall> calls;
  late Map<String, FutureOr<Object?> Function(MethodCall)> overrides;
  late String rootStatus;
  late String shizukuStatus;
  late String shizukuRequestResult;
  late String archivePath;
  late Completer<MockStreamHandlerEventSink> eventSink;
  var disposed = false;

  // Initialize the catalog client with an encrypted empty-list fixture so init()
  // never makes a real HTTP request or leaves catalog retry timers behind.
  setUpAll(() async {
    final heroes = await http.runWithClient(
      LuminaApi.fetchHeroes,
      () => MockClient(
          (_) async => http.Response('8Jqh78yvvmB2KsbwWLCqsQ==', 200)),
    );
    expect(heroes, isEmpty);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temporary =
        await Directory.systemTemp.createTemp('sykepticals_access_test_');
    state = AppState();
    disposed = false;
    calls = [];
    overrides = {};
    rootStatus = 'granted';
    shizukuStatus = 'permission_required';
    shizukuRequestResult = 'granted';
    archivePath = 'Art/android/old.unity3d';
    eventSink = Completer<MockStreamHandlerEventSink>();
    messenger.setMockStreamHandler(lifecycle, MockStreamHandler.inline(
      onListen: (_, events) {
        if (!eventSink.isCompleted) eventSink.complete(events);
      },
    ));
    messenger.setMockMethodCallHandler(paths, (call) async {
      expect(call.method, 'getApplicationSupportDirectory');
      return temporary.path;
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final override = overrides[call.method];
      if (override != null) return override(call);
      switch (call.method) {
        case 'findGame':
          return game;
        case 'rootState':
          return rootStatus;
        case 'shizukuState':
          return shizukuStatus;
        case 'requestRootAccess':
          return rootStatus;
        case 'requestShizukuAccess':
          shizukuStatus = shizukuRequestResult;
          return shizukuStatus;
        case 'openShizuku':
          return true;
        case 'downloadFile':
          await File(call.arguments['path'] as String)
              .writeAsBytes([0x50, 0x4b, 3, 4]);
          return true;
        case 'listZipEntries':
          return [
            [archivePath, 4]
          ];
        case 'unzip':
        case 'deleteFiles':
          return true;
        case 'clearRepairMarkers':
          return null;
        default:
          throw PlatformException(code: 'UNEXPECTED', message: call.method);
      }
    });
  });

  tearDown(() async {
    if (!disposed) state.dispose();
    // Allow the event subscription's cancel and any final deferred read to finish
    // before removing the mocks or deleting the private test cache.
    await messenger.platformMessagesFinished;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(paths, null);
    messenger.setMockStreamHandler(lifecycle, null);
    await temporary.delete(recursive: true);
  });

  for (final preference in <String?>[null, 'root', 'shizuku', 'unrecognized']) {
    test('startup restores ${preference ?? 'default'} access without prompting',
        () async {
      SharedPreferences.setMockInitialValues(
          {if (preference != null) 'access_method': preference});
      await state.init();
      await eventSink.future;
      final expected =
          preference == 'shizuku' ? AccessMethod.shizuku : AccessMethod.root;
      expect(state.accessMethod, expected);
      expect(calls.where((call) => call.method == '${expected.name}State'),
          hasLength(1));
      expect(
          calls.where((call) =>
              call.method ==
              (expected == AccessMethod.root ? 'shizukuState' : 'rootState')),
          isEmpty);
      expect(calls.where((call) => call.method.startsWith('request')), isEmpty);
      expect(
          calls.where((call) => ['unzip', 'deleteFiles', 'clearRepairMarkers']
              .contains(call.method)),
          isEmpty);
    });
  }

  test('selecting a backend persists it and only refreshes its own status',
      () async {
    await state.refreshEnv();
    calls.clear();
    await state.setAccessMethod(AccessMethod.shizuku);
    expect(state.accessMethod, AccessMethod.shizuku);
    expect((await SharedPreferences.getInstance()).getString('access_method'),
        'shizuku');
    expect(calls.map((call) => call.method), ['findGame', 'shizukuState']);
    expect(state.requestingAccess, isFalse);
    expect(state.switchingAccessMethod, isFalse);
    calls.clear();
    await state.setAccessMethod(AccessMethod.root);
    expect((await SharedPreferences.getInstance()).getString('access_method'),
        'root');
    expect(calls.map((call) => call.method), ['findGame', 'rootState']);
  });

  test('cached root grant never enables or substitutes for unavailable Shizuku',
      () async {
    await state.refreshEnv();
    expect(state.rootState, 'granted');
    expect(state.isReady, isTrue);
    await state.setAccessMethod(AccessMethod.shizuku);
    calls.clear();
    for (final status in [
      'permission_required',
      'denied',
      'not_running',
      'unavailable',
      'unsupported',
      'error'
    ]) {
      shizukuStatus = status;
      await state.refreshEnv();
      expect(state.accessState, status);
      expect(state.rootState, 'granted');
      expect(state.isReady, isFalse);
      await state.injectSkinFromFavorite(newSkin);
      expect(state.operation.message, contains('grant Shizuku access'));
    }
    expect(calls.where((call) => call.method.toLowerCase().contains('root')),
        isEmpty);
    expect(calls.where((call) => call.method == 'unzip'), isEmpty);
  });

  test('explicit Shizuku requests recover from denial without requesting root',
      () async {
    await state.setAccessMethod(AccessMethod.shizuku);
    calls.clear();
    shizukuRequestResult = 'denied';
    await state.requestAccess();
    expect(state.shizukuState, 'denied');
    expect(state.isReady, isFalse);
    shizukuRequestResult = 'granted';
    await state.requestAccess();
    expect(state.isReady, isTrue);
    expect(state.accessStateLabel, 'Granted');
    await state.requestRootAccess();
    expect(calls.where((call) => call.method == 'requestShizukuAccess'),
        hasLength(2));
    expect(calls.where((call) => call.method.toLowerCase().contains('root')),
        isEmpty);
  });

  test('pending Shizuku permission blocks switching and duplicate requests',
      () async {
    await state.setAccessMethod(AccessMethod.shizuku);
    final pending = Completer<String>();
    final started = Completer<void>();
    overrides['requestShizukuAccess'] = (_) {
      started.complete();
      return pending.future;
    };
    final request = state.requestAccess();
    await started.future;
    expect(state.requestingAccess, isTrue);
    expect(state.isReady, isFalse);
    await state.setAccessMethod(AccessMethod.root);
    await state.requestAccess();
    await state.requestRootAccess();
    final beforeRefresh = calls.length;
    await state.refreshEnv();
    expect(calls.length, beforeRefresh);
    expect(state.accessMethod, AccessMethod.shizuku);
    shizukuStatus = 'granted';
    pending.complete('granted');
    await request;
    await messenger.platformMessagesFinished;
    expect(state.requestingAccess, isFalse);
    expect(state.isReady, isTrue);
    expect(calls.where((call) => call.method == 'requestShizukuAccess'),
        hasLength(1));
    expect(calls.where((call) => call.method.toLowerCase().contains('root')),
        isEmpty);
  });

  test('backend switch remains exclusive until its status snapshot finishes',
      () async {
    final snapshot = Completer<String>();
    final started = Completer<void>();
    overrides['shizukuState'] = (_) {
      started.complete();
      return snapshot.future;
    };
    final switching = state.setAccessMethod(AccessMethod.shizuku);
    await started.future;
    expect(state.switchingAccessMethod, isTrue);
    expect(state.isReady, isFalse);
    await state.setAccessMethod(AccessMethod.root);
    await state.requestAccess();
    expect(calls.where((call) => call.method.startsWith('request')), isEmpty);
    snapshot.complete('granted');
    await switching;
    expect(state.accessMethod, AccessMethod.shizuku);
    expect(state.switchingAccessMethod, isFalse);
    expect(state.isReady, isTrue);
  });

  test('late root refresh cannot replace a newer Shizuku selection', () async {
    final oldStatus = Completer<String>();
    final started = Completer<void>();
    overrides['rootState'] = (_) {
      started.complete();
      return oldStatus.future;
    };
    final oldRefresh = state.refreshEnv();
    await started.future;
    shizukuStatus = 'granted';
    await state.setAccessMethod(AccessMethod.shizuku);
    oldStatus.complete('denied');
    await oldRefresh;
    expect(state.accessMethod, AccessMethod.shizuku);
    expect(state.accessState, 'granted');
    expect(state.isReady, isTrue);
    expect(state.environmentError, isNull);
  });

  test('old Shizuku snapshot cannot overwrite a newer permission result',
      () async {
    await state.setAccessMethod(AccessMethod.shizuku);
    final oldStatus = Completer<String>();
    final started = Completer<void>();
    overrides['shizukuState'] = (_) {
      started.complete();
      return oldStatus.future;
    };
    final oldRefresh = state.refreshEnv();
    await started.future;
    await state.requestAccess();
    oldStatus.complete('not_running');
    await oldRefresh;
    expect(state.accessState, 'granted');
    expect(state.isReady, isTrue);
  });

  test(
      'binder lifecycle refreshes selected state without granting or falling back',
      () async {
    SharedPreferences.setMockInitialValues({'access_method': 'shizuku'});
    shizukuStatus = 'granted';
    await state.init();
    final events = await eventSink.future;
    calls.clear();
    final stopped =
        _waitUntil(state, () => state.shizukuState == 'not_running');
    shizukuStatus = 'not_running';
    events.success('accessChanged');
    await stopped;
    expect(state.isReady, isFalse);
    expect(state.accessStateLabel, 'Shizuku stopped');
    final resumed = _waitUntil(state, () => state.shizukuState == 'granted');
    shizukuStatus = 'granted';
    events.success('resume');
    await resumed;
    expect(state.isReady, isTrue);
    expect(calls.where((call) => call.method == 'shizukuState'), hasLength(2));
    expect(
        calls.where((call) =>
            call.method.startsWith('request') ||
            call.method.toLowerCase().contains('root')),
        isEmpty);
  });

  test(
      'active Shizuku mutation blocks switching and failed mutation never falls back',
      () async {
    shizukuStatus = 'granted';
    await state.setAccessMethod(AccessMethod.shizuku);
    final pending = Completer<bool>();
    final started = Completer<void>();
    overrides['unzip'] = (_) {
      started.complete();
      return pending.future;
    };
    calls.clear();
    final injection = state.injectSkinFromFavorite(newSkin);
    await started.future;
    expect(state.operation.running, isTrue);
    await state.setAccessMethod(AccessMethod.root);
    await state.requestAccess();
    await state.requestRootAccess();
    expect(state.accessMethod, AccessMethod.shizuku);
    final beforeRefresh = calls.length;
    shizukuStatus = 'not_running';
    await state.refreshEnv();
    expect(calls.length, beforeRefresh);
    pending.completeError(
        PlatformException(code: 'SHIZUKU', message: 'Shizuku disconnected'));
    await injection;
    await messenger.platformMessagesFinished;
    expect(state.operation.running, isFalse);
    expect(state.operation.message, contains('Shizuku disconnected'));
    expect(state.isReady, isFalse);
    expect(state.isActiveSkin(1, 'New'), isFalse);
    expect(calls.where((call) => call.method == 'deleteFiles'), isEmpty);
    expect(calls.where((call) => call.method.toLowerCase().contains('root')),
        isEmpty);
    expect(
        calls
            .where((call) => call.method == 'unzip')
            .single
            .arguments['accessMethod'],
        'shizuku');
  });

  for (final method in AccessMethod.values) {
    test(
        '${method.label} selection propagates to install, stale cleanup, restore, and cosmetics',
        () async {
      if (method == AccessMethod.shizuku) {
        shizukuStatus = 'granted';
        await state.setAccessMethod(method);
      } else {
        await state.refreshEnv();
      }
      calls.clear();
      await state.injectSkinFromFavorite(oldSkin);
      archivePath = 'Art/android/new.unity3d';
      await state.injectSkinFromFavorite(newSkin);
      expect(state.isActiveSkin(1, 'New'), isTrue);
      await state.advancedRestore();
      expect(
          state.operation.message,
          startsWith(method == AccessMethod.shizuku
              ? 'External repair and reapply completed'
              : 'Advanced restore completed'));
      await state.injectCosmetic(CosmeticCategory.recalls, cosmetic);
      expect(state.isCosmeticInjected(CosmeticCategory.recalls, cosmetic.title),
          isTrue);
      final mutators = calls
          .where((call) => ['unzip', 'deleteFiles', 'clearRepairMarkers']
              .contains(call.method))
          .toList();
      expect(mutators.map((call) => call.method),
          containsAll(['unzip', 'deleteFiles', 'clearRepairMarkers']));
      expect(
          mutators
              .every((call) => call.arguments['accessMethod'] == method.name),
          isTrue);
      expect(calls.where((call) => call.method.startsWith('request')), isEmpty);
      if (method == AccessMethod.shizuku) {
        expect(
            calls.where((call) => call.method.toLowerCase().contains('root')),
            isEmpty);
      }
    });
  }

  for (final operation in ['cosmetic', 'restore']) {
    test(
        '$operation preflight reserves selected backend before asynchronous game lookup',
        () async {
      shizukuStatus = 'granted';
      await state.setAccessMethod(AccessMethod.shizuku);
      if (operation == 'restore') await state.injectSkinFromFavorite(oldSkin);
      final lookup = Completer<Object?>();
      final started = Completer<void>();
      var lookupCount = 0;
      overrides['findGame'] = (_) {
        if (lookupCount++ == 0) {
          started.complete();
          return lookup.future;
        }
        return game;
      };
      calls.clear();
      final future = operation == 'restore'
          ? state.advancedRestore()
          : state.injectCosmetic(CosmeticCategory.recalls, cosmetic);
      await started.future;
      expect(state.operation.running, isTrue);
      await state.setAccessMethod(AccessMethod.root);
      expect(state.accessMethod, AccessMethod.shizuku);
      lookup.complete(game);
      await future;
      expect(state.operation.running, isFalse);
      expect(
          calls
              .where((call) =>
                  ['unzip', 'clearRepairMarkers'].contains(call.method))
              .every((call) => call.arguments['accessMethod'] == 'shizuku'),
          isTrue);
    });
  }

  for (final persistenceSucceeds in [true, false]) {
    test(
        'pending cosmetic mark removal blocks injection and switching until persistence ${persistenceSucceeds ? 'succeeds' : 'fails'}',
        () async {
      shizukuStatus = 'granted';
      await state.setAccessMethod(AccessMethod.shizuku);
      await state.injectCosmetic(CosmeticCategory.recalls, cosmetic);
      expect(state.isCosmeticInjected(CosmeticCategory.recalls, cosmetic.title),
          isTrue);
      final preferences = await SharedPreferences.getInstance();
      final store = _DelayedCosmeticPreferencesStore({
        for (final key in preferences.getKeys())
          'flutter.$key': preferences.get(key)!,
      });
      SharedPreferencesStorePlatform.instance = store;
      calls.clear();

      final removal = state.restoreCosmetic(CosmeticCategory.recalls, cosmetic);
      await store.writeStarted.future;
      expect(state.operation.running, isTrue);
      await state.injectSkinFromFavorite(newSkin);
      await state.setAccessMethod(AccessMethod.root);
      await state.requestAccess();
      await state.refreshEnv();
      expect(calls, isEmpty,
          reason: 'No native work may overlap a pending status mutation');
      expect(state.accessMethod, AccessMethod.shizuku);
      expect(state.operation.running, isTrue);

      store.releaseWrite.complete(persistenceSucceeds);
      await removal;
      expect(state.operation.running, isFalse);
      expect(state.isCosmeticInjected(CosmeticCategory.recalls, cosmetic.title),
          !persistenceSucceeds);
      if (!persistenceSucceeds) {
        expect(state.operation.message, contains('could not be saved'));
      }

      // A later operation remains possible and keeps the selected backend.
      await state.injectSkinFromFavorite(newSkin);
      expect(state.isActiveSkin(1, 'New'), isTrue);
      expect(
          calls
              .where((call) => call.method == 'unzip')
              .single
              .arguments['accessMethod'],
          'shizuku');
    });
  }

  test(
      'permission completion after dispose cannot notify or start another request',
      () async {
    await state.setAccessMethod(AccessMethod.shizuku);
    final permission = Completer<String>();
    final started = Completer<void>();
    overrides['requestShizukuAccess'] = (_) {
      started.complete();
      return permission.future;
    };
    var notifications = 0;
    state.addListener(() => notifications++);
    final request = state.requestAccess();
    await started.future;
    final beforeDispose = notifications;
    state.dispose();
    disposed = true;
    permission.complete('granted');
    await request;
    await state.requestAccess();
    expect(notifications, beforeDispose);
    expect(calls.where((call) => call.method == 'requestShizukuAccess'),
        hasLength(1));
  });
}

class _DelayedCosmeticPreferencesStore extends InMemorySharedPreferencesStore {
  _DelayedCosmeticPreferencesStore(super.data) : super.withData();

  final writeStarted = Completer<void>();
  final releaseWrite = Completer<bool>();
  var _intercepted = false;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key == 'flutter.injected_cosmetics' && !_intercepted) {
      _intercepted = true;
      writeStarted.complete();
      if (!await releaseWrite.future) return false;
    }
    return super.setValue(valueType, key, value);
  }
}

Future<void> _waitUntil(AppState state, bool Function() predicate) {
  if (predicate()) return Future.value();
  final completed = Completer<void>();
  void listener() {
    if (!predicate()) return;
    state.removeListener(listener);
    completed.complete();
  }

  state.addListener(listener);
  return completed.future.timeout(const Duration(seconds: 5), onTimeout: () {
    state.removeListener(listener);
    throw TimeoutException('Expected access state transition was not received');
  });
}
