// 실험용 임시 진입점 — 배포 전 삭제할 것 (.pubignore로 배포에서는 제외해둠).
//
// 목적: "그려서 픽셀을 읽는" 비동기 감지 대신, "글자 폭만 재는" 동기 판정으로
// □(두부)를 구분할 수 있는가? 가능하면 첫 프레임에서 바로 필터링할 수 있어
// 대기·타임아웃·빈 화면이 전부 사라진다. (docs/research_version_filter_strategies.md 3절)
//
// 실행: flutter run -d <기기> -t lib/width_probe.dart
//
// 검증 항목:
//   A. 크기별 분리 — 작은 크기에서도 □와 정상의 폭 간격이 유지되는가
//      (감지는 표시 크기와 무관하게 고정 기준 크기로 하지만, 그 기준을
//       몇으로 잡아야 안전한지 알려면 필요)
//   B. 쪼개진 조합 — 못 그리는 ZWJ 조합(🙂‍↔️ 등)은 □가 아니라 구성요소로
//      쪼개져 "정상의 2배 폭"으로 그려질 수 있다. □ 폭만 찾으면 놓친다 ← 핵심 구멍
//   C. 버전 방식과 교차검증 — 폭 판정 결과 vs .version 기반 판정. 서로 어긋나는
//      이모지(놓침·오탐)가 있는가. "폭이 더 정확하다"는 주장 확인
//   D. 피부색 변형도 폭으로 걸러지는가
import 'dart:io';

import 'package:emoji_picker_i18n/emoji_picker_i18n.dart';
import 'package:emoji_picker_i18n/locales/en.dart';
import 'package:flutter/material.dart';

/// 폰트에 확실히 없는 코드포인트들 — 반드시 □로 그려진다.
/// 이 폭이 곧 "이 기기에서 □의 폭"이라 기준자로 쓸 수 있다.
const _missing = {
  'PUA-A U+F0000': '\u{F0000}',
  'PUA-B U+100000': '\u{100000}',
  'unassigned U+0870': '\u{0870}',
  'unassigned U+2FFFE': '\u{2FFFE}',
};

