import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';

import 'asset_path.dart';
import 'engine_service.dart';

class PreparedPack {
  const PreparedPack(this.file, this.entries);
  final File file;
  final List<(String, int)> entries;
}

/// Packs are keyed by their exact HTTPS URL, not the displayed skin name.
/// This avoids collisions and keeps a changed download URL from silently
/// resolving to an old archive. Native code independently validates ZIPs.
abstract final class PackStore {
  static String keyFor(String url) {
    final digest = SHA256Digest().process(Uint8List.fromList(utf8.encode(url)));
    return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Future<File> fileFor(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException('An HTTPS pack URL is required');
    }
    final dir = await EngineService.cacheDir();
    await dir.create(recursive: true);
    return File('${dir.path}/${keyFor(url)}.zip');
  }

  static Future<List<(String, int)>> _validate(File file) async {
    final entries = await EngineService.listZipEntries(file.path);
    if (entries.isEmpty) {
      throw const FormatException('Downloaded file is not a valid zip');
    }
    if (entries.any((entry) => !isSafeAssetPath(entry.$1))) {
      throw const FormatException('Archive contains an unsafe asset path');
    }
    return entries;
  }

  static Future<PreparedPack> prepare(
    String url, {
    void Function(String)? onStatus,
  }) async {
    final file = await fileFor(url);
    if (await file.exists()) {
      onStatus?.call('Checking saved pack');
      try {
        return PreparedPack(file, await _validate(file));
      } catch (_) {
        // Native download can replace the invalid archive only after a
        // successful new download. Do not destroy a saved file on a network
        // or transient validation error.
      }
    }
    onStatus?.call('Downloading skin pack');
    final result = await EngineService.downloadFile(url, file.path);
    if (!result.ok) {
      throw StateError('Pack is not available offline. Connect to the download '
          'server once to save it. ${result.error ?? "Download failed"}');
    }
    return PreparedPack(file, await _validate(file));
  }

  /// Explicit user action; only removes our own named, non-symlink archives
  /// and incomplete downloads, never game assets or recovery data.
  static Future<int> clear() async {
    final dir = await EngineService.cacheDir();
    if (!await dir.exists()) return 0;
    final pattern = RegExp(r'^[a-f0-9]{64}\.zip(?:\.tmp)?$');
    var removed = 0;
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File &&
          pattern.hasMatch(entity.uri.pathSegments.last)) {
        await entity.delete();
        removed++;
      }
    }
    return removed;
  }
}
