import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/lumina_api.dart';
import '../brand/app_brand.dart';
import '../models/models.dart';
import '../services/asset_path.dart';
import '../services/engine_service.dart';

class OperationState {
  final bool running;
  final String message;
  final int done;
  final int total;
  final int step;
  final int stepTotal;
  final String stepLabel;
  final String activeKey;

  const OperationState({
    this.running = false,
    this.message = '',
    this.done = 0,
    this.total = 0,
    this.step = 0,
    this.stepTotal = 0,
    this.stepLabel = '',
    this.activeKey = '',
  });

  double get stepFraction =>
      stepTotal <= 0 ? 0 : (step / stepTotal).clamp(0.0, 1.0);

  double get overallFraction {
    if (total <= 0) return stepFraction;
    return ((done + stepFraction) / total).clamp(0.0, 1.0);
  }

  OperationState copyWith({
    bool? running,
    String? message,
    int? done,
    int? total,
    int? step,
    int? stepTotal,
    String? stepLabel,
    String? activeKey,
  }) =>
      OperationState(
        running: running ?? this.running,
        message: message ?? this.message,
        done: done ?? this.done,
        total: total ?? this.total,
        step: step ?? this.step,
        stepTotal: stepTotal ?? this.stepTotal,
        stepLabel: stepLabel ?? this.stepLabel,
        activeKey: activeKey ?? this.activeKey,
      );
}

class AppState extends ChangeNotifier {
  List<HeroEntry> _heroes = [];
  bool _loading = true;
  String? _loadError;

  List<Favorite> _favorites = [];
  List<InjectedSkin> _manifest = [];
  List<History> _history = [];
  Set<String> _injectedCosmetics = {};

  final Map<CosmeticCategory, List<CosmeticItem>> _cosmetics = {};
  final Map<CosmeticCategory, bool> _cosmeticLoading = {};
  final Map<CosmeticCategory, String?> _cosmeticError = {};

  OperationState _operation = const OperationState();
  OperationState get operation => _operation;

  GameTarget? _game;
  AccessMethod _accessMethod = AccessMethod.root;
  bool _accessMethodSelected = false;
  String _rootState = 'unknown';
  String _shizukuState = 'unknown';
  bool _requestingRoot = false;
  bool _requestingShizuku = false;
  bool _switchingAccessMethod = false;
  bool _environmentRefreshPending = false;
  bool _disposed = false;
  String? _environmentError;
  int _environmentGeneration = 0;

  StreamSubscription<String>? _resumeSub;

  Completer<void>? _opLock;
  bool get _operationBusy => _operation.running || _opLock != null;

  List<HeroEntry> get heroes => _heroes;
  bool get loading => _loading;
  String? get loadError => _loadError;
  List<Favorite> get favorites => _favorites;
  int get restoreTargetCount => _restoreTargets().length;
  GameTarget? get game => _game;
  String get rootState => _rootState;
  bool get requestingRoot => _requestingRoot;
  String? get environmentError => _environmentError;
  AccessMethod get accessMethod => _accessMethod;
  String get accessMethodLabel => accessMethod.label;
  String get shizukuState => _shizukuState;
  bool get requestingShizuku => _requestingShizuku;
  bool get requestingAccess => requestingRoot || requestingShizuku;
  bool get switchingAccessMethod => _switchingAccessMethod;
  String get accessState =>
      accessMethod == AccessMethod.root ? rootState : shizukuState;

  String get accessStateLabel {
    if (switchingAccessMethod) return 'Switching access method';
    if (requestingAccess) return 'Waiting for authorization';
    if (accessMethod == AccessMethod.root) return rootStateLabel;
    return switch (shizukuState) {
      'granted' => 'Granted',
      'denied' => 'Denied',
      'permission_required' => 'Permission needed',
      'not_running' => 'Shizuku stopped',
      'unavailable' => 'Shizuku not installed',
      'unsupported' => 'Update Shizuku',
      'error' => 'Check failed',
      _ => 'Not checked',
    };
  }

  String get accessMessage {
    if (accessMethod == AccessMethod.root) return rootAccessMessage;
    return switch (shizukuState) {
      'granted' => 'Shizuku is running and authorized. Access is checked again '
          'for each operation. Keep Shizuku running while applying skins.',
      'denied' =>
        'Allow ${AppBrand.name} in Shizuku’s authorized applications, '
            'then request access again.',
      'permission_required' => 'Tap Request Shizuku access and approve the '
          'permission dialog.',
      'not_running' => 'Open Shizuku and start it, then return here and request '
          'access. Wireless-debugging startup must be repeated after a reboot.',
      'unavailable' =>
        'Install Shizuku, start it, then return here and request '
            'access. The Open Shizuku button opens its official download page '
            'when the app is not installed.',
      'unsupported' => 'Update Shizuku to version 13 or newer, start it, and '
          'request access again.',
      'error' => 'Shizuku could not be checked. Open Shizuku, confirm it is '
          'running, and try again.',
      _ => 'Start Shizuku, then tap Request Shizuku access. Root access is '
          'not requested in this mode.',
    };
  }

