import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import '../services/aes_crypto.dart';
import '../services/catalog_cache.dart';

class LuminaApi {
  LuminaApi._();

  static const _base = 'https://luminadata-v2.pages.dev';

  static const _heroes = '/heroes-bytes.txt';
  static const _newlyAdded = '/newly-added-skin-bytes.txt';
  static const _emote = '/emote-bytes.txt';
  static const _trail = '/trail-bytes.txt';
  static const _recall = '/recall-bytes.txt';
  static const _elimination = '/elimination-bytes.txt';
  static const _respawn = '/respawn-bytes.txt';

  static final _client = http.Client();
  static final _cache = CatalogCache();
  static const _timeout = Duration(seconds: 30);
  static const _maxRetries = 2;
  static const _retryDelay = Duration(seconds: 2);

  static Future<String> _fetchDecrypted(String endpoint) async {
    for (var attempt = 1; attempt <= _maxRetries; attempt++) {
      try {
        final response = await _client
            .get(Uri.parse('$_base$endpoint'))
            .timeout(_timeout);
        if (response.statusCode != 200) {
          throw http.ClientException(
              'HTTP ${response.statusCode} for $endpoint');
        }
        final decrypted = AesCrypto.decryptBase64(response.body);
        if (decrypted == null) {
          throw FormatException(
              'Failed to decrypt payload for $endpoint');
        }
        return decrypted;
      } catch (e) {
        if (attempt == _maxRetries) rethrow;
        await Future<void>.delayed(_retryDelay * attempt);
      }
    }
    throw StateError('unreachable');
  }

  static List<HeroEntry> _decodeHeroes(String data) =>
      (jsonDecode(data) as List)
          .map((e) => HeroEntry.fromJson(e as Map<String, dynamic>))
          .toList();

  static List<CosmeticItem> _decodeCosmetics(String data) =>
      (jsonDecode(data) as List)
          .map((e) => CosmeticItem.fromJson(e as Map<String, dynamic>))
          .toList();

  static String _key(String endpoint) =>
      endpoint.substring(1, endpoint.length - '-bytes.txt'.length);

  static Future<List<HeroEntry>?> readCachedHeroes() async {
    final saved = await _cache.read(_key(_heroes), _decodeHeroes);
    return saved == null || saved.isEmpty ? null : saved;
  }

  static Future<List<HeroEntry>> fetchHeroes() async {
    final data = await _fetchDecrypted(_heroes);
    final heroes = _decodeHeroes(data);
    // An unexpected empty response must not replace a populated catalog.
    if (heroes.isNotEmpty) {
      await _cache.store(_key(_heroes), data, _decodeHeroes);
    }
    return heroes;
  }

  static String _cosmeticEndpoint(CosmeticCategory category) =>
      switch (category) {
        CosmeticCategory.newlyAdded => _newlyAdded,
        CosmeticCategory.emotes => _emote,
        CosmeticCategory.trails => _trail,
        CosmeticCategory.recalls => _recall,
        CosmeticCategory.eliminations => _elimination,
        CosmeticCategory.respawns => _respawn,
      };

  static Future<List<CosmeticItem>?> readCachedCosmetics(
          CosmeticCategory category) =>
      _cache.read(_key(_cosmeticEndpoint(category)), _decodeCosmetics);

  static Future<List<CosmeticItem>> fetchNewlyAdded() =>
      _fetchCosmetic(_newlyAdded);
  static Future<List<CosmeticItem>> fetchEmotes() => _fetchCosmetic(_emote);
  static Future<List<CosmeticItem>> fetchTrails() => _fetchCosmetic(_trail);
  static Future<List<CosmeticItem>> fetchRecalls() => _fetchCosmetic(_recall);
  static Future<List<CosmeticItem>> fetchEliminations() =>
      _fetchCosmetic(_elimination);
  static Future<List<CosmeticItem>> fetchRespaws() => _fetchCosmetic(_respawn);

  static Future<List<CosmeticItem>> _fetchCosmetic(String endpoint) async {
    final data = await _fetchDecrypted(endpoint);
    final items = _decodeCosmetics(data);
    await _cache.store(_key(endpoint), data, _decodeCosmetics);
    return items;
  }

}
