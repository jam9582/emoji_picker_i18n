import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 검색 엔진은 화면 없이도 동작해야 한다 (서버·CLI·순수 Dart 테스트·웹).
/// 이 성질은 한 줄만 잘못 import 해도 조용히 깨지므로 소스를 직접 검사한다.
///
/// 기기 지원 버전 감지(detectMaxEmojiVersion)는 이모지를 실제로 그려봐야 해서
/// dart:ui가 필요하다. 그래서 감지를 엔진에 넣지 않고 support/ 아래 별도
/// 파일로 격리했다 — 이 테스트가 그 경계를 지킨다.
void main() {
  const pureFiles = [
    'lib/src/emoji.dart',
    'lib/src/search/emoji_search.dart',
    'lib/src/search/hangul.dart',
    'lib/src/search/kana.dart',
    'lib/src/search/normalize.dart',
  ];

  test('검색 엔진은 Flutter·dart:ui에 의존하지 않는다', () {
    for (final path in pureFiles) {
      final source = File(path).readAsStringSync();
      final imports = source
          .split('\n')
          .where((line) => line.trimLeft().startsWith('import '));

      for (final line in imports) {
        expect(
          line.contains('package:flutter') || line.contains('dart:ui'),
          isFalse,
          reason:
              '$path 가 순수 Dart가 아니게 됐다: $line\n'
              'Flutter가 필요한 코드는 lib/src/support/ 아래 별도 파일로 둘 것',
        );
      }
    }
  });

  test('감지 편의 함수는 엔진이 아니라 support에 격리돼 있다', () {
    final engine = File('lib/src/search/emoji_search.dart').readAsStringSync();
    expect(
      engine.contains('detectMaxEmojiVersion'),
      isFalse,
      reason: '감지를 엔진에 넣으면 엔진이 렌더링에 종속된다',
    );
    expect(
      File('lib/src/support/emoji_search_detection.dart').existsSync(),
      isTrue,
    );
  });

  test('폭 감지도 support에 격리돼 있고 엔진은 그걸 모른다', () {
    // 폭 측정(TextPainter)은 Flutter 의존이라 support/에 있어야 한다
    expect(
      File('lib/src/support/emoji_render_detect.dart').existsSync(),
      isTrue,
    );
    final engine = File('lib/src/search/emoji_search.dart').readAsStringSync();
    expect(
      engine.contains('emoji_render_detect'),
      isFalse,
      reason: '엔진이 폭 감지를 import하면 순수성이 깨진다 (방향은 감지→엔진뿐)',
    );
  });
}