  String get rootStateLabel => _requestingRoot
      ? 'Waiting for authorization'
      : switch (_rootState) {
          'granted' => 'Granted',
          'denied' => 'Denied',
          'unavailable' => 'Root unavailable',
          'error' => 'Check failed',
          _ => 'Not checked',
        };

  String get rootAccessMessage => switch (_rootState) {
        'granted' => 'Root was granted at the last check. Each file operation '
            'checks access again and closes its shell when finished.',
        'denied' => 'Allow ${AppBrand.name} in your root manager, then tap '
            'Request root access again.',
        'unavailable' => 'A working root installation is required. Check that '
            'your root manager allows apps to use su, then try again.',
        'error' => 'Root access could not be checked. Check your root manager '
            'and try again.',
        _ =>
          'Tap Request root access and approve the request in your root manager.',
      };

  List<CosmeticItem> cosmetics(CosmeticCategory category) =>
      _cosmetics[category] ?? const [];

  bool isCosmeticLoading(CosmeticCategory category) =>
      _cosmeticLoading[category] ?? false;

  String? cosmeticError(CosmeticCategory category) => _cosmeticError[category];

  bool isCosmeticInjected(CosmeticCategory category, String title) =>
      _injectedCosmetics.contains(_cosmeticKey(category, title));

  bool get isReady =>
      _game != null &&
      accessState == 'granted' &&
      !requestingAccess &&
      !switchingAccessMethod;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    _loadFromPrefs(prefs);
    _notifyStateChanged();

    _loadHeroes();
    await refreshEnv();
    cleanupCache();

    if (!_disposed) {
      _resumeSub = EngineService.onResume.listen((_) => refreshEnv());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _environmentGeneration++;
    _resumeSub?.cancel();
    super.dispose();
  }

  void _loadFromPrefs(SharedPreferences prefs) {
    if (!_accessMethodSelected) {
      _accessMethod =
          AccessMethod.fromPreference(prefs.getString('access_method'));
    }

    _favorites = _decodeList(prefs.getString('favorites'))
        .map((e) => Favorite.fromJson(e))
        .toList();
    _manifest = _decodeList(prefs.getString('injected_manifest'))
        .map((e) => InjectedSkin.fromJson(e))
        .toList();
    _history = _decodeList(prefs.getString('history'))
        .map((e) => History.fromJson(e))
        .toList();
    _injectedCosmetics = _decodeList(prefs.getString('injected_cosmetics'))
        .map((e) => e['key'] as String? ?? '')
        .where((k) => k.isNotEmpty)
        .toSet();
  }

  List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  void _notifyStateChanged() {
    if (_disposed) return;
    notifyListeners();
    if (_environmentRefreshPending &&
        !requestingAccess &&
        !switchingAccessMethod &&
        !_operationBusy) {
      _environmentRefreshPending = false;
      unawaited(refreshEnv());
    }
  }

  void _setAccessState(AccessMethod method, String value) {
    if (method == AccessMethod.root) {
      _rootState = value;
    } else {
      _shizukuState = value;
    }
  }

  Future<(GameTarget?, String)> _environmentSnapshot(
      AccessMethod method) async {
    final game = await EngineService.findGame();
    final state = await EngineService.accessState(method);
    return (game, state);
  }

  Future<void> refreshEnv() async {
    if (_disposed) return;
    // Dialog/activity callbacks must not replace an in-flight authorization
    // result or change the target during a transaction. Refresh once idle.
    if (requestingAccess || switchingAccessMethod || _operationBusy) {
      _environmentRefreshPending = true;
      return;
    }
    _environmentRefreshPending = false;
    final generation = ++_environmentGeneration;
    final method = _accessMethod;
    try {
      final snapshot = await _environmentSnapshot(method);
      if (generation != _environmentGeneration ||
          _disposed ||
          requestingAccess ||
          switchingAccessMethod ||
          _operationBusy) {
        return;
      }
      _game = snapshot.$1;
      _setAccessState(method, snapshot.$2);
      _environmentError = null;
    } catch (e) {
      if (generation != _environmentGeneration ||
          _disposed ||
          requestingAccess ||
          switchingAccessMethod ||
          _operationBusy) {
        return;
      }
      _setAccessState(method, 'error');
      _environmentError = _msg(e);
    }
    _notifyStateChanged();
  }

