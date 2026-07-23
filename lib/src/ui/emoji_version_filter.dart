/// 구형 기기에서 □(두부)로 보이는 이모지를 어떻게 거를지 정하는 전략.
///
/// [EmojiPickerI18n.versionFilter]에 넘긴다. "무엇을 하고 싶은가"(자동/안 함/값 지정)만
/// 고르면 되고, 실제 판정 방식(글자 폭 측정 등)은 라이브러리 내부가 알아서 한다.
///
/// - [EmojiVersionFilter.auto] — 이 기기가 못 그리는 이모지를 자동으로 거른다(기본값).
///   폭 측정이라 동기라서 첫 화면부터 걸러진 상태로 뜬다.
/// - [EmojiVersionFilter.none] — 거르지 않고 전부 표시.
/// - [EmojiVersionFilter.fixed] — 감지 없이 지정한 버전으로 거른다. 타깃 기기가
///   확실하거나, 미리 알아낸 값을 재사용할 때.
sealed class EmojiVersionFilter {
  const EmojiVersionFilter();

  /// 이 기기가 실제로 그릴 수 있는 이모지만 남기도록 자동 판정한다.
  const factory EmojiVersionFilter.auto() = EmojiVersionFilterAuto;

  /// 아무것도 거르지 않는다.
  const factory EmojiVersionFilter.none() = EmojiVersionFilterNone;

  /// 감지 없이 [maxVersion] 이하만 남긴다.
  const factory EmojiVersionFilter.fixed(double maxVersion) =
      EmojiVersionFilterFixed;
}

/// [EmojiVersionFilter.auto]의 실체.
final class EmojiVersionFilterAuto extends EmojiVersionFilter {
  const EmojiVersionFilterAuto();
}

/// [EmojiVersionFilter.none]의 실체.
final class EmojiVersionFilterNone extends EmojiVersionFilter {
  const EmojiVersionFilterNone();
}

/// [EmojiVersionFilter.fixed]의 실체.
final class EmojiVersionFilterFixed extends EmojiVersionFilter {
  const EmojiVersionFilterFixed(this.maxVersion);

  /// 이 버전 이하 이모지만 남긴다.
  final double maxVersion;
}

/// [EmojiVersionFilter.auto] 감지 결과를 앱에 알려주는 콜백에 전달되는 값.
///
/// 라이브러리가 화면에 개입하지는 않으므로(안내 문구 등은 앱 몫), 로깅·분석용으로
/// 결과만 넘긴다.
enum EmojiDetectionOutcome {
  /// 기기가 못 그리는 이모지를 걸러냈다.
  filtered,

  /// 폭으로 □와 정상을 구분하지 못해(판정 불가) 전부 표시했다.
  inconclusive,
}