double _width(String text, double size) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(fontSize: size),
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
  List<String> _tofu = const [];
  List<String> _wide = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  void _log(String line) {
    _lines.add(line);
    debugPrint(line);
  }

  Future<void> _run() async {
    final search = EmojiSearch(common: kEmojiCommon, locales: [kEmojiLocaleEn]);
    final all = search.emojis;

    // ── A. 크기별 분리 ────────────────────────────────────────────────
    // 각 크기에서 □ 폭과, □가 아닌 이모지 중 □에 가장 가까운 폭의 간격을 본다.
    // 간격이 클수록 안전. 작은 크기에서 무너지면 그 크기는 기준으로 못 쓴다.
    _log('=== A. 크기별 □ vs 정상 분리 ===');
    _log('size │ □폭    │ 정상(최빈) │ □에 가장 가까운 정상과의 간격');
    for (final size in [12.0, 14.0, 18.0, 24.0, 32.0, 48.0]) {
      final tofuW = _width(_missing.values.first, size);
      final widths = [for (final e in all) _width(e.char, size)];
      // 최빈값(정상 폭)
      final hist = <String, int>{};
      for (final w in widths) {
        final k = w.toStringAsFixed(1);
        hist[k] = (hist[k] ?? 0) + 1;
      }
      final mode = hist.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      // □로 분류되지 않을 이모지 중 □ 폭에 가장 가까운 것과의 간격
      var minGap = double.infinity;
      for (final w in widths) {
        final gap = (w - tofuW).abs();
        if (gap > 0.5 && gap < minGap) minGap = gap;
      }
      _log(
        '${size.toStringAsFixed(0).padLeft(4)} │ '
        '${tofuW.toStringAsFixed(1).padLeft(6)} │ '
        '${mode.padLeft(9)} │ ${minGap.toStringAsFixed(1)}',
      );
    }

    // ── 기준 크기 24로 본격 분류 ──────────────────────────────────────
    const ref = 24.0;
    final tofuW = _width(_missing.values.first, ref);
    // □ 폭 자체가 4종 코드포인트에서 일치하는가 (기준자 신뢰성)
    _log('');
    _log('=== □ 폭 일치 확인 (기준자 신뢰성) ===');
    for (final e in _missing.entries) {
      _log('  ${e.key}: ${_width(e.value, ref).toStringAsFixed(3)}');
    }

    final normalW = ref; // 정상 이모지 = 약 1em
    final tofu = <String>[]; // □ 폭과 일치 → 미지원 단일
    final wide = <String>[]; // 정상의 1.4배 초과 → 쪼개진 조합(미지원)
    for (final e in all) {
      final w = _width(e.char, ref);
      if ((w - tofuW).abs() < 0.5) {
        tofu.add(e.char);
      } else if (w > normalW * 1.4) {
        wide.add(e.char);
      }
    }

    // ── B. 쪼개진 조합 ────────────────────────────────────────────────
    _log('');
    _log('=== B. 쪼개진 조합(정상의 1.4배 초과) ===');
    _log('  개수: ${wide.length}');
    _log('  예시: ${wide.take(20).join(" ")}');
    _log('  (□ 폭만 봤다면 이만큼 놓쳤을 것 — 화면 하단 grid로 확인)');

    // ── C. 버전 방식과 교차검증 ───────────────────────────────────────
    final deviceVersion = await detectMaxEmojiVersion();
    _log('');
    _log('=== C. 폭 판정 vs 버전 판정 ===');
    _log('  detectMaxEmojiVersion() → $deviceVersion');
    final widthHidden = {...tofu, ...wide};
    final versionHidden = deviceVersion == null
        ? <String>{}
        : {
            for (final e in all)
              if (e.version > deviceVersion) e.char,
          };
    _log(
      '  폭 방식이 숨김: ${widthHidden.length}개 '
      '(□ ${tofu.length} + 쪼개짐 ${wide.length})',
    );
    _log('  버전 방식이 숨김: ${versionHidden.length}개');

    // 폭은 숨기는데 버전은 안 숨김 = 버전 방식이 놓치던 것 (폭이 더 정확한 근거)
    final onlyWidth = widthHidden.difference(versionHidden);
    // 버전은 숨기는데 폭은 안 숨김 = 폭 방식이 놓친 것 (위험 — 확인 필요)
    final onlyVersion = versionHidden.difference(widthHidden);
    _log(
      '  폭만 숨김(버전은 통과): ${onlyWidth.length}개  ${onlyWidth.take(15).join(" ")}',
    );
    _log(
      '  버전만 숨김(폭은 통과): ${onlyVersion.length}개  ${onlyVersion.take(15).join(" ")}',
    );
    _log('  → "버전만 숨김"에 실제로 화면에서 멀쩡히 보이는 게 있으면 폭 방식이 옳고,');
    _log('    □·깨짐으로 보이는 게 있으면 폭 방식이 그걸 놓친 것(구멍)');

    // ── D. 피부색 변형 ────────────────────────────────────────────────
    var skinTotal = 0;
    var skinTofu = 0;
    final skinSamples = <String>[];
    for (final e in all) {
      for (final skin in e.skins) {
        skinTotal++;
        final w = _width(skin, ref);
        if ((w - tofuW).abs() < 0.5 || w > normalW * 1.4) {
          skinTofu++;
          if (skinSamples.length < 20) skinSamples.add(skin);
        }
      }
    }
    _log('');
    _log('=== D. 피부색 변형 ===');
    _log('  전체 변형 $skinTotal개 중 □·깨짐 판정 $skinTofu개');
    if (skinSamples.isNotEmpty) _log('  예시: ${skinSamples.join(" ")}');

    File(
      '${Directory.systemTemp.path}/width_probe_result.txt',
    ).writeAsStringSync(_lines.join('\n'));
    _log('');
    _log('saved → ${Directory.systemTemp.path}/width_probe_result.txt');

    if (tofu.isEmpty && wide.isEmpty) {
      exit(0); // 전부 지원하는 기기 → 화면 확인 불필요
    }
    setState(() {
      _tofu = tofu;
      _wide = wide;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('폭 판정 검증')),
        body: (_tofu.isEmpty && _wide.isEmpty)
            ? const Center(child: Text('probing…'))
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _section('① □ 폭으로 잡은 ${_tofu.length}개 — 전부 □여야 성공', _tofu),
                  const SizedBox(height: 20),
                  _section(
                    '② 쪼개짐으로 잡은 ${_wide.length}개 — 전부 깨져 보여야 함\n'
                    '(□ 폭만 봤다면 놓쳤을 것들)',
                    _wide,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _section(String title, List<String> emojis) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          children: [
            for (final e in emojis)
              SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Text(e, style: const TextStyle(fontSize: 26)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
