import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emoji_picker_i18n/emoji_picker_i18n.dart';
import 'package:emoji_picker_i18n/locales/en.dart';
import 'package:emoji_picker_i18n/locales/ko.dart';

void main() {
  final search = EmojiSearch(
    common: kEmojiCommon,
    locales: [kEmojiLocaleKo, kEmojiLocaleEn],
  );

  // 기본 저장소(shared_preferences)를 테스트마다 빈 상태로 초기화
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('그리드에 이모지가 표준 순서로 표시된다', (tester) async {
    await tester.pumpWidget(
      wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
    );
    // 표준 순서 1번 😀이 첫 화면에 보인다
    expect(find.text('😀'), findsOneWidget);
  });

  testWidgets('이모지를 탭하면 콜백으로 전달된다', (tester) async {
    Emoji? selected;
    await tester.pumpWidget(
      wrap(
        EmojiPickerI18n(
          search: search,
          onEmojiSelected: (emoji) => selected = emoji,
        ),
      ),
    );
    await tester.tap(find.text('😀'));
    expect(selected, isNotNull);
    expect(selected!.char, '😀');
    expect(selected!.label, isNotEmpty); // 대표 언어(ko) 이름 포함
  });

  testWidgets('빈 목록이면 placeholder를 보여준다', (tester) async {
    await tester.pumpWidget(
      wrap(
        EmojiGrid(
          emojis: const [],
          onEmojiSelected: (_) {},
          emptyPlaceholder: const Text('결과 없음'),
        ),
      ),
    );
    expect(find.text('결과 없음'), findsOneWidget);
  });

  group('검색창', () {
    testWidgets('한국어 타이핑 즉시 그리드가 좁혀진다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      expect(find.text('😀'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '고양이');
      await tester.pump();

      expect(find.text('🐈️'), findsOneWidget); // 1순위 결과
      expect(find.text('😀'), findsNothing); // 무관한 이모지는 사라짐
    });

    testWidgets('초성 검색도 화면에서 동작한다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.enterText(find.byType(TextField), 'ㄱㅇㅇ');
      await tester.pump();

      expect(find.text('🐈️'), findsOneWidget);
    });

    testWidgets('지우기 버튼을 누르면 전체 그리드로 복원된다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.enterText(find.byType(TextField), '고양이');
      await tester.pump();
      expect(find.text('😀'), findsNothing);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pump();

      expect(find.text('😀'), findsOneWidget);
    });

    testWidgets('결과 없는 검색어는 안내 문구를 보여준다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            searchBarConfig: const EmojiSearchBarConfig(noResultsText: '결과 없음'),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '쀍쀍쀍');
      await tester.pump();

      expect(find.text('결과 없음'), findsOneWidget);
    });
  });

  group('카테고리 탭', () {
    testWidgets('데이터에 있는 그룹 수만큼 탭이 생긴다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      // 컴포넌트(그룹 2) 제외 9개 그룹 → 아이콘 9개
      expect(search.groups.length, 9);
      expect(find.byIcon(Icons.pets), findsOneWidget);
      expect(find.byIcon(Icons.flag), findsOneWidget);
    });

    testWidgets('동물 탭을 누르면 동물 페이지로 이동한다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      expect(find.text('😀'), findsOneWidget); // 시작은 스마일리

      await tester.tap(find.byIcon(Icons.pets));
      await tester.pumpAndSettle();

      expect(find.text('🐵'), findsOneWidget); // 동물 그룹 첫 이모지
      expect(find.text('😀'), findsNothing);
    });

    testWidgets('검색 중에는 카테고리 바가 숨는다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      expect(find.byIcon(Icons.pets), findsOneWidget);

      await tester.enterText(find.byType(TextField), '고양이');
      await tester.pump();
      expect(find.byIcon(Icons.pets), findsNothing);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pump();
      expect(find.byIcon(Icons.pets), findsOneWidget); // 지우면 복귀
    });

    testWidgets('테마 오버라이드: 선택 탭 색이 지정한 색으로 바뀐다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            theme: const EmojiPickerTheme(selectedTabColor: Colors.teal),
          ),
        ),
      );
      // 시작 페이지(스마일리) 탭 아이콘이 지정 색이어야 함
      final icon = tester.widget<Icon>(find.byIcon(Icons.tag_faces));
      expect(icon.color, Colors.teal);
    });

    testWidgets('카테고리 이름이 탭 툴팁으로 붙는다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            categoryBarConfig: const EmojiCategoryBarConfig(
              labels: kEmojiGroupNamesKo,
            ),
          ),
        ),
      );
      expect(find.byTooltip('동물과 자연'), findsOneWidget);
    });
  });

  group('부위별 설정', () {
    testWidgets('검색창을 숨길 수 있다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            searchBarConfig: const EmojiSearchBarConfig(show: false),
          ),
        ),
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('😀'), findsOneWidget); // 그리드는 그대로
    });

    testWidgets('카테고리 바를 숨길 수 있다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            categoryBarConfig: const EmojiCategoryBarConfig(show: false),
          ),
        ),
      );
      expect(find.byIcon(Icons.pets), findsNothing);
      expect(find.text('😀'), findsOneWidget);
    });

    testWidgets('검색창을 하단에 둘 수 있다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            searchBarConfig: const EmojiSearchBarConfig(
              position: PickerBarPosition.bottom,
            ),
          ),
        ),
      );
      final searchDy = tester.getTopLeft(find.byType(TextField)).dy;
      final gridDy = tester.getTopLeft(find.text('😀')).dy;
      expect(searchDy, greaterThan(gridDy)); // 검색창이 그리드보다 아래
    });

    testWidgets('카테고리 바를 하단에 둘 수 있다 (키보드 스타일)', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            categoryBarConfig: const EmojiCategoryBarConfig(
              position: PickerBarPosition.bottom,
            ),
          ),
        ),
      );
      final tabDy = tester.getTopLeft(find.byIcon(Icons.pets)).dy;
      final gridDy = tester.getTopLeft(find.text('😀')).dy;
      expect(tabDy, greaterThan(gridDy)); // 탭 줄이 그리드보다 아래
    });

    testWidgets('카테고리 아이콘을 그룹별로 바꿀 수 있다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            categoryBarConfig: const EmojiCategoryBarConfig(
              icons: {3: Icons.cruelty_free}, // 동물 그룹만 교체
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.cruelty_free), findsOneWidget);
      expect(find.byIcon(Icons.pets), findsNothing);
      expect(find.byIcon(Icons.flag), findsOneWidget); // 나머지는 기본 유지
    });

    testWidgets('그리드 간격 설정이 GridView에 반영된다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            gridConfig: const EmojiGridConfig(
              horizontalSpacing: 6,
              verticalSpacing: 10,
            ),
          ),
        ),
      );
      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithMaxCrossAxisExtent;
      expect(delegate.crossAxisSpacing, 6);
      expect(delegate.mainAxisSpacing, 10);
    });

    testWidgets('emojiTextStyle을 줘도 크기는 emojiSize가 우선한다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            gridConfig: const EmojiGridConfig(
              emojiSize: 20,
              emojiTextStyle: TextStyle(fontSize: 99, letterSpacing: 2),
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.text('😀'));
      expect(text.style!.fontSize, 20);
      expect(text.style!.letterSpacing, 2); // 나머지 속성은 반영
    });
  });

  group('피부색 오버레이', () {
    Future<void> goToPeopleTab(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.accessibility));
      await tester.pumpAndSettle();
    }

    testWidgets('롱프레스하면 피부색 변형 팝업이 뜬다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await goToPeopleTab(tester);

      await tester.longPress(find.text('👋'));
      await tester.pumpAndSettle();

      expect(find.text('👋🏻'), findsOneWidget);
      expect(find.text('👋🏿'), findsOneWidget);
    });

    testWidgets('변형을 탭하면 그 변형이 선택되고 팝업이 닫힌다', (tester) async {
      Emoji? selected;
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (emoji) => selected = emoji,
          ),
        ),
      );
      await goToPeopleTab(tester);

      await tester.longPress(find.text('👋'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('👋🏽'));
      await tester.pumpAndSettle();

      expect(selected!.char, '👋🏽');
      expect(find.text('👋🏽'), findsNothing); // 팝업 닫힘
    });

    testWidgets('변형 없는 이모지는 롱프레스해도 팝업이 없다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.longPress(find.text('😀'));
      await tester.pumpAndSettle();

      expect(find.byType(TapRegion), findsNothing);
    });

    testWidgets('longPressDelay를 줄이면 그 시간만 눌러도 팝업이 뜬다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            skinToneConfig: const EmojiSkinToneConfig(
              longPressDelay: Duration(milliseconds: 250),
            ),
          ),
        ),
      );
      await goToPeopleTab(tester);

      // 기본(500ms)보다 짧게 눌러도 팝업이 떠야 한다
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('👋')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('👋🏻'), findsOneWidget);
    });

    testWidgets('skinToneConfig.enabled: false면 롱프레스가 비활성', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            skinToneConfig: const EmojiSkinToneConfig(enabled: false),
          ),
        ),
      );
      await goToPeopleTab(tester);

      await tester.longPress(find.text('👋'));
      await tester.pumpAndSettle();

      expect(find.text('👋🏻'), findsNothing);
    });
  });

  group('최근 사용', () {
    Future<void> goToRecentsTab(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.access_time));
      await tester.pumpAndSettle();
    }

    testWidgets('처음에는 비어 있고 안내 문구가 보인다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            recentsConfig: const EmojiRecentsConfig(emptyText: '아직 없어요'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await goToRecentsTab(tester);

      expect(find.text('아직 없어요'), findsOneWidget);
    });

    testWidgets('선택한 이모지가 최근 사용 맨 앞에 쌓인다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('😀'));
      await tester.tap(find.text('😃'));
      await goToRecentsTab(tester);

      final recentsGrid = find.byKey(const ValueKey('recents'));
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: recentsGrid, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .toList();
      expect(texts, ['😃', '😀']); // 최신이 앞
    });

    testWidgets('같은 이모지를 다시 선택하면 중복 없이 맨 앞으로 온다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('😀'));
      await tester.tap(find.text('😃'));
      await tester.tap(find.text('😀')); // 재선택
      await goToRecentsTab(tester);

      final recentsGrid = find.byKey(const ValueKey('recents'));
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: recentsGrid, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .toList();
      expect(texts, ['😀', '😃']);
    });

    testWidgets('피부색 변형을 선택해도 기본형으로 저장된다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.accessibility));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('👋'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('👋🏽'));
      await tester.pumpAndSettle();

      await goToRecentsTab(tester);
      final recentsGrid = find.byKey(const ValueKey('recents'));
      expect(
        find.descendant(of: recentsGrid, matching: find.text('👋')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: recentsGrid, matching: find.text('👋🏽')),
        findsNothing,
      );
    });

    testWidgets('주입한 저장소에 저장되고 다음 피커가 그걸 불러온다', (tester) async {
      final storage = MemoryRecentEmojiStorage();

      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            recentsConfig: EmojiRecentsConfig(storage: storage),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('😀'));
      await tester.pumpAndSettle();

      // 완전히 새 피커 인스턴스에 같은 저장소 주입
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            key: UniqueKey(),
            search: search,
            onEmojiSelected: (_) {},
            recentsConfig: EmojiRecentsConfig(storage: storage),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await goToRecentsTab(tester);

      final recentsGrid = find.byKey(const ValueKey('recents'));
      expect(
        find.descendant(of: recentsGrid, matching: find.text('😀')),
        findsOneWidget,
      );
    });

    testWidgets('recents limit을 넘으면 오래된 것부터 밀려난다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            recentsConfig: const EmojiRecentsConfig(limit: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('😀'));
      await tester.tap(find.text('😃'));
      await tester.tap(find.text('😄'));
      await goToRecentsTab(tester);

      final recentsGrid = find.byKey(const ValueKey('recents'));
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: recentsGrid, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .toList();
      expect(texts, ['😄', '😃']); // 😀은 밀려남
    });
  });

  group('이모지 버전 필터', () {
    Future<List<String?>> searchResults(
      WidgetTester tester,
      String query,
    ) async {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      return tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
    }

    testWidgets('maxEmojiVersion을 주면 그 위 버전이 걸러진다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            maxEmojiVersion: 13.1, // Android 12 폰 수준
          ),
        ),
      );
      expect(await searchResults(tester, 'melting'), isNot(contains('🫠')));
    });

    testWidgets('필터를 안 주면 최신 이모지도 그대로 나온다', (tester) async {
      await tester.pumpWidget(
        wrap(EmojiPickerI18n(search: search, onEmojiSelected: (_) {})),
      );
      expect(await searchResults(tester, 'melting'), contains('🫠'));
    });

    testWidgets('원본 엔진은 위젯이 걸러도 그대로다', (tester) async {
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            maxEmojiVersion: 13.1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(search.findByChar('🫠'), isNotNull);
    });

    testWidgets('autoDetectVersion: 감지 실패 환경에선 전부 표시한다', (tester) async {
      // 테스트 환경은 이모지 폰트가 없어 감지가 null로 끝난다.
      // 이때 멀쩡한 이모지를 숨기지 않는 것이 불변식.
      EmojiPickerI18n.debugResetVersionDetection();
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            autoDetectVersion: true,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(await searchResults(tester, 'melting'), contains('🫠'));
    });

    testWidgets('autoDetectVersion: 감지 전에는 이모지를 하나도 그리지 않는다', (tester) async {
      // □가 잠깐 보였다 사라지는 깜빡임을 막는 장치 —
      // 감지가 끝나기 전에 하나라도 그리면 그 순간 □가 노출된다
      EmojiPickerI18n.debugResetVersionDetection();
      await tester.pumpWidget(
        wrap(
          EmojiPickerI18n(
            search: search,
            onEmojiSelected: (_) {},
            autoDetectVersion: true,
          ),
        ),
      );

      expect(find.text('😀'), findsNothing, reason: '감지 중에는 격자가 비어 있어야 한다');
      expect(
        find.byType(TextField),
        findsOneWidget,
        reason: '검색창은 유지 (화면 흔들림 방지)',
      );
      expect(find.byIcon(Icons.pets), findsOneWidget, reason: '카테고리 바도 유지');

      await tester.pump(const Duration(seconds: 3)); // 감지 포기(타임아웃)까지
      expect(find.text('😀'), findsOneWidget, reason: '감지가 끝나면 나타난다');
    });

    testWidgets('감지 결과는 앱 실행 중 재사용 — 다시 열면 첫 프레임부터 보인다', (tester) async {
      EmojiPickerI18n.debugResetVersionDetection();
      Widget picker() => wrap(
        EmojiPickerI18n(
          search: search,
          onEmojiSelected: (_) {},
          autoDetectVersion: true,
        ),
      );

      await tester.pumpWidget(picker());
      await tester.pump(const Duration(seconds: 3)); // 첫 감지 완료

      // 새 피커를 열어도 다시 감지하지 않으므로 기다림이 없다
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(picker());
      expect(find.text('😀'), findsOneWidget);
    });
  });
}
