import 'package:flutter/material.dart';

import '../emoji.dart';
import '../recents/recent_emoji_storage.dart';
import '../search/emoji_search.dart';
import '../search/normalize.dart';
import '../support/emoji_version_detect.dart';
import 'emoji_grid.dart';
import 'emoji_picker_config.dart';
import 'emoji_picker_theme.dart';

/// 다국어 이모지 피커 위젯.
///
/// 검색창이 항상 노출되며, 입력 즉시 아래 그리드가 실시간으로 좁혀진다.
/// (별도 검색 화면으로 전환하지 않는 것이 이 피커의 설계 원칙)
/// 검색 중에는 카테고리 바를 숨기고, 검색어를 지우면 보던 카테고리로 돌아온다.
///
/// 색상은 [EmojiPickerTheme], 부위별 세부 설정은 [EmojiSearchBarConfig]·
/// [EmojiCategoryBarConfig]·[EmojiGridConfig]·[EmojiSkinToneConfig]·
/// [EmojiRecentsConfig]로 조정한다. 전부 기본값으로도 동작한다.
///
/// ```dart
/// final search = EmojiSearch(
///   common: kEmojiCommon,
///   locales: [kEmojiLocaleKo, kEmojiLocaleEn],
/// );
///
/// EmojiPickerI18n(
///   search: search,
///   onEmojiSelected: (emoji) => print(emoji.char),
///   searchBarConfig: const EmojiSearchBarConfig(hintText: '검색'),
///   categoryBarConfig: const EmojiCategoryBarConfig(
///     labels: kEmojiGroupNamesKo, // 탭 툴팁·접근성 라벨
///   ),
/// )
/// ```
class EmojiPickerI18n extends StatefulWidget {
  const EmojiPickerI18n({
    super.key,
    required this.search,
    required this.onEmojiSelected,
    this.maxEmojiVersion,
    this.autoDetectVersion = false,
    this.detectingPlaceholder,
    this.theme = const EmojiPickerTheme(),
    this.searchBarConfig = const EmojiSearchBarConfig(),
    this.categoryBarConfig = const EmojiCategoryBarConfig(),
    this.gridConfig = const EmojiGridConfig(),
    this.skinToneConfig = const EmojiSkinToneConfig(),
    this.recentsConfig = const EmojiRecentsConfig(),
  });

  /// 데이터·검색을 담당하는 엔진. 색인 구축 비용이 있으므로
  /// 앱에서 만들어 재사용하는 것을 권장.
  final EmojiSearch search;

  final OnEmojiSelected onEmojiSelected;

  /// 표시할 최대 이모지 버전. 지정하면 [search]를 이 버전으로 다시 걸러 쓴다.
  ///
  /// 이미 [detectMaxEmojiVersion]으로 알아낸 값이 있을 때 넘긴다.
  /// 지정하면 [autoDetectVersion]은 무시된다 (중복 감지 방지).
  final double? maxEmojiVersion;

  /// 켜면 기기가 그릴 수 있는 이모지 버전을 스스로 감지해 □(두부)를 거른다.
  ///
  /// 감지가 끝날 때까지 이모지를 한 개도 그리지 않으므로 □가 잠깐 보였다
  /// 사라지는 깜빡임이 없다. 그동안 격자 자리에 무엇을 둘지는
  /// [detectingPlaceholder]로 정한다 (기본은 빈 공간).
  /// 감지는 보통 한두 프레임 안에 끝나고, 결과는 앱 실행 중에 재사용되므로
  /// 피커를 다시 열 때는 기다림이 아예 없다.
  ///
  /// 검색창·카테고리 바는 기다리는 동안에도 그대로 있어 화면이 흔들리지 않는다.
  ///
  /// 감지에 실패하면 필터 없이 전부 표시한다 (멀쩡한 이모지를 숨기는 것보다
  /// □ 몇 개가 낫다). [search] 원본은 걸러지지 않은 채로 남는다.
  final bool autoDetectVersion;

  /// [autoDetectVersion] 감지가 끝나기를 기다리는 동안 격자 자리에 둘 위젯.
  ///
  /// 기본은 빈 공간이다. 보통 한두 프레임이면 끝나므로, 로딩 표시를 넣으면
  /// 그것대로 깜빡여 보일 수 있다 — 비워두는 쪽을 권한다.
  final Widget? detectingPlaceholder;

