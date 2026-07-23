import 'package:flutter/widgets.dart';

import '../emoji.dart';
import '../search/emoji_search.dart';

/// 이 기기가 실제로 그릴 수 있는 이모지를 **글자 폭 측정으로** 판정한 결과.
///
/// [detectEmojiRenderSupport]가 만든다. 픽셀을 읽는 [detectMaxEmojiVersion]과 달리
/// `TextPainter.layout`만 쓰므로 **동기**다 — 피커 첫 프레임 전에 끝낼 수 있어
/// □가 잠깐 보였다 사라지는 깜빡임이 없다.
///
/// 원리(자세히는 docs/research_version_filter_strategies.md):
/// 못 그리는 이모지는 폭이 튄다. □(두부)는 이 기기의 □ 폭과 같고, 못 그리는 ZWJ
/// 조합은 구성요소로 쪼개져 정상보다 훨씬 넓다. 국기처럼 정상 폭으로 대체되는 것은
/// 폭으로 못 잡으므로, 폭 결과에서 **기기 지원 버전을 역산**해 보조로 거른다.
@immutable
class EmojiRenderSupport {
  const EmojiRenderSupport._({
    required this.inferredMaxVersion,
    required this.conclusive,
    required Set<String> unrenderable,
  }) : _unrenderable = unrenderable;

  /// 실기기 없이 [filter] 로직(국기 버전 보조·피부색 정리)을 검증하기 위한 생성자.
  /// 폭 측정 대신 미지원 문자 집합과 역산 버전을 직접 주입한다.
  @visibleForTesting
  const EmojiRenderSupport.forTest({
    Set<String> unrenderable = const <String>{},
    this.inferredMaxVersion,
  }) : _unrenderable = unrenderable,
       conclusive = true;

  /// 폭 결과에서 역산한 기기 지원 이모지 버전. 판정 불가 시 null.
  /// 국기처럼 폭으로 못 거르는 "정상 폭인데 이 버전보다 최신"을 걸러내는 데 쓴다.
  final double? inferredMaxVersion;

  /// 폭으로 □와 정상을 구분할 수 있었는가. false면(예: 못 그리는 글자를
  /// 정상 폭으로 대체하는 플랫폼) 아무것도 숨기지 않는다 — 불변식: 애매하면 안 숨김.
  final bool conclusive;

  /// 폭 판정상 이 기기가 못 그리는 이모지·변형 문자열(원본 그대로).
  final Set<String> _unrenderable;

  /// 아무것도 걸러지지 않는 지원 결과 (판정 불가·전체 지원 기기용).
  static const EmojiRenderSupport all = EmojiRenderSupport._(
    inferredMaxVersion: null,
    conclusive: false,
    unrenderable: <String>{},
  );

  /// 이 이모지를 피커에 남길지 판정한다.
  /// 못 그리면(폭 판정 또는 역산 버전 초과) 제거하고, 그릴 수 있으면 못 그리는
  /// 피부색 변형만 정리한 사본을 돌려준다. [EmojiSearch.withFilter]에 넘긴다.
  Emoji? filter(Emoji e) {
    if (_unrenderable.contains(e.char)) return null;
    final max = inferredMaxVersion;
    if (max != null && e.version > max) return null; // 정상 폭 국기 등
    if (e.skins.isEmpty) return e;

    // 못 그리는 피부색 변형만 걸러낸다
    final skins = <String>[];
    final versions = <double>[];
    for (var i = 0; i < e.skins.length; i++) {
      if (!_unrenderable.contains(e.skins[i])) {
        skins.add(e.skins[i]);
        versions.add(e.skinVersions[i]);
      }
    }
    if (skins.length == e.skins.length) return e;
    return Emoji(
      char: e.char,
      group: e.group,
      version: e.version,
      skins: skins,
      skinVersions: versions,
      label: e.label,
      tags: e.tags,
    );
  }
}

/// 기기별로 감지 결과를 1회만 구하도록 [EmojiSearch]에 붙여 캐시한다.
/// 감지 결과는 앱 실행 중 불변이므로(폰트가 안 바뀜) 재측정할 이유가 없다.
/// 디스크에는 저장하지 않는다 — OS 업데이트로 지원 범위가 늘 수 있어서다.
final _cache = Expando<EmojiRenderSupport>('emojiRenderSupport');

/// 폰트에 확실히 없는 코드포인트 — 반드시 □로 그려지므로 이 기기의 □ 폭 기준이 된다.
const _tofuSample = '\u{F0000}';

