import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sykepticals_injector/services/catalog_cache.dart';
import 'package:sykepticals_injector/services/pack_store.dart';

void main() {
  late Directory dir;
  List<String> decode(String text) =>
      (jsonDecode(text) as List).cast<String>();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('offline_catalog_test_');
  });
  tearDown(() async => dir.delete(recursive: true));

  test('a fresh cache instance reads a persistent saved catalog', () async {
    final first = CatalogCache(directory: () async => dir);
    expect(await first.store('heroes', '["Argus"]', decode), isTrue);
    final second = CatalogCache(directory: () async => dir);
    expect(await second.read('heroes', decode), ['Argus']);
    expect(await second.read('recall', decode), isNull);
  });

  test('an invalid replacement preserves the last valid snapshot', () async {
    final cache = CatalogCache(directory: () async => dir);
    expect(await cache.store('heroes', '["Argus"]', decode), isTrue);
    await expectLater(cache.store('heroes', '{', decode),
        throwsFormatException);
    expect(await cache.read('heroes', decode), ['Argus']);
  });

  test('corrupt files are treated as misses', () async {
    await File('${dir.path}/heroes.json').writeAsString('not json');
    expect(await CatalogCache(directory: () async => dir)
        .read('heroes', decode), isNull);
  });

  test('identical URLs share a key; a changed URL has a different key', () {
    const a = 'https://example.invalid/a.zip';
    const b = 'https://example.invalid/b.zip';
    expect(PackStore.keyFor(a), hasLength(64));
    expect(PackStore.keyFor(a), PackStore.keyFor(a));
    expect(PackStore.keyFor(a), isNot(PackStore.keyFor(b)));
  });
}