  Future<void> setAccessMethod(AccessMethod method) async {
    if (_disposed ||
        requestingAccess ||
        switchingAccessMethod ||
        _operationBusy ||
        method == _accessMethod) {
      return;
    }
    final generation = ++_environmentGeneration;
    _switchingAccessMethod = true;
    _environmentError = null;
    _notifyStateChanged();
    var saved = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString('access_method', method.name)) {
        throw StateError('The access method could not be saved. Try again.');
      }
      saved = true;
      _accessMethod = method;
      _accessMethodSelected = true;
      final snapshot = await _environmentSnapshot(method);
      if (generation == _environmentGeneration && !_disposed) {
        _game = snapshot.$1;
        _setAccessState(method, snapshot.$2);
      }
    } catch (e) {
      if (saved) _setAccessState(method, 'error');
      _environmentError = _msg(e);
    } finally {
      _switchingAccessMethod = false;
      _environmentGeneration++;
      _notifyStateChanged();
    }
  }

  Future<void> requestAccess() => accessMethod == AccessMethod.root
      ? requestRootAccess()
      : requestShizukuAccess();

  Future<void> requestRootAccess() => _requestAccess(AccessMethod.root);

  Future<void> requestShizukuAccess() => _requestAccess(AccessMethod.shizuku);

  Future<void> _requestAccess(AccessMethod method) async {
    if (_disposed ||
        method != _accessMethod ||
        requestingAccess ||
        switchingAccessMethod ||
        _operationBusy) {
      return;
    }
    _environmentGeneration++;
    if (method == AccessMethod.root) {
      _requestingRoot = true;
    } else {
      _requestingShizuku = true;
    }
    _environmentError = null;
    _notifyStateChanged();
    try {
      final state = method == AccessMethod.root
          ? await EngineService.requestRootAccess()
          : await EngineService.requestShizukuAccess();
      _setAccessState(method, state);
      _game = await EngineService.findGame();
    } catch (e) {
      _setAccessState(method, 'error');
      _environmentError = _msg(e);
    } finally {
      _environmentGeneration++;
      _requestingRoot = false;
      _requestingShizuku = false;
      _notifyStateChanged();
    }
  }

  Future<bool> openShizuku() async {
    if (_disposed ||
        requestingAccess ||
        switchingAccessMethod ||
        _operationBusy) {
      return false;
    }
    try {
      final opened = await EngineService.openShizuku();
      if (!opened) {
        _environmentError = 'Shizuku could not be opened. Install or open it '
            'from your launcher, then return here.';
        _notifyStateChanged();
      }
      return opened;
    } catch (e) {
      _environmentError = _msg(e);
      _notifyStateChanged();
      return false;
    }
  }

  bool _checkReady() {
    if (isReady) return true;
    _operation = OperationState(
      message: _game == null
          ? 'Failed: Mobile Legends is not installed or could not be detected.'
          : 'Failed: grant ${accessMethod == AccessMethod.root ? 'root' : 'Shizuku'} '
              'access in Setup before continuing.',
    );
    _notifyStateChanged();
    return false;
  }

  Future<void> _refreshAccessAfterFailure() async {
    final generation = ++_environmentGeneration;
    try {
      final state = await EngineService.accessState(_accessMethod);
      if (generation == _environmentGeneration) {
        _setAccessState(_accessMethod, state);
      }
    } catch (_) {
      if (generation == _environmentGeneration) {
        _setAccessState(_accessMethod, 'error');
      }
    }
  }

  void dismissOperation() {
    if (!_operationBusy) {
      _operation = const OperationState();
      _notifyStateChanged();
    }
  }

  Future<void> _loadHeroes() async {
    _loading = true;
    _loadError = null;
    _notifyStateChanged();
    try {
      _heroes = await LuminaApi.fetchHeroes();
    } catch (e) {
      _loadError = e.toString();
    }
    _loading = false;
    _notifyStateChanged();
  }

  Future<void> reloadHeroes() => _loadHeroes();

  bool isFavorite(int heroId, String skinName) =>
      _favorites.any((f) => f.heroId == heroId && f.skinName == skinName);

  Future<void> addFavorite(
    HeroEntry hero,
    String skinName,
    String image,
    String sc,
  ) async {
    if (isFavorite(hero.heroInfo.id, skinName)) return;
    _favorites.removeWhere((f) => f.heroId == hero.heroInfo.id);
    _favorites.add(
      Favorite(
        heroName: hero.heroInfo.name,
        heroId: hero.heroInfo.id,
        skinName: skinName,
        skinImage: image,
        skinSc: sc,
      ),
    );
    _notifyStateChanged();
    await _saveFavorites();
  }

  Future<void> removeFavorite(int heroId, String skinName) async {
    _favorites.removeWhere((f) => f.heroId == heroId && f.skinName == skinName);
    _notifyStateChanged();
    await _saveFavorites();
  }

  Future<void> _saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'favorites',
      jsonEncode(_favorites.map((f) => f.toJson()).toList()),
    );
  }

  String _safeName(Favorite fav) => '${fav.heroName}-${fav.skinName}'
      .replaceAll(RegExp(r'[^A-Za-z0-9._\-]'), '_');

  Future<File> _cachedZip(Favorite fav) async {
    final cache = await EngineService.cacheDir();
    await cache.create(recursive: true);
    return File('${cache.path}/${_safeName(fav)}.zip');
  }

  Future<void> _deleteCachedZip(File zip) async {
    try {
      if (zip.existsSync()) await zip.delete();
    } catch (_) {}
  }

  Future<void> cleanupCache({int maxFiles = 50, int maxAgeDays = 7}) async {
    try {
      final cache = await EngineService.cacheDir();
      if (!await cache.exists()) return;
      final files = cache.listSync().whereType<File>().toList();
      final now = DateTime.now();
      for (final f in files) {
        try {
          final stat = f.statSync();
          final age = now.difference(stat.modified).inDays;
          if (age > maxAgeDays) {
            await f.delete();
            continue;
          }
        } catch (_) {}
      }
      final remaining = cache.listSync().whereType<File>().toList();
      if (remaining.length > maxFiles) {
        remaining.sort((a, b) {
          try {
            return a.statSync().modified.compareTo(b.statSync().modified);
          } catch (_) {
            return 0;
          }
        });
        for (var i = 0; i < remaining.length - maxFiles; i++) {
          try {
            await remaining[i].delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<void> _acquireOpLock() async {
    while (_opLock != null) {
      await _opLock!.future;
    }
    _environmentGeneration++;
    _opLock = Completer<void>();
  }

  void _releaseOpLock() {
    _environmentGeneration++;
    final c = _opLock;
    _opLock = null;
    c?.complete();
  }

  static const int _injectStepCount = 5;

  String _skinKey(Favorite fav) => '${fav.heroId}:${fav.skinName}';

  bool isActiveSkin(int heroId, String skinName) =>
      _manifest.any((m) => m.heroId == heroId && m.skinName == skinName);

  Future<String?> _injectFavorite(
    Favorite fav, {
    required int index,
    required int count,
  }) async {
    final key = _skinKey(fav);
    void report(int step, String label) {
      _operation = OperationState(
        running: true,
        message: 'Injecting ${fav.skinName}...',
        done: index,
        total: count,
        step: step,
        stepTotal: _injectStepCount,
        stepLabel: label,
        activeKey: key,
      );
      _notifyStateChanged();
    }

    report(0, 'Preparing');
    if (fav.skinSc.isEmpty) throw 'No download URL for ${fav.skinName}';
    final game = await EngineService.findGame();
    if (game == null) throw 'Mobile Legends is not installed';

    final zip = await _cachedZip(fav);
    final entries = <String>[];

    try {
      var zipEntries = zip.existsSync()
          ? await EngineService.listZipEntries(zip.path)
          : const <(String, int)>[];
      report(1, zipEntries.isEmpty ? 'Downloading skin' : 'Using cached skin');
      if (zipEntries.isEmpty) {
        await _deleteCachedZip(zip);
        final dl = await EngineService.downloadFile(fav.skinSc, zip.path);
        if (!dl.ok) {
          throw 'Download failed for ${fav.skinName}'
              '${dl.error != null ? ': ${dl.error}' : ''}';
        }
        if (!zip.existsSync() || zip.lengthSync() == 0) {
          throw 'Download produced empty file for ${fav.skinName}';
        }
        zipEntries = await EngineService.listZipEntries(zip.path);
      }

      report(2, 'Validating archive');
      if (zipEntries.isEmpty) {
        throw 'Downloaded file is not a valid zip for ${fav.skinName}';
      }
      entries.addAll(zipEntries.map((e) => e.$1));
      if (entries.any((path) => !isSafeAssetPath(path))) {
        throw 'Archive contains an unsafe asset path';
      }

      report(3, 'Extracting files');
      final uz = await EngineService.unzip(
        zip.path,
        game.assetsDir,
        accessMethod: _accessMethod,
      );
      if (!uz.ok) {
        throw 'Extraction failed for ${fav.skinName}'
            '${uz.error != null ? ': ${uz.error}' : ''}';
      }
    } catch (e) {
      // Native extraction owns rollback. Never turn archive names into privileged
      // deletion requests after an extraction failure or refused validation.
      await _deleteCachedZip(zip);
      rethrow;
    }

    report(4, 'Cleaning up old files');
    String? warning;
    var trackedFiles = entries;
    try {
      await _removeStaleFiles(game, fav.heroId, entries);
    } catch (e) {
      // The new files were installed successfully. Keep both sets in the
      // manifest so a later injection can retry cleanup without losing them.
      trackedFiles = {
        ...entries,
        ..._manifest
            .where((m) => m.heroId == fav.heroId)
            .expand((m) => m.files),
      }.toList();
      warning = 'Old-file cleanup failed: ${_msg(e)}. The new skin files were '
          'kept; re-inject after fixing access to retry cleanup.';
      await _refreshAccessAfterFailure();
    }
    await _recordInjected(
      InjectedSkin(
        heroName: fav.heroName,
        heroId: fav.heroId,
        skinName: fav.skinName,
        skinImage: fav.skinImage,
        skinSc: fav.skinSc,
        files: trackedFiles,
      ),
    );
    await _addHistory(fav);
    return warning;
  }

  Future<void> _removeStaleFiles(
    GameTarget game,
    int heroId,
    List<String> newFiles,
  ) async {
    final next = newFiles.toSet();
    final previous = _manifest
        .where((m) => m.heroId == heroId)
        .expand((m) => m.files)
        .toSet();
    final referencedByOtherHeroes = _manifest
        .where((m) => m.heroId != heroId)
        .expand((m) => m.files)
        .toSet();
    final stale = previous
        .where((p) => !next.contains(p) && !referencedByOtherHeroes.contains(p))
        .toList();
    if (stale.isEmpty) return;
    await _deleteAssetFiles(game, stale);
  }

  Future<void> _deleteAssetFiles(
    GameTarget game,
    Iterable<String> paths,
  ) async {
    final relativePaths = paths.toList();
    if (relativePaths.any((path) => !isSafeAssetPath(path))) {
      throw StateError('Stored manifest contains an unsafe asset path');
    }
    final list = relativePaths.map((p) => '${game.assetsDir}/$p').toList();
    if (list.isEmpty) return;
    if (!await EngineService.deleteFiles(list, accessMethod: _accessMethod)) {
      throw StateError('Native cleanup did not complete');
    }
  }

  void _finishSingle(String message) {
    _operation = OperationState(
      running: false,
      message: message,
      done: 1,
      total: 1,
      step: _injectStepCount,
      stepTotal: _injectStepCount,
      stepLabel: 'Done',
    );
  }

  Future<void> injectSkin(
    HeroEntry hero,
    String skinName,
    String image,
    String sc,
  ) async {
    if (_operationBusy || !_checkReady()) return;
    _operation = OperationState(
      running: true,
      message: 'Injecting $skinName...',
      total: 1,
      stepTotal: _injectStepCount,
    );
    _notifyStateChanged();
    try {
      await _acquireOpLock();
      try {
        final warning = await _injectFavorite(
          Favorite(
            heroName: hero.heroInfo.name,
            heroId: hero.heroInfo.id,
            skinName: skinName,
            skinImage: image,
            skinSc: sc,
          ),
          index: 0,
          count: 1,
        );
        _finishSingle(
          'Injected: $skinName${warning == null ? '' : '\nWarning: $warning'}',
        );
      } finally {
        _releaseOpLock();
      }
    } catch (e) {
      await _refreshAccessAfterFailure();
      _operation = OperationState(
        running: false,
        message: 'Failed: ${_msg(e)}',
      );
    }
    _notifyStateChanged();
  }

  Future<void> injectSkinToSkin(
    HeroEntry hero,
    String fromSkin,
    String toSkin,
    String sc,
  ) async {
    if (_operationBusy || !_checkReady()) return;
    final label = '$fromSkin → $toSkin';
    _operation = OperationState(
      running: true,
      message: 'Injecting $label...',
      total: 1,
      stepTotal: _injectStepCount,
    );
    _notifyStateChanged();
    try {
      await _acquireOpLock();
      try {
        final warning = await _injectFavorite(
          Favorite(
            heroName: hero.heroInfo.name,
            heroId: hero.heroInfo.id,
            skinName: label,
            skinImage: '',
            skinSc: sc,
          ),
          index: 0,
          count: 1,
        );
        _finishSingle(
          'Injected: $label${warning == null ? '' : '\nWarning: $warning'}',
        );
      } finally {
        _releaseOpLock();
      }
    } catch (e) {
      await _refreshAccessAfterFailure();
      _operation = OperationState(
        running: false,
        message: 'Failed: ${_msg(e)}',
      );
    }
    _notifyStateChanged();
  }

  Future<void> injectSkinFromFavorite(Favorite fav) async {
    if (_operationBusy || !_checkReady()) return;
    _operation = OperationState(
      running: true,
      message: 'Injecting ${fav.skinName}...',
      total: 1,
      stepTotal: _injectStepCount,
    );
    _notifyStateChanged();
    try {
      await _acquireOpLock();
      try {
        final warning = await _injectFavorite(fav, index: 0, count: 1);
        _finishSingle(
          'Injected: ${fav.skinName}${warning == null ? '' : '\nWarning: $warning'}',
        );
      } finally {
        _releaseOpLock();
      }
    } catch (e) {
      await _refreshAccessAfterFailure();
      _operation = OperationState(
        running: false,
        message: 'Failed: ${_msg(e)}',
      );
    }
    _notifyStateChanged();
  }

  Future<void> injectAllFavorites() async {
    if (_operationBusy || _favorites.isEmpty || !_checkReady()) return;
    final all = List<Favorite>.from(_favorites);
    final pending =
        all.where((f) => !isActiveSkin(f.heroId, f.skinName)).toList();
    final skipped = all.length - pending.length;

    if (pending.isEmpty) {
      _operation = OperationState(
        running: false,
        message: 'All ${all.length} favorites are already injected',
        done: all.length,
        total: all.length,
        step: _injectStepCount,
        stepTotal: _injectStepCount,
        stepLabel: 'Done',
      );
      _notifyStateChanged();
      return;
    }

    _operation = OperationState(
      running: true,
      message: 'Injecting favorites...',
      total: pending.length,
      stepTotal: _injectStepCount,
    );
    _notifyStateChanged();

    await _acquireOpLock();
    try {
      final failures = <String>[];
      final warnings = <String>[];
      for (var i = 0; i < pending.length; i++) {
        if (!isReady) {
          failures.addAll(
            pending.skip(i).map(
                  (fav) =>
                      '${fav.skinName}: $accessMethodLabel access is no longer available',
                ),
          );
          break;
        }
        final fav = pending[i];
        try {
          final warning = await _injectFavorite(
            fav,
            index: i,
            count: pending.length,
          );
          if (warning != null) warnings.add('${fav.skinName}: $warning');
        } catch (e) {
          await _refreshAccessAfterFailure();
          failures.add('${fav.skinName}: ${_msg(e)}');
        }
      }

      final ok = pending.length - failures.length;
      final maxShow = 8;
      final details = [...failures, ...warnings.map((w) => 'Warning: $w')];
      final shown = details.take(maxShow).join('\n');
      final extra = details.length > maxShow
          ? '\n...and ${details.length - maxShow} more'
          : '';
      _operation = OperationState(
        running: false,
        message: 'Injected $ok, skipped $skipped, failed ${failures.length}'
            '${details.isNotEmpty ? '\n$shown$extra' : ''}',
        done: ok,
        total: pending.length,
        step: _injectStepCount,
        stepTotal: _injectStepCount,
        stepLabel: 'Done',
      );
    } finally {
      _releaseOpLock();
    }
    _notifyStateChanged();
  }

  Future<void> advancedRestore() async {
    if (_operationBusy || !_checkReady()) return;
    final targets = _restoreTargets();
    if (targets.isEmpty) {
      _operation = const OperationState(
        running: false,
        message: 'No injected skins to restore',
      );
      _notifyStateChanged();
      return;
    }
    _operation = OperationState(
      running: true,
      message: accessMethod == AccessMethod.shizuku
          ? 'External repair and reapply running...'
          : 'Advanced restore running...',
      total: targets.length,
      stepTotal: _injectStepCount,
    );
    _notifyStateChanged();

    await _acquireOpLock();
    try {
      final game = await EngineService.findGame();
      if (game == null) throw StateError('Mobile Legends is not installed');
      await EngineService.clearRepairMarkers(
        game.assetsDir,
        game.dataDir,
        accessMethod: _accessMethod,
      );
      final failures = <String>[];
      final warnings = <String>[];
      for (var i = 0; i < targets.length; i++) {
        if (!isReady) {
          failures.addAll(
            targets.skip(i).map(
                  (fav) =>
                      '${fav.skinName}: $accessMethodLabel access is no longer available',
                ),
          );
          break;
        }
        try {
          final warning = await _injectFavorite(
            targets[i],
            index: i,
            count: targets.length,
          );
          if (warning != null) warnings.add('${targets[i].skinName}: $warning');
        } catch (e) {
          await _refreshAccessAfterFailure();
          failures.add('${targets[i].skinName}: ${_msg(e)}');
        }
      }
      final details = [...failures, ...warnings.map((w) => 'Warning: $w')];
      _operation = OperationState(
        running: false,
        message:
            '${accessMethod == AccessMethod.shizuku ? 'External repair and reapply' : 'Advanced restore'} completed: '
            '${targets.length - failures.length} ok, ${failures.length} failed'
            '${details.isEmpty ? '' : '\n${details.take(8).join('\n')}'}'
            '${details.length > 8 ? '\n...and ${details.length - 8} more' : ''}',
        done: targets.length - failures.length,
        total: targets.length,
        step: _injectStepCount,
        stepTotal: _injectStepCount,
        stepLabel: 'Done',
      );
    } catch (e) {
      await _refreshAccessAfterFailure();
      _operation = OperationState(message: 'Failed: ${_msg(e)}');
    } finally {
      _releaseOpLock();
    }
    _notifyStateChanged();
  }

  List<Favorite> _restoreTargets() {
    final byHero = <int, Favorite>{};
    for (final entry in _manifest) {
      final match = _favorites.where(
        (f) => f.heroId == entry.heroId && f.skinName == entry.skinName,
      );
      final fav = match.isNotEmpty
          ? match.first
          : Favorite(
              heroName: entry.heroName,
              heroId: entry.heroId,
              skinName: entry.skinName,
              skinImage: entry.skinImage,
              skinSc: entry.skinSc,
            );
      if (fav.skinSc.isEmpty) continue;
      byHero[entry.heroId] = fav;
    }
    if (byHero.isEmpty) {
      for (final fav in _favorites) {
        if (fav.skinSc.isEmpty) continue;
        byHero.putIfAbsent(fav.heroId, () => fav);
      }
    }
    return byHero.values.toList();
  }

  Future<void> _recordInjected(InjectedSkin injected) async {
    _manifest = _manifest.where((m) => m.heroId != injected.heroId).toList() +
        [injected];
    _notifyStateChanged();
    await _saveManifest();
  }

  Future<void> _saveManifest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'injected_manifest',
      jsonEncode(_manifest.map((m) => m.toJson()).toList()),
    );
  }

  List<History> get history => _history;

  Future<void> _addHistory(Favorite fav) async {
    _history = [
      History(
        heroName: fav.heroName,
        skinName: fav.skinName,
        timestamp: DateTime.now().millisecondsSinceEpoch,
      ),
      ..._history.where(
        (h) => !(h.heroName == fav.heroName && h.skinName == fav.skinName),
      ),
    ].take(200).toList();
    await _saveHistory();
  }

  Future<void> clearHistory() async {
    _history = [];
    _notifyStateChanged();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('history');
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'history',
      jsonEncode(_history.map((h) => h.toJson()).toList()),
    );
  }

  String _cosmeticKey(CosmeticCategory category, String title) =>
      '${category.id}|$title';

  Future<void> loadCosmetics(CosmeticCategory category) async {
    if (_cosmetics.containsKey(category)) return;
    await _fetchCosmeticsOf(category);
  }

  Future<void> reloadCosmetics(CosmeticCategory category) async {
    _cosmetics.remove(category);
    await _fetchCosmeticsOf(category);
  }

  Future<void> _fetchCosmeticsOf(CosmeticCategory category) async {
    if (_cosmeticLoading[category] ?? false) return;
    _cosmeticLoading[category] = true;
    _cosmeticError[category] = null;
    _notifyStateChanged();
    try {
      _cosmetics[category] = await _fetchFromApi(category);
    } catch (e) {
      _cosmeticError[category] = e.toString();
    }
    _cosmeticLoading[category] = false;
    _notifyStateChanged();
  }

  Future<List<CosmeticItem>> _fetchFromApi(CosmeticCategory category) =>
      switch (category) {
        CosmeticCategory.newlyAdded => LuminaApi.fetchNewlyAdded(),
        CosmeticCategory.emotes => LuminaApi.fetchEmotes(),
        CosmeticCategory.trails => LuminaApi.fetchTrails(),
        CosmeticCategory.recalls => LuminaApi.fetchRecalls(),
        CosmeticCategory.eliminations => LuminaApi.fetchEliminations(),
        CosmeticCategory.respawns => LuminaApi.fetchRespaws(),
      };

  String _sanitizeFileName(String name) =>
      name.replaceAll(RegExp(r'[^A-Za-z0-9._\-]'), '_');

  Future<void> _deleteFile(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } catch (_) {}
  }

  Future<void> injectCosmetic(
    CosmeticCategory category,
    CosmeticItem item,
  ) async {
    if (_operationBusy || !_checkReady()) return;
    if (item.sc.isEmpty) {
      _operation = OperationState(
        running: false,
        message: 'Failed: no download URL for ${item.title}',
      );
      _notifyStateChanged();
      return;
    }
    _operation = OperationState(
      running: true,
      message: 'Injecting ${item.title}...',
      total: 1,
    );
    _notifyStateChanged();
    try {
      await _acquireOpLock();
      try {
        final game = await EngineService.findGame();
        if (game == null) throw StateError('Mobile Legends is not installed');
        final cache = await EngineService.cacheDir();
        await cache.create(recursive: true);
        final zip = File(
          '${cache.path}/${category.id}_${_sanitizeFileName(item.title)}.zip',
        );
        if (!zip.existsSync() || zip.lengthSync() == 0) {
          final dl = await EngineService.downloadFile(item.sc, zip.path);
          if (!dl.ok) {
            await _deleteFile(zip);
            throw 'Download failed for ${item.title}'
                '${dl.error != null ? ': ${dl.error}' : ''}';
          }
          if (!zip.existsSync() || zip.lengthSync() == 0) {
            await _deleteFile(zip);
            throw 'Download produced empty file for ${item.title}';
          }
          try {
            final raf = await zip.open();
            final sig = await raf.read(4);
            await raf.close();
            if (!(sig.length == 4 && sig[0] == 0x50 && sig[1] == 0x4B)) {
              await _deleteFile(zip);
              throw 'Downloaded file is not a valid zip for ${item.title}';
            }
          } catch (e) {
            if (e.toString().contains('valid zip')) rethrow;
            await _deleteFile(zip);
            throw 'Invalid zip file for ${item.title}';
          }
        }
        final uz = await EngineService.unzip(
          zip.path,
          game.assetsDir,
          accessMethod: _accessMethod,
        );
        if (!uz.ok) {
          await _deleteFile(zip);
          throw 'Extraction failed for ${item.title}'
              '${uz.error != null ? ': ${uz.error}' : ''}';
        }
        _injectedCosmetics = {
          ..._injectedCosmetics,
          _cosmeticKey(category, item.title),
        };
        await _saveInjectedCosmetics();
        _operation = OperationState(
          running: false,
          message: 'Injected: ${item.title}',
          done: 1,
          total: 1,
        );
      } finally {
        _releaseOpLock();
      }
    } catch (e) {
      await _refreshAccessAfterFailure();
      _operation = OperationState(
        running: false,
        message: 'Failed: ${_msg(e)}',
      );
    }
    _notifyStateChanged();
  }

  Future<void> restoreCosmetic(
    CosmeticCategory category,
    CosmeticItem item,
  ) async {
    if (_operationBusy || requestingAccess || switchingAccessMethod) return;
    final key = _cosmeticKey(category, item.title);
    if (!_injectedCosmetics.contains(key)) return;
    // Reserve the same operation slot before the asynchronous preferences write.
    // A late local-status receipt must never clear a native operation's busy flag.
    _operation = const OperationState(
      running: true,
      message: 'Removing injection mark...',
    );
    _notifyStateChanged();
    await _acquireOpLock();
    final previous = _injectedCosmetics;
    try {
      _injectedCosmetics = {...previous}..remove(key);
      await _saveInjectedCosmetics();
      _operation = OperationState(
        message: 'Removed injected mark: ${item.title}',
      );
    } catch (e) {
      _injectedCosmetics = previous;
      _operation = OperationState(message: 'Failed: ${_msg(e)}');
    } finally {
      _releaseOpLock();
    }
    _notifyStateChanged();
  }

  Future<void> _saveInjectedCosmetics() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      'injected_cosmetics',
      jsonEncode(_injectedCosmetics.map((k) => {'key': k}).toList()),
    )) {
      throw StateError('Cosmetic status could not be saved. Try again.');
    }
  }

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');
}
