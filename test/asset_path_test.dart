import 'package:flutter_test/flutter_test.dart';
import 'package:sykepticals_injector/services/asset_path.dart';

void main() {
  test('accepts regular relative asset names', () {
    expect(isSafeAssetPath('Art/android/hero_skin.unity3d'), isTrue);
    expect(isSafeAssetPath("Art/android/hero's skin-v2.unity3d"), isTrue);
  });

  test(
    'rejects traversal, absolute, directory and ambiguous manifest paths',
    () {
      for (final path in [
        '',
        '/',
        '/data/user/0/other/file',
        '../config.ini',
        'Art/../../config.ini',
        'Art/./file',
        'Art//file',
        'Art/android/',
        r'Art\..\file',
        'C:/file',
        'Art/line\nbreak',
        'Art/null\x00byte',
        'Art/delete\x7f',
      ]) {
        expect(
          isSafeAssetPath(path),
          isFalse,
          reason: 'Accepted unsafe path: $path',
        );
      }
    },
  );
}
