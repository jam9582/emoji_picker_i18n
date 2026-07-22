import '../search/emoji_search.dart';
import 'emoji_version_detect.dart';

/// 이 기기가 그릴 수 있는 이모지만 담은 [EmojiSearch]를 한 번에 만든다.
///
/// [detectMaxEmojiVersion]으로 기기 지원 버전을 알아낸 뒤 그 값을
/// [EmojiSearch.maxEmojiVersion]에 넣어 생성하는, 두 단계를 합친 편의 함수다.
/// 구형 기기에서 □(두부)로 보이는 이모지가 목록에서 사라진다.
///
/// ```dart
/// final search = await emojiSearchForDevice(
///   common: kEmojiCommon,
///   locales: [kEmojiLocaleEn, kEmojiLocaleKo],
/// );
/// ```
///
/// 감지에 실패하면 필터 없이(전부 표시) 생성된다 — 멀쩡한 이모지를 실수로
/// 숨기는 것보다 □ 몇 개가 낫다는 판단.
///
/// **앱당 한 번만 호출하고 결과를 재사용할 것.** 호출할 때마다 감지와 색인
/// 구축이 다시 일어난다. 감지 결과는 기기에서 잘 변하지 않으므로, 한 번 얻은
/// [EmojiSearch.maxEmojiVersion]을 저장해뒀다가 다음 실행에서
/// [cachedMaxVersion]으로 넘기면 감지를 건너뛴다.
///
/// 이 함수는 화면 렌더링(`dart:ui`)에 의존하므로 별도 파일에 두었다.
/// [EmojiSearch] 자체는 Flutter에 의존하지 않는 순수 Dart라 서버·CLI·순수
/// Dart 테스트에서도 쓸 수 있고, 이 파일을 import 하지 않으면 그 성질이 유지된다.
Future<EmojiSearch> emojiSearchForDevice({
  required List<String> common,
  required List<List<String>> locales,
  double? cachedMaxVersion,
}) async {
  final maxVersion = cachedMaxVersion ?? await detectMaxEmojiVersion();
  return EmojiSearch(
    common: common,
    locales: locales,
    maxEmojiVersion: maxVersion,
  );
}
