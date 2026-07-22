// 실험용 임시 진입점 — 배포 전 삭제할 것 (.pubignore로 배포에서는 제외해둠).
//
// 목적: "그려서 픽셀을 읽는" 비동기 감지 대신, "글자 폭만 재는" 동기 판정으로
// □(두부)를 구분할 수 있는가? 가능하면 첫 프레임에서 바로 필터링할 수 있어
// 대기·타임아웃·빈 화면이 전부 사라진다. (docs/research_version_filter_strategies.md 3절)
//
// 실행: flutter run -d <기기> -t lib/width_probe.dart
//
// macOS 결과(2026-07-23): □ 폭 26.402 / 멀쩡한 이모지 24.0 이하 / 겹침 0개 / 1906개 58ms
// → 다만 macOS는 전 이모지를 지원하는 기기라, "진짜 못 그리는 이모지가 □ 폭으로
//   나오는가"는 확인하지 못했다. 그것을 보려고 구형 안드로이드에서 다시 돌린다.
//
// 갤럭시 S10(Android 12)에서 볼 것:
//   ① 실제로 □로 보이는 이모지가 미존재 글자와 같은 폭인가
//   ② 그 목록에 멀쩡한 이모지가 섞이지 않았는가  ← 가장 중요 (오탐 = 잘못 숨김)
//   ③ 측정 소요 시간
import 'dart:io';

import 'package:emoji_picker_i18n/emoji_picker_i18n.dart';
import 'package:emoji_picker_i18n/locales/en.dart';
import 'package:flutter/material.dart';

const _fontSize = 24.0;

/// 폰트에 확실히 없는 코드포인트들 — 반드시 □로 그려진다.
/// 이 폭이 곧 "이 기기에서 □의 폭"이라 기준자로 쓸 수 있다.
const _missing = {
  'PUA-A U+F0000': '\u{F0000}',
  'PUA-B U+100000': '\u{100000}',
  'unassigned U+0870': '\u{0870}',
  'unassigned U+2FFFE': '\u{2FFFE}',
};

double _width(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontSize: _fontSize),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.width;
}

void main() => runApp(const _ProbeApp());

class _ProbeApp extends StatefulWidget {
  const _ProbeApp();

  @override
  State<_ProbeApp> createState() => _ProbeAppState();
}

class _ProbeAppState extends State<_ProbeApp> {
  final _lines = <String>[];
  List<String> _suspects = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  void _log(String line) {
    _lines.add(line);
    debugPrint(line);
  }

  void _run() {
    _log('--- 확실히 없는 글자(=□)의 폭 ---');
    for (final e in _missing.entries) {
      _log('${e.key}: ${_width(e.value).toStringAsFixed(3)}');
    }

    final search = EmojiSearch(common: kEmojiCommon, locales: [kEmojiLocaleEn]);
    final sw = Stopwatch()..start();
    final widths = {for (final e in search.emojis) e.char: _width(e.char)};
    sw.stop();
    _log('');
    _log('--- 이모지 ${search.emojis.length}개 폭 측정 ---');
    _log(
      '소요: ${sw.elapsedMilliseconds}ms '
      '(개당 ${(sw.elapsedMicroseconds / search.emojis.length).toStringAsFixed(1)}us)',
    );

    final histogram = <String, int>{};
    for (final w in widths.values) {
      final key = w.toStringAsFixed(1);
      histogram[key] = (histogram[key] ?? 0) + 1;
    }
    final sorted = histogram.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _log('폭 분포 (많은 순 상위 12):');
    for (final e in sorted.take(12)) {
      _log('  폭 ${e.key} → ${e.value}개');
    }

    // 핵심 판정: □ 폭과 같은 이모지 = 이 기기가 못 그리는 이모지(로 추정)
    final tofu = _width(_missing.values.first);
    final suspects = [
      for (final e in widths.entries)
        if ((e.value - tofu).abs() < 0.5) e.key,
    ];
    _log('');
    _log('□ 폭($tofu)과 같은 이모지: ${suspects.length}개');
    _log('  → 아래 화면에 그려진 것들이 진짜 □인지 눈으로 확인할 것');

    _log('');
    _log('--- 참고: 단일 vs 조합 폭 ---');
    for (final s in ['😀', '🫩', '🙂‍↔️', '😶‍🌫️', '🧑‍🦰', '👨‍👩‍👧‍👦']) {
      _log('  $s : ${_width(s).toStringAsFixed(3)}');
    }

    File(
      '${Directory.systemTemp.path}/width_probe_result.txt',
    ).writeAsStringSync(_lines.join('\n'));
    _log('');
    _log('saved → ${Directory.systemTemp.path}/width_probe_result.txt');

    // macOS처럼 전부 지원하는 기기면 목록이 비어 자동 종료,
    // 구형 안드로이드면 눈으로 확인해야 하므로 화면에 띄운다
    if (suspects.isEmpty) {
      exit(0);
    }
    setState(() => _suspects = suspects);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: Text(
            _suspects.isEmpty ? 'probing…' : '□ 의심 ${_suspects.length}개',
          ),
        ),
        body: _suspects.isEmpty
            ? const Center(child: Text('probing…'))
            : Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      '아래가 전부 □로 보이면 판정 성공.\n'
                      '멀쩡한 이모지가 섞여 있으면 이 방식은 쓸 수 없다.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      padding: const EdgeInsets.all(8),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 44,
                          ),
                      itemCount: _suspects.length,
                      itemBuilder: (_, i) => Center(
                        child: Text(
                          _suspects[i],
                          style: const TextStyle(fontSize: 28),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
