import 'package:emoji_picker_i18n/emoji_picker_i18n.dart';
import 'package:emoji_picker_i18n/locales/en.dart';
import 'package:flutter_test/flutter_test.dart';

/// 폭 측정 자체는 실기기가 필요하지만(수동 프로브로 검증 완료 — S10),
/// 그 결과를 이모지 목록에 적용하는 로직(국기 버전 보조·피부색 정리·엔진 재구성)은
/// 미지원 집합을 직접 주입해 결정적으로 검증할 수 있다.
void main() {
  final search = EmojiSearch(common: kEmojiCommon, locales: [kEmojiLocaleEn]);

  group('EmojiSearch.withFilter (임의 필터 경로)', () {
    test('필터가 특정 이모지를 제거하면 목록·검색·역조회에서 사라진다', () {
      final filtered = search.withFilter(
        (e) => e.char == '🫠' ? null : e, // 녹는 얼굴만 제거
      );

      expect(filtered.findByChar('🫠'), isNull);
      expect(
        filtered.search('melting').map((e) => e.char),
        isNot(contains('🫠')),
      );
      expect(filtered.emojis.length, search.emojis.length - 1);
      // 원본은 그대로 (진실의 원천)
      expect(search.findByChar('🫠'), isNotNull);
    });

    test('필터가 반환한 사본(피부색 축소)이 그대로 반영된다', () {
      // 손 흔들기(👋)의 피부색 변형을 전부 제거
      final filtered = search.withFilter((e) {
        if (e.char != '👋') return e;
        return Emoji(
          char: e.char,
          group: e.group,
          version: e.version,
          skins: const [],
          skinVersions: const [],
          label: e.label,
          tags: e.tags,
        );
      });

      expect(filtered.findByChar('👋')!.skins, isEmpty);
      expect(search.findByChar('👋')!.skins, isNotEmpty); // 원본 보존
    });
  });

  group('EmojiRenderSupport.filter (폭 결과 적용 로직)', () {
    test('미지원 집합의 이모지는 제거된다', () {
      const support = EmojiRenderSupport.forTest(unrenderable: {'🫠'});
      final filtered = search.withFilter(support.filter);

      expect(filtered.findByChar('🫠'), isNull);
      expect(filtered.findByChar('😀'), isNotNull);
    });

    test('👁️‍🗨️처럼 버전은 낮아도 미지원 집합에 있으면 제거된다', () {
      // 폭 방식이 잡는 대표 사례: 버전 2.0이지만 기기가 못 그려 쪼개짐
      const eye = '👁️‍🗨️';
      expect(search.findByChar(eye), isNotNull); // 데이터엔 존재
      const support = EmojiRenderSupport.forTest(unrenderable: {eye});
      final filtered = search.withFilter(support.filter);
      expect(filtered.findByChar(eye), isNull);
    });

    test('역산 버전 초과 이모지는 폭이 정상이어도 제거된다 (국기 보조)', () {
      // 🇨🇶(사르크, 16.0)는 폭으로 못 잡지만 역산 버전(13.1) 초과라 걸러야 한다
      final support = const EmojiRenderSupport.forTest(
        inferredMaxVersion: 13.1,
      );
      final filtered = search.withFilter(support.filter);

      expect(filtered.findByChar('🇨🇶'), isNull, reason: '16.0 국기는 걸러짐');
      expect(filtered.findByChar('🇰🇷'), isNotNull, reason: '0.6 국기는 유지');
      expect(filtered.findByChar('😀'), isNotNull);
    });

    test('역산 버전 이하 이모지는 폭이 정상이면 유지된다', () {
      final support = const EmojiRenderSupport.forTest(
        inferredMaxVersion: 13.1,
      );
      final filtered = search.withFilter(support.filter);
      // 13.1 이하는 남는다
      expect(filtered.findByChar('🥲'), isNotNull); // 13.0
    });

    test('미지원 피부색 변형만 걸러내고 기본형은 남긴다', () {
      final wave = search.findByChar('👋')!;
      final badSkin = wave.skins.first;
      final support = EmojiRenderSupport.forTest(unrenderable: {badSkin});
      final filtered = search.withFilter(support.filter);

      final kept = filtered.findByChar('👋');
      expect(kept, isNotNull, reason: '기본형은 남는다');
      expect(kept!.skins, isNot(contains(badSkin)));
      expect(kept.skins.length, wave.skins.length - 1);
    });
  });
}