  /// 색상 테마. 미지정 필드는 앱 테마([ColorScheme])를 자동으로 따른다.
  final EmojiPickerTheme theme;

  /// 검색창 설정 (표시·위치·문구·아이콘·스타일)
  final EmojiSearchBarConfig searchBarConfig;

  /// 카테고리 바 설정 (표시·위치·아이콘·라벨)
  final EmojiCategoryBarConfig categoryBarConfig;

  /// 격자 설정 (크기·간격·여백·텍스트 스타일)
  final EmojiGridConfig gridConfig;

  /// 피부색 변형 선택 설정
  final EmojiSkinToneConfig skinToneConfig;

  /// 최근 사용 설정 (표시·저장소·보관 개수·문구).
  /// 저장소는 첫 빌드 때 한 번만 읽으므로 도중 교체는 반영되지 않는다.
  final EmojiRecentsConfig recentsConfig;

  /// 앱 실행 중 1회만 하는 버전 감지를 다시 하도록 되돌린다.
  ///
  /// 감지 결과는 기기에서 변하지 않으므로 실제 앱에서는 쓸 일이 없다.
  /// 테스트에서 감지 전 상태를 재현할 때 사용한다.
  @visibleForTesting
  static void debugResetVersionDetection() {
    _EmojiPickerI18nState._sessionDetected = false;
    _EmojiPickerI18nState._sessionVersion = null;
  }

  @override
  State<EmojiPickerI18n> createState() => _EmojiPickerI18nState();
}

class _EmojiPickerI18nState extends State<EmojiPickerI18n> {
  final _queryController = TextEditingController();
  late final PageController _pageController;
  late int _currentPage;
  OverlayEntry? _skinToneOverlay;

  late final RecentEmojiStorage _recentsStorage;
  List<Emoji> _recents = [];

  /// 실제로 화면에 쓰는 엔진 — 버전 필터가 적용된 [EmojiPickerI18n.search].
  /// 필터가 없으면 원본 그대로다.
  late EmojiSearch _search;

  /// 자동 감지로 알아낸 기기 지원 버전 (감지 전/실패 시 null).
  /// [EmojiPickerI18n.search]가 교체돼도 다시 감지하지 않도록 들고 있는다.
  double? _detectedVersion;

  /// 감지가 끝났는지 (실패로 끝난 경우도 포함).
  /// 끝나기 전에는 이모지를 한 개도 그리지 않는다 — □가 잠깐이라도
  /// 보였다 사라지는 깜빡임을 없애기 위해서.
  bool _detectionDone = false;

  /// 감지 결과는 기기에서 변하지 않으므로 앱 실행 중에는 한 번만 감지한다.
  /// 피커를 두 번째로 열 때부터는 기다림 없이 첫 프레임부터 걸러진 화면이 나온다.
  /// (OS 업데이트로 지원 범위가 바뀌면 앱 재시작 시 다시 감지된다)
  static double? _sessionVersion;
  static bool _sessionDetected = false;

  /// 감지를 이만큼 기다려도 안 끝나면 포기하고 전부 표시한다.
  /// 실제로는 한두 프레임이면 끝나지만, 어떤 이유로든 응답이 없을 때
  /// 격자가 영영 비어 있는 상태를 막는 안전장치.
  static const _detectionTimeout = Duration(seconds: 2);

  /// 감지가 끝나기를 기다리는 중인가.
  bool get _awaitingDetection =>
      widget.autoDetectVersion &&
      widget.maxEmojiVersion == null &&
      !_detectionDone;

  /// 그룹 번호 → 탭 기본 아이콘 (아이콘은 언어와 무관해 코드에 둔다)
  static const _groupIcons = <int, IconData>{
    0: Icons.tag_faces, // 웃는 얼굴과 감정
    1: Icons.accessibility, // 사람과 몸
    2: Icons.extension, // 구성 요소 (일반적으로 데이터에 없음)
    3: Icons.pets, // 동물과 자연
    4: Icons.fastfood, // 음식 및 음료
    5: Icons.directions_car, // 여행 및 장소
    6: Icons.sports_soccer, // 액티비티
    7: Icons.lightbulb_outline, // 사물
    8: Icons.emoji_symbols, // 기호
    9: Icons.flag, // 플래그
  };

