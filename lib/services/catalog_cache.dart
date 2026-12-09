import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Last known-good catalogs, stored in app-private persistent files.
/// No expiry or background refresh. Failed reads/writes cannot prevent online use.
class CatalogCache {
  CatalogCache({Future<Directory> Function()? directory})
      : _directory = directory ?? _defaultDirectory;

  final Future<Directory> Function() _directory;
  static const maxBytes = 32 * 1024 * 1024;

  static Future<Directory> _defaultDirectory() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/catalog_cache');
  }

  Future<File> _file(String key) async {
    if (!RegExp(r'^[a-z0-9-]+$').hasMatch(key)) {
      throw ArgumentError('Invalid catalog key');
    }
    final dir = await _directory();
    return File('${dir.path}/$key.json');
  }

  Future<List<T>?> read<T>(
      String key, List<T> Function(String) decode) async {
    try {
      final file = await _file(key);
      if (!await file.exists()) return null;
      final size = await file.length();
      if (size <= 0 || size > maxBytes) return null;
      return decode(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  /// Validate before replacing an older snapshot. Rename a flushed temporary
  /// file in the same directory; a failed write leaves the previous copy intact.
  Future<bool> store<T>(
      String key, String data, List<T> Function(String) decode) async {
    decode(data);
    final bytes = utf8.encode(data);
    if (bytes.isEmpty || bytes.length > maxBytes) return false;
    Directory? work;
    try {
      final file = await _file(key);
      await file.parent.create(recursive: true);
      work = await file.parent.createTemp('.write-');
      final temp = File('${work.path}/catalog.json');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
      return true;
    } catch (_) {
      return false;
    } finally {
      try {
        if (work != null) await work.delete(recursive: true);
      } catch (_) {}
    }
  }
}
