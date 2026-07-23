import '../emoji.dart';
import 'hangul.dart';
import 'kana.dart';
import 'normalize.dart';

/// 이모지 하나를 걸러내는 필터. 그대로 두려면 [emoji]를(혹은 변형만 줄인 사본을)
/// 반환하고, 목록에서 빼려면 null을 반환한다.
///
/// 순수 Dart 함수 타입이라 엔진이 무엇을 기준으로 거르는지(버전·기기 렌더 등)를
/// 알 필요가 없다. 판정 로직은 호출자가 만들어 넘긴다.
typedef EmojiFilter = Emoji? Function(Emoji emoji);

/// 다국어 이모지 검색 엔진.
///
/// - 포함 검색: 키워드에 검색어가 포함되면 매칭
/// - 한글 검색: 초성('ㄱㅇㅇ')·혼합('고ㅇ')·치다 만 입력('고양ㅇ') 지원
/// - 순위: 정확 일치 > 접두 일치 > 포함 순이며, 같은 단계에서는
///   이름(label) 일치가 태그 일치보다 앞선다 (같은 순위면 이모지 표준 순서)
///
/// 여러 언어를 넘기면 모든 언어에서 동시에 검색된다.
/// 색인은 생성 시 1회 구축되며 이후 검색은 추가 비용이 없다.
class EmojiSearch {
  /// [common]은 kEmojiCommon, [locales]는 kEmojiLocaleKo 등 언어 데이터 목록.
  /// 첫 번째 언어가 [Emoji.label]의 대표 언어가 된다.
  ///
  /// [maxEmojiVersion]을 지정하면 그보다 늦게 추가된 이모지(와 피부색 변형)를
  /// 목록·검색·역조회에서 전부 제외한다. 구형 기기에서 □(두부)로 보이는
  /// 이모지를 걸러내는 용도 (예: Android 12 폰이면 13.1 정도).
  factory EmojiSearch({
    required List<String> common,
    required List<List<String>> locales,
    double? maxEmojiVersion,
  }) {
    assert(locales.isNotEmpty, '언어 데이터가 최소 1개 필요');
    return EmojiSearch._(
      all: parseEmojiData(common, locales.first),
      locales: locales,
      maxEmojiVersion: maxEmojiVersion,
    );
  }

  /// 파싱이 끝난 원본([all])으로 색인만 다시 구축한다.
  /// [withMaxVersion]·[withFilter]가 재파싱 없이 필터를 갈아끼울 수 있는 이유.
  ///
  /// [filter]를 주면 그걸 쓰고, 없으면 [maxEmojiVersion]으로 버전 필터를 만든다.
  /// 둘 다 없으면 필터 없음(전체 표시).
  EmojiSearch._({
    required List<Emoji> all,
    required List<List<String>> locales,
    this.maxEmojiVersion,
    EmojiFilter? filter,
  }) : _all = all,
       _locales = locales,
       _filter = filter {
    // 필터로 인덱스가 밀리면 언어 데이터와 어긋나므로,
    // 살아남은 원본 인덱스(kept)를 기억해 키워드 색인을 같은 기준으로 만든다
    final max = maxEmojiVersion;
    final effective =
        filter ?? (max == null ? null : (Emoji e) => _versionFilter(e, max));
    final kept = <int>[];
    final visible = <Emoji>[];
    for (var i = 0; i < all.length; i++) {
      final result = effective == null ? all[i] : effective(all[i]);
      if (result == null) continue;
      kept.add(i);
      visible.add(result);
    }
    emojis = visible;

    _entries = List.generate(emojis.length, (k) {
      final i = kept[k];
      final keywords = <_Keyword>[];
      for (final locale in locales) {
        final parts = locale[i].split('|');
        for (var p = 0; p < parts.length; p++) {
          keywords.add(_Keyword(parts[p].toLowerCase(), isLabel: p == 0));
        }
      }
      return keywords;
    });
    // 피부색 변형 문자열도 기본형 Emoji로 역조회되도록 함께 색인
    _charIndex = {
      for (final emoji in emojis) ...{
        normalizeEmoji(emoji.char): emoji,
        for (final skin in emoji.skins) normalizeEmoji(skin): emoji,
      },
    };
    _byGroup = {};
    for (final emoji in emojis) {
      (_byGroup[emoji.group] ??= []).add(emoji);
    }
    groups = _byGroup.keys.toList()..sort();
  }

  /// 표준 순서로 정렬된 전체 이모지 (피커 그리드 표시용).
  /// [maxEmojiVersion]이 지정됐다면 필터링된 결과.
  late final List<Emoji> emojis;

  /// 표시할 최대 이모지 버전. null이면 필터링 없음.
  final double? maxEmojiVersion;

  /// 필터를 적용하기 전의 파싱 결과 — [withMaxVersion]·[withFilter]의 재료.
  final List<Emoji> _all;
  final List<List<String>> _locales;

  /// 현재 적용 중인 커스텀 필터(있으면). 버전 필터일 때는 null이고
  /// [maxEmojiVersion]이 대신 세팅된다.
  final EmojiFilter? _filter;

  /// 데이터에 존재하는 카테고리(그룹) 번호 목록, 오름차순.
  late final List<int> groups;

  /// 버전 필터: [max] 초과면 제거, 아니면 늦게 추가된 피부색 변형만 정리한 사본.
  static Emoji? _versionFilter(Emoji e, double max) =>
      e.version > max ? null : _filterSkins(e, max);

