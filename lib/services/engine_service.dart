import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

class DownloadResult {
  final bool ok;
  final String? error;

  const DownloadResult({required this.ok, this.error});
}

class EngineService {
  EngineService._();

  static const _channel = MethodChannel('com.sykepticals.injector/engine');
  static const _lifecycleChannel =
      EventChannel('com.sykepticals.injector/lifecycle');

  static Stream<String> get onResume =>
      _lifecycleChannel.receiveBroadcastStream().map((e) => e as String);

  static Future<GameTarget?> findGame() async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'findGame',
    );
    return result == null ? null : GameTarget.fromMap(result);
  }

  /// Reads the native cached result. This never opens a shell or prompts for root.
  static Future<String> rootState() async {
    return await _channel.invokeMethod<String>('rootState') ?? 'unknown';
  }

  /// Called only from an explicit user action; completes after authorization.
  static Future<String> requestRootAccess() async {
    return await _channel.invokeMethod<String>('requestRootAccess') ?? 'error';
  }

  /// Checks binder availability and the existing grant without starting a
  /// service, opening a shell, or displaying a permission dialog.
  static Future<String> shizukuState() async {
    return await _channel.invokeMethod<String>('shizukuState') ?? 'error';
  }

  static Future<String> requestShizukuAccess() async {
    return await _channel.invokeMethod<String>('requestShizukuAccess') ??
        'error';
  }

  static Future<bool> openShizuku() async =>
      await _channel.invokeMethod<bool>('openShizuku') ?? false;

  static Future<String> accessState(AccessMethod method) =>
      method == AccessMethod.root ? rootState() : shizukuState();

  static Future<DownloadResult> downloadFile(String url, String path) async {
    try {
      final result = await _channel.invokeMethod<bool>('downloadFile', {
        'url': url,
        'path': path,
      });
      if (result == true) {
        return const DownloadResult(ok: true);
      }
      return const DownloadResult(
        ok: false,
        error: 'Native download returned false',
      );
    } on PlatformException catch (e) {
      return DownloadResult(ok: false, error: e.message);
    } catch (e) {
      return DownloadResult(ok: false, error: e.toString());
    }
  }

  static Future<DownloadResult> unzip(
    String source,
    String target, {
    AccessMethod accessMethod = AccessMethod.root,
  }) async {
    try {
      // Native code owns operation completion and rollback. A Dart timeout
      // would leave native writes running while the UI starts another operation.
      final result = await _channel.invokeMethod<bool>('unzip', {
        'source': source,
        'target': target,
        'accessMethod': accessMethod.name,
      });
      if (result == true) {
        return const DownloadResult(ok: true);
      }
      return const DownloadResult(
        ok: false,
        error: 'Native unzip returned false',
      );
    } on PlatformException catch (e) {
      return DownloadResult(ok: false, error: e.message);
    } catch (e) {
      return DownloadResult(ok: false, error: e.toString());
    }
  }

  static Future<bool> deleteFiles(
    List<String> paths, {
    AccessMethod accessMethod = AccessMethod.root,
  }) async {
    if (paths.isEmpty) return true;
    final result = await _channel.invokeMethod<bool>('deleteFiles', {
      'paths': paths,
      'accessMethod': accessMethod.name,
    });
    return result ?? false;
  }

  static Future<List<(String, int)>> listZipEntries(String path) async {
    final result = await _channel.invokeMethod<List<dynamic>>(
      'listZipEntries',
      {'path': path},
    );
    return (result ?? const []).map((e) {
      final pair = e as List<dynamic>;
      return (pair[0] as String, (pair[1] as num).toInt());
    }).toList();
  }

  static Future<void> clearRepairMarkers(
    String assetsDir,
    String dataDir, {
    AccessMethod accessMethod = AccessMethod.root,
  }) async {
    await _channel.invokeMethod<void>('clearRepairMarkers', {
      'assetsDir': assetsDir,
      'dataDir': dataDir,
      'accessMethod': accessMethod.name,
    });
  }

  static Future<Directory> cacheDir() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/skin_cache');
  }
}