  bool get _hasRecentsTab => widget.recentsConfig.enabled;

  @override
  void initState() {
    super.initState();
    _applyVersionFilter();
    _detectVersionIfNeeded();

    // 시작 페이지는 스마일리 — 최근 사용은 첫 방문 시 비어 있어서 빈 탭으로
    // 시작하는 것보다 자연스럽다
    _currentPage = _hasRecentsTab ? 1 : 0;
    _pageController = PageController(initialPage: _currentPage);

    // 입력 즉시 재검색 — 엔진이 1ms 미만이라 디바운스 불필요
    _queryController.addListener(() => setState(() {}));

    _recentsStorage =
        widget.recentsConfig.storage ?? const PrefsRecentEmojiStorage();
    if (_hasRecentsTab) {
      _recentsStorage.load().then((chars) {
        if (!mounted) return;
        setState(() {
          // 데이터에 없는 문자열(구버전 잔재 등)은 조용히 걸러낸다
          _recents = chars.map(_search.findByChar).whereType<Emoji>().toList();
        });
      });
    }
  }

  @override
  void didUpdateWidget(covariant EmojiPickerI18n oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.search != oldWidget.search ||
        widget.maxEmojiVersion != oldWidget.maxEmojiVersion) {
      _applyVersionFilter();
    }
    _detectVersionIfNeeded();
  }

  // ---- 이모지 버전 필터 ----

  /// 앱이 준 버전(우선) 또는 감지한 버전으로 엔진을 다시 거른다.
  /// 원본([EmojiPickerI18n.search])은 걸러지지 않은 채로 둔다.
  void _applyVersionFilter() {
    final version = widget.maxEmojiVersion ?? _detectedVersion;
    _search = version == null
        ? widget.search
        : widget.search.withMaxVersion(version);
  }

  /// [EmojiPickerI18n.autoDetectVersion]이 켜져 있고 아직 감지 결과가 없으면
  /// 감지한다. 감지가 끝나면 엔진을 갈아끼우고 다시 그린다.
  void _detectVersionIfNeeded() {
    if (_detectionDone) return;
    // 자동 감지를 안 쓰거나 앱이 값을 직접 줬으면 기다릴 것이 없다
    if (!widget.autoDetectVersion || widget.maxEmojiVersion != null) {
      _detectionDone = true;
      return;
    }
    // 이번 앱 실행에서 이미 감지했으면 그 값을 즉시 쓴다 (기다림 없음)
    if (_sessionDetected) {
      _detectedVersion = _sessionVersion;
      _detectionDone = true;
      _applyVersionFilter();
      return;
    }

    detectMaxEmojiVersion()
        // 감지가 끝나지 않으면 격자가 계속 비어 있게 된다.
        // 기다리다 못하면 필터를 포기하고 전부 보여주는 쪽이 낫다
        .timeout(_detectionTimeout, onTimeout: () => null)
        .then((version) {
          _sessionVersion = version;
          _sessionDetected = true;
          if (!mounted) return;
          setState(() {
            // 감지 실패(null)면 필터 없이 전부 표시한다
            _detectedVersion = version;
            _detectionDone = true;
            _applyVersionFilter();
            // 이미 불러온 최근 사용 목록에도 걸러진 이모지가 남아 있을 수 있다
            _recents = _recents
                .where((e) => _search.findByChar(e.char) != null)
                .toList();
          });
        });
  }

  @override
  void dispose() {
    _removeSkinToneOverlay();
    _queryController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool get _isSearching =>
      widget.searchBarConfig.show && _queryController.text.trim().isNotEmpty;

  // ---- 선택 처리 ----

  void _handleEmojiSelected(Emoji emoji) {
    _recordRecent(emoji);
    widget.onEmojiSelected(emoji);
  }

  /// 최근 사용 기록. 피부색 변형은 기본형으로 저장하고,
  /// 표기 차이를 무시하고 중복을 제거한 뒤 맨 앞에 넣는다.
  void _recordRecent(Emoji emoji) {
    if (!_hasRecentsTab) return;

    final base = _search.findByChar(emoji.char) ?? emoji;
    _recents.removeWhere((e) => sameEmoji(e.char, base.char));
    _recents.insert(0, base);
    if (_recents.length > widget.recentsConfig.limit) {
      _recents.length = widget.recentsConfig.limit;
    }
    _recentsStorage.save([for (final e in _recents) e.char]);

    // 최근 사용 탭을 보고 있는 중에는 순서가 눈앞에서 뒤바뀌지 않게
    // 화면 갱신을 미룬다 (다른 탭에 다녀오면 반영됨)
    if (_currentPage != 0 && mounted) {
      setState(() {});
    }
  }

  // ---- 피부색 오버레이 ----

  void _removeSkinToneOverlay() {
    _skinToneOverlay?.remove();
    _skinToneOverlay = null;
  }

  /// 롱프레스된 셀 바로 위에 기본형 + 피부색 변형들을 가로로 띄운다.
  /// 바깥을 탭하면 닫히고, 변형을 탭하면 선택 콜백 후 닫힌다.
  void _showSkinToneOverlay(Emoji emoji, Rect cellRect) {
    _removeSkinToneOverlay();

    final emojiSize = widget.gridConfig.emojiSize;
    final emojiStyle = (widget.gridConfig.emojiTextStyle ?? const TextStyle())
        .copyWith(fontSize: emojiSize);
    final variants = [emoji.char, ...emoji.skins];
    final cellSize = emojiSize + 16;
    final overlayWidth = variants.length * cellSize + 8;
    final screenWidth = MediaQuery.of(context).size.width;
    final left = (cellRect.center.dx - overlayWidth / 2).clamp(
      4.0,
      screenWidth - overlayWidth - 4,
    );
    final top = (cellRect.top - cellSize - 12).clamp(4.0, double.infinity);

    _skinToneOverlay = OverlayEntry(
      builder: (_) => Positioned(
        left: left,
        top: top,
        child: TapRegion(
          onTapOutside: (_) => _removeSkinToneOverlay(),
          child: Material(
            elevation: 4,
            color: widget.theme.skinToneDialogColor,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final variant in variants)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        _handleEmojiSelected(
                          Emoji(
                            char: variant,
                            group: emoji.group,
                            skins: const [],
                            label: emoji.label,
                            tags: emoji.tags,
                          ),
                        );
                        _removeSkinToneOverlay();
                      },
                      child: SizedBox(
                        width: cellSize,
                        height: cellSize,
                        child: Center(child: Text(variant, style: emojiStyle)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(_skinToneOverlay!);
  }

  // ---- 화면 구성 ----

  @override
  Widget build(BuildContext context) {
    final searchCfg = widget.searchBarConfig;
    final categoryCfg = widget.categoryBarConfig;
    // 검색 중에는 카테고리 바를 숨긴다 (결과 그리드에 자리를 양보)
    final showCategoryBar = categoryCfg.show && !_isSearching;

    final body = Column(
      children: [
        if (searchCfg.show && searchCfg.position == PickerBarPosition.top)
          _buildSearchField(),
        if (showCategoryBar && categoryCfg.position == PickerBarPosition.top)
          _buildCategoryBar(),
        Expanded(
          // 감지가 끝나기 전에는 이모지를 그리지 않는다 — 한 개라도 그리면
          // □가 보였다 사라지는 깜빡임이 생긴다 (보통 한두 프레임)
          child: _awaitingDetection
              ? (widget.detectingPlaceholder ?? const SizedBox.expand())
              : (_isSearching ? _buildSearchResults() : _buildCategoryPages()),
        ),
        if (showCategoryBar && categoryCfg.position == PickerBarPosition.bottom)
          _buildCategoryBar(),
        if (searchCfg.show && searchCfg.position == PickerBarPosition.bottom)
          _buildSearchField(),
      ],
    );
    final background = widget.theme.backgroundColor;
    return background == null
        ? body
        : ColoredBox(color: background, child: body);
  }

  Color get _placeholderColor =>
      widget.theme.placeholderColor ?? Theme.of(context).disabledColor;

  Widget _buildSearchField() {
    final cfg = widget.searchBarConfig;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: cfg.padding,
      child: TextField(
        controller: _queryController,
        style: cfg.textStyle ?? const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: cfg.hintText,
          hintStyle: cfg.hintStyle,
          prefixIcon: cfg.searchIcon,
          suffixIcon: _isSearching
              ? IconButton(
                  icon: cfg.clearIcon,
                  tooltip: 'Clear',
                  onPressed: _queryController.clear,
                )
              : null,
          filled: true,
          fillColor:
              widget.theme.searchFieldColor ?? scheme.surfaceContainerHighest,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          // 모바일 키보드 검색창처럼 테두리 없는 알약 모양
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBar() {
    final cfg = widget.categoryBarConfig;
    final groups = _search.groups;
    final selectedColor =
        widget.theme.selectedTabColor ?? Theme.of(context).colorScheme.primary;
    final unselectedColor =
        widget.theme.unselectedTabColor ?? Theme.of(context).disabledColor;

    Widget tab({
      required int pageIndex,
      required IconData icon,
      String? tooltip,
    }) {
      final selected = pageIndex == _currentPage;
      return Expanded(
        child: IconButton(
          onPressed: () => _onCategoryTap(pageIndex),
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          style: IconButton.styleFrom(
            // 선택된 탭은 은은한 원형 배경으로 표시
            backgroundColor: selected
                ? selectedColor.withValues(alpha: 0.12)
                : Colors.transparent,
          ),
          icon: Icon(
            icon,
            size: cfg.iconSize,
            color: selected ? selectedColor : unselectedColor,
          ),
        ),
      );
    }

    IconData iconOfGroup(int group) =>
        cfg.icons?[group] ?? _groupIcons[group] ?? Icons.emoji_emotions;

    final offset = _hasRecentsTab ? 1 : 0;
    return Row(
      children: [
        if (_hasRecentsTab)
          tab(
            pageIndex: 0,
            icon: cfg.recentsIcon,
            tooltip: widget.recentsConfig.label,
          ),
        for (var i = 0; i < groups.length; i++)
          tab(
            pageIndex: i + offset,
            icon: iconOfGroup(groups[i]),
            tooltip: cfg.labels != null && groups[i] < cfg.labels!.length
                ? cfg.labels![groups[i]]
                : null,
          ),
      ],
    );
  }

  void _onCategoryTap(int pageIndex) {
    _pageController.jumpToPage(pageIndex);
    setState(() => _currentPage = pageIndex);
  }

  Widget _buildCategoryPages() {
    final groups = _search.groups;
    final offset = _hasRecentsTab ? 1 : 0;

    return PageView.builder(
      controller: _pageController,
      itemCount: groups.length + offset,
      onPageChanged: (index) => setState(() => _currentPage = index),
      itemBuilder: (context, index) {
        if (_hasRecentsTab && index == 0) {
          return EmojiGrid(
            key: const ValueKey('recents'),
            emojis: _recents,
            onEmojiSelected: _handleEmojiSelected,
            onEmojiLongPressed: widget.skinToneConfig.enabled
                ? _showSkinToneOverlay
                : null,
            longPressDelay: widget.skinToneConfig.longPressDelay,
            config: widget.gridConfig,
            emptyPlaceholder: Text(
              widget.recentsConfig.emptyText,
              style: TextStyle(color: _placeholderColor),
            ),
          );
        }
        final group = groups[index - offset];
        return EmojiGrid(
          key: ValueKey(group),
          emojis: _search.emojisOfGroup(group),
          onEmojiSelected: _handleEmojiSelected,
          onEmojiLongPressed: widget.skinToneConfig.enabled
              ? _showSkinToneOverlay
              : null,
          longPressDelay: widget.skinToneConfig.longPressDelay,
          config: widget.gridConfig,
        );
      },
    );
  }

  Widget _buildSearchResults() {
    return EmojiGrid(
      emojis: _search.search(_queryController.text.trim()),
      onEmojiSelected: _handleEmojiSelected,
      onEmojiLongPressed: widget.skinToneConfig.enabled
          ? _showSkinToneOverlay
          : null,
      longPressDelay: widget.skinToneConfig.longPressDelay,
      config: widget.gridConfig,
      emptyPlaceholder: Text(
        widget.searchBarConfig.noResultsText,
        style: TextStyle(
          fontSize: widget.gridConfig.emojiSize,
          color: _placeholderColor,
        ),
      ),
    );
  }
}