  /// 같은 데이터에 [maxEmojiVersion]만 바꿔 끼운 새 엔진을 만든다.
  ///
  /// 데이터 파싱은 건너뛰고 색인만 다시 구축하므로 처음 생성보다 싸다.
  /// 기기 지원 버전을 나중에(비동기로) 알게 되는 경우를 위한 통로 —
  /// 원본 엔진은 필터되지 않은 상태로 남으므로 진실의 원천이 유지된다.
  /// 같은 값이면 자기 자신을 그대로 돌려준다.
  EmojiSearch withMaxVersion(double? maxEmojiVersion) =>
      maxEmojiVersion == this.maxEmojiVersion && _filter == null
      ? this
      : EmojiSearch._(
          all: _all,
          locales: _locales,
          maxEmojiVersion: maxEmojiVersion,
        );

  /// 같은 데이터에 임의 [filter]를 적용한 새 엔진을 만든다.
  ///
  /// 버전 숫자만으로 못 거르는 기준(기기가 실제로 그릴 수 있는지 등)을 쓸 때의
  /// 통로. [filter]는 순수 Dart 함수라 엔진은 판정 근거를 알 필요가 없다.
  /// 원본 엔진은 필터되지 않은 채로 남는다.
  EmojiSearch withFilter(EmojiFilter filter) =>
      EmojiSearch._(all: _all, locales: _locales, filter: filter);

  /// [max]보다 늦게 추가된 피부색 변형을 제거한 사본을 만든다.
  /// (🤝 기본형은 남기고 🤝🏻@14 변형만 빼는 경우)
  static Emoji _filterSkins(Emoji e, double max) {
    if (e.skinVersions.every((v) => v <= max)) return e;
    final skins = <String>[];
    final versions = <double>[];
    for (var i = 0; i < e.skins.length; i++) {
      if (e.skinVersions[i] <= max) {
        skins.add(e.skins[i]);
        versions.add(e.skinVersions[i]);
      }
    }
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

  late final List<List<_Keyword>> _entries;
  late final Map<String, Emoji> _charIndex;
  late final Map<int, List<Emoji>> _byGroup;

  /// 특정 카테고리(그룹)의 이모지 목록 (표준 순서 유지).
  List<Emoji> emojisOfGroup(int group) => _byGroup[group] ?? const [];

  /// [query]에 매칭되는 이모지를 순위순으로 반환한다.
  /// 검색어와 키워드 양쪽의 공백은 무시하고, 일본어 가나 표기 차이
  /// (ねこ/ネコ)도 무시한다.
  List<Emoji> search(String query, {int limit = 60}) {
    final q = squashSpaces(normalizeKana(query.toLowerCase()));
    if (q.isEmpty) return const [];

    final jamoQuery = containsHangul(q) && !isChoseongQuery(q)
        ? toJamoStream(q)
        : null;

    final scored = <(int score, int index)>[];
    for (var i = 0; i < _entries.length; i++) {
      int? best;
      for (final keyword in _entries[i]) {
        final s = keyword.score(q, jamoQuery);
        if (s != null && (best == null || s < best)) {
          best = s;
          if (best == 0) break;
        }
      }
      if (best != null) scored.add((best, i));
    }

    scored.sort((a, b) {
      final byScore = a.$1.compareTo(b.$1);
      return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
    });

    return [for (final (_, i) in scored.take(limit)) emojis[i]];
  }

  /// 외부 출처의 이모지 문자열로 데이터를 역조회한다 (표기 차이 무시).
  ///
  /// 피부색 변형 문자열(👋🏽)을 넘겨도 기본형(👋)의 [Emoji]를 돌려준다.
  /// 앱에 저장된 선택값 강조, 피부색 변형 조회, 최근 사용 기본형 변환에 사용.
  /// 데이터에 없는 이모지면 null.
  Emoji? findByChar(String emojiChar) => _charIndex[normalizeEmoji(emojiChar)];
}

/// 키워드 하나와, 한글일 경우의 초성·자모 변환 캐시.
/// 모든 변환 결과는 공백 제거 + 가나 통일 상태로 보관한다.
class _Keyword {
  _Keyword(String rawText, {required this.isLabel})
    : text = squashSpaces(normalizeKana(rawText)),
      choseong = containsHangul(rawText)
          ? squashSpaces(toChoseong(rawText))
          : null,
      jamo = containsHangul(rawText)
          ? squashSpaces(toJamoStream(rawText))
          : null;

  final String text;

  /// 이름(label)인지 태그인지 — 같은 일치 단계에서 이름이 태그보다 앞선다
  final bool isLabel;

  final String? choseong;
  final String? jamo;

  /// 매칭 점수 (낮을수록 상위):
  ///   정확(0,1) > 접두(2,3) > 포함(4,5), 짝수=이름·홀수=태그. 불일치면 null.
  int? score(String query, String? jamoQuery) {
    int? best = _rank(text, query);

    if (choseong != null && isChoseongQuery(query)) {
      best = _min(best, _rank(choseong!, query));
    }
    if (jamo != null && jamoQuery != null) {
      best = _min(best, _rank(jamo!, jamoQuery));
    }
    return best;
  }

  int? _rank(String keyword, String query) {
    final tagPenalty = isLabel ? 0 : 1;
    if (keyword == query) return 0 + tagPenalty;
    if (keyword.startsWith(query)) return 2 + tagPenalty;
    if (keyword.contains(query)) return 4 + tagPenalty;
    return null;
  }

  static int? _min(int? a, int? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a < b ? a : b;
  }
}
