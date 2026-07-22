import 'package:flutter_test/flutter_test.dart';

import 'package:emoji_picker_i18n/emoji_picker_i18n.dart';
import 'package:emoji_picker_i18n/locales/en.dart';
import 'package:emoji_picker_i18n/locales/ko.dart';

void main() {
  // 한국어 대표 + 영어 동시 검색 구성 (색인은 1회 구축 후 공유)
  final search = EmojiSearch(
    common: kEmojiCommon,
    locales: [kEmojiLocaleKo, kEmojiLocaleEn],
  );

  group('포함 검색', () {
    test('한국어: 고양이', () {
      final chars = search.search('고양이').map((e) => e.char).toList();
      expect(chars, contains('🐱'));
      expect(chars.first, '🐈️', reason: '이름이 정확히 "고양이"인 것이 1순위');
    });

    test('영어도 동시에 검색됨: cat', () {
      expect(search.search('cat').map((e) => e.char), contains('🐱'));
    });

    test('대소문자 무시: CAT', () {
      expect(search.search('CAT').map((e) => e.char), contains('🐱'));
    });

    test('조합 이모지: 수영하는 여자', () {
      expect(search.search('수영하는 여자').map((e) => e.char), contains('🏊‍♀️'));
    });
  });

  group('한글 특화 검색', () {
    test('초성: ㄱㅇㅇ', () {
      expect(search.search('ㄱㅇㅇ').map((e) => e.char), contains('🐱'));
    });

    test('완성+초성 혼합: 고ㅇ', () {
      expect(search.search('고ㅇ').map((e) => e.char), contains('🐱'));
    });

    test('치다 만 입력: 고양ㅇ', () {
      expect(search.search('고양ㅇ').map((e) => e.char), contains('🐱'));
    });

    test('띄어쓰기 있는 키워드의 초성 검색 (공백 무시)', () {
      // '수영하는 여자' — 붙여 치든 띄어 치든 검색돼야 함
      expect(search.search('ㅅㅇㅎㄴㅇㅈ').map((e) => e.char), contains('🏊‍♀️'));
      expect(search.search('ㅅㅇㅎㄴ ㅇㅈ').map((e) => e.char), contains('🏊‍♀️'));
      expect(search.search('수영하는여자').map((e) => e.char), contains('🏊‍♀️'));
    });
  });

  group('검색 결과 규칙', () {
    test('빈 검색어는 빈 결과', () {
      expect(search.search(''), isEmpty);
      expect(search.search('   '), isEmpty);
    });

    test('없는 검색어는 빈 결과', () {
      expect(search.search('쀍쀍쀍'), isEmpty);
    });

    test('limit 적용', () {
      expect(search.search('동물', limit: 5).length, 5);
    });

    test('정확 일치가 접두·포함 일치보다 앞', () {
      final results = search.search('고양이');
      // '고양이'(정확) → '고양이 얼굴' 등(접두) → '검은 고양이' 등(포함)
      expect(results.first.label, '고양이');
    });
  });

  group('표기 정규화', () {
    test('FE0F 유무가 달라도 같은 이모지로 판정', () {
      expect(sameEmoji('🐈️', '🐈'), isTrue);
      expect(sameEmoji('🐱', '🐶'), isFalse);
    });

    test('외부 저장값으로 역조회: 지정자 없는 🐈도 찾음', () {
      final emoji = search.findByChar('🐈'); // 데이터에는 🐈+FE0F로 수록
      expect(emoji, isNotNull);
      expect(emoji!.label, '고양이');
    });

    test('피부색 변형 역조회', () {
      final wave = search.findByChar('👋');
      expect(wave!.skins.length, 5);
    });
  });

  group('전체 목록 (피커 그리드용)', () {
    test('표준 순서로 1906개 제공', () {
      expect(search.emojis.length, 1906);
      expect(search.emojis.first.char, '😀', reason: '유니코드 표준 순서 1번');
    });
  });

  group('maxEmojiVersion 필터 (구형 기기 대응)', () {
    // Android 12 폰의 지원 수준(13.1)을 가정한 구성
    final filtered = EmojiSearch(
      common: kEmojiCommon,
      locales: [kEmojiLocaleKo, kEmojiLocaleEn],
      maxEmojiVersion: 13.1,
    );

    test('한계 버전보다 늦은 이모지는 목록에서 빠진다', () {
      final chars = filtered.emojis.map((e) => e.char).toSet();
      expect(chars, contains('🥳'), reason: '11.0은 표시');
      expect(chars, isNot(contains('🫡')), reason: '14.0은 제외');
      expect(filtered.emojis.length, lessThan(search.emojis.length));
    });

    test('검색 결과에서도 빠지고, 키워드 색인은 어긋나지 않는다', () {
      // 필터로 앞쪽 인덱스가 밀려도 검색이 정확한 이모지를 찾는지 확인
      final cat = filtered.search('고양이').map((e) => e.char).toList();
      expect(cat.first, '🐈️');
      final salute = filtered.search('경례').map((e) => e.char).toList();
      expect(salute, isNot(contains('🫡')));
    });

    test('기본형은 남기고 늦게 추가된 피부색 변형만 뺀다 (🤝)', () {
      final handshake = filtered.emojis.firstWhere((e) => e.char == '🤝');
      expect(handshake.skins, isEmpty, reason: '🤝🏻 등은 전부 14.0');

      final wave = filtered.emojis.firstWhere((e) => e.char == '👋');
      expect(wave.skins.length, 5, reason: '👋 변형(1.0)은 유지');
    });

    test('제외된 이모지는 역조회도 안 된다', () {
      expect(filtered.findByChar('🫡'), isNull);
      expect(filtered.findByChar('🤝🏻'), isNull, reason: '제외된 변형');
      expect(filtered.findByChar('🤝'), isNotNull);
    });

    test('필터 없으면(기본값) 전체 제공', () {
      expect(search.maxEmojiVersion, isNull);
      expect(search.emojis.any((e) => e.char == '🫡'), isTrue);
    });
  });

  group('withMaxVersion 재필터 (기기 버전을 나중에 알게 되는 경우)', () {
    test('필터를 갈아끼운 새 엔진이 나오고, 원본은 그대로 남는다', () {
      final refiltered = search.withMaxVersion(13.1);

      expect(refiltered.maxEmojiVersion, 13.1);
      expect(refiltered.emojis.any((e) => e.char == '🫡'), isFalse);
      // 원본이 진실의 원천 — 재필터가 원본을 건드리면 안 된다
      expect(search.maxEmojiVersion, isNull);
      expect(search.emojis.any((e) => e.char == '🫡'), isTrue);
    });

    test('검색·역조회 색인도 새 기준으로 다시 구축된다', () {
      final refiltered = search.withMaxVersion(13.1);

      expect(refiltered.findByChar('🫡'), isNull);
      expect(refiltered.search('고양이').map((e) => e.char), contains('🐱'));
      expect(refiltered.search('경례').map((e) => e.char), isNot(contains('🫡')));
    });

    test('null을 주면 필터가 풀린다', () {
      final unfiltered = search.withMaxVersion(13.1).withMaxVersion(null);
      expect(unfiltered.emojis.length, search.emojis.length);
    });

    test('같은 값이면 새로 만들지 않고 자기 자신을 준다', () {
      expect(identical(search.withMaxVersion(null), search), isTrue);
      final filtered = search.withMaxVersion(13.1);
      expect(identical(filtered.withMaxVersion(13.1), filtered), isTrue);
    });
  });

  group('emojiSearchForDevice 편의 팩토리', () {
    test('캐시된 버전을 주면 감지 없이 그 값으로 만들어진다', () async {
      final made = await emojiSearchForDevice(
        common: kEmojiCommon,
        locales: [kEmojiLocaleKo, kEmojiLocaleEn],
        cachedMaxVersion: 13.1,
      );

      expect(made.maxEmojiVersion, 13.1);
      expect(made.emojis.any((e) => e.char == '🫡'), isFalse);
    });

    test('감지가 안 되는 환경에서는 필터 없이 전부 표시한다', () async {
      // 테스트 환경은 실제 이모지 폰트가 없어 감지가 실패(null)한다.
      // 이때 멀쩡한 이모지를 숨기지 않는 것이 이 기능의 불변식.
      final made = await emojiSearchForDevice(
        common: kEmojiCommon,
        locales: [kEmojiLocaleEn],
      );

      expect(made.maxEmojiVersion, isNull);
      expect(made.emojis.length, search.emojis.length);
    });
  });
}