/// 감지 기준 글자 크기. 크게 잡을수록 □와 정상의 폭 간격이 넓어 안전하다
/// (docs 3.5절 B). 표시 크기와 무관 — 판정 전용.
const _referenceSize = 48.0;

/// [search]가 담은 이모지들 중 이 기기가 못 그리는 것을 **동기로** 판정한다.
///
/// 결과는 [search]에 캐시되어 두 번째 호출부터는 재측정 없이 즉시 반환한다.
/// 앱 시작 시 미리 불러 첫 피커 표시의 측정 비용(수십 ms)을 옮기고 싶으면
/// 이 함수를 그때 호출하면 된다.
EmojiRenderSupport detectEmojiRenderSupport(EmojiSearch search) {
  final cached = _cache[search];
  if (cached != null) return cached;
  final result = _detect(search.emojis);
  _cache[search] = result;
  return result;
}

/// [search]에 기기 렌더 지원 필터를 적용한 새 엔진을 만든다 (동기).
/// 원본은 필터되지 않은 채 남는다.
EmojiSearch emojiSearchForThisDevice(EmojiSearch search) {
  final support = detectEmojiRenderSupport(search);
  if (support.conclusive == false && support.inferredMaxVersion == null) {
    return search; // 판정 불가·전체 지원 → 그대로
  }
  return search.withFilter(support.filter);
}

double _measure(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontSize: _referenceSize),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

/// □ 폭과 일치로 볼 허용 오차. 폭은 □일 때 정확히 한 값으로 수렴하고 정상
/// 이모지와는 최소 수 픽셀 벌어지므로, 반올림 잡음만 흡수하면 된다.
const _tofuTolerance = 1.0;

/// 정상 폭의 이 배를 넘으면 구성요소로 쪼개진(못 그리는) 조합으로 본다.
const _splitFactor = 1.4;

EmojiRenderSupport _detect(List<Emoji> emojis) {
  if (emojis.isEmpty) return EmojiRenderSupport.all;

  final tofuWidth = _measure(_tofuSample);

  // 정상 폭 = 최빈값. 대다수 이모지가 같은 폭(1em 근처)으로 그려진다.
  final histogram = <double, int>{};
  for (final e in emojis) {
    final w = _measure(e.char);
    histogram[w] = (histogram[w] ?? 0) + 1;
  }
  var normalWidth = 0.0;
  var best = -1;
  histogram.forEach((w, count) {
    if (count > best) {
      best = count;
      normalWidth = w;
    }
  });

  // □ 폭이 정상 폭과 구분되지 않으면(못 그리는 글자를 정상 폭으로 대체하는
  // 플랫폼 등) 폭으로는 판정 불가 → 아무것도 숨기지 않는다.
  if ((tofuWidth - normalWidth).abs() < 2.0) return EmojiRenderSupport.all;

  final splitWidth = normalWidth * _splitFactor;
  bool unrenderable(String char) {
    final w = _measure(char);
    return (w - tofuWidth).abs() < _tofuTolerance || w > splitWidth;
  }

  // 국기(지역 표시 문자 2개)는 못 그려도 정상 폭으로 대체되어 폭 판정을
  // 빠져나간다. 버전 역산·오탐 방지에서 제외해야 하므로 미리 식별한다.
  final unrenderableChars = <String>{};
  double? maxRenderableNonFlagVersion;
  for (final e in emojis) {
    final bad = unrenderable(e.char);
    if (bad) unrenderableChars.add(e.char);
    for (var i = 0; i < e.skins.length; i++) {
      if (unrenderable(e.skins[i])) unrenderableChars.add(e.skins[i]);
    }
    if (!bad && !_isFlag(e.char)) {
      final v = e.version;
      if (maxRenderableNonFlagVersion == null ||
          v > maxRenderableNonFlagVersion) {
        maxRenderableNonFlagVersion = v;
      }
    }
  }

  return EmojiRenderSupport._(
    inferredMaxVersion: maxRenderableNonFlagVersion,
    conclusive: true,
    unrenderable: unrenderableChars,
  );
}

/// 국기 여부: 지역 표시 문자(U+1F1E6..1F1FF) 2개로만 이뤄졌는가.
bool _isFlag(String char) {
  final cps = char.runes.toList();
  return cps.length == 2 && cps.every((c) => c >= 0x1F1E6 && c <= 0x1F1FF);
}
