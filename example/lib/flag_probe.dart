// 실험용 임시 진입점 — 배포 전 삭제할 것 (.pubignore로 배포에서는 제외해둠).
//
// 목적: 국기가 폭 방식(방법 C)의 사각지대인지 실제로 확인한다.
// 국기는 "그림"이 아니라 "지역 표시 문자 2개"라, 못 그리면 □가 아니라 CQ 같은
// 글자로 대체된다 → 폭이 정상 이모지와 비슷해 폭 판정을 빠져나갈 수 있다.
//
// 데이터의 국기 259개 중 버전 16.0은 🇨🇶 하나뿐(나머지 ≤4.0). 즉 이 기기(13.1)에서
// 버전 방식이 숨기는 국기도 🇨🇶 하나. 그게 화면에 어떻게 뜨는지 눈으로 봐야 방침을 정한다.
//
// 실행: flutter run -d <기기> -t lib/flag_probe.dart
//
// 볼 것:
//   ① 🇨🇶(16.0)가 화면에서 국기로 그려지나, CQ 글자로 뜨나, □로 뜨나?
//      - 국기로 그려지면 → S10이 지원함 → 버전 방식이 괜히 숨긴 것(폭 방식이 옳음)
//      - CQ/□로 뜨면 → 못 그림 → 폭 방식이 이걸 놓치는 게 맞음(사각지대 확정)
//   ② 그 폭이 정상 국기(🇰🇷 등)와 얼마나 다른가 — 폭으로 구분할 여지가 있나?
import 'dart:io';

import 'package:flutter/material.dart';

const _tofuSample = '\u{F0000}'; // 반드시 □가 되는 미존재 코드포인트
const _ref = 24.0;

/// 비교용 국기 표본: 버전과 함께.
const _flags = <String, String>{
  '🇨🇶 Sark (16.0, 의심)': '🇨🇶',
  '🇺🇳 UN (4.0)': '🇺🇳',
  '🇰🇷 Korea (0.6)': '🇰🇷',
  '🇺🇸 USA (0.6)': '🇺🇸',
  '🇯🇵 Japan (0.6)': '🇯🇵',
  '🇬🇧 UK (0.6)': '🇬🇧',
  '🇩🇪 Germany (0.6)': '🇩🇪',
  '🇫🇷 France (0.6)': '🇫🇷',
};

double _width(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontSize: _ref),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.width;
}

void main() => runApp(const _FlagProbeApp());

class _FlagProbeApp extends StatelessWidget {
  const _FlagProbeApp();

  @override
  Widget build(BuildContext context) {
    final tofuW = _width(_tofuSample);
    final normalW = _width('😀');
    final lines = <String>[
      '기준: □ 폭 ${tofuW.toStringAsFixed(1)} / 정상(😀) 폭 ${normalW.toStringAsFixed(1)}',
      '',
    ];
    for (final e in _flags.entries) {
      lines.add(
        '${e.key.padRight(24)} 폭 ${_width(e.value).toStringAsFixed(1)}',
      );
    }
    final report = lines.join('\n');
    debugPrint(report);
    File(
      '${Directory.systemTemp.path}/flag_probe_result.txt',
    ).writeAsStringSync(report);

    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('국기 렌더링 확인')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '각 국기가 진짜 국기로 그려지는지, CQ 같은 글자/□로 뜨는지 눈으로 확인.\n'
              '맨 위 🇨🇶(16.0)가 핵심.\n'
              '□ 폭 ${tofuW.toStringAsFixed(1)} · 정상 폭 ${normalW.toStringAsFixed(1)}',
              style: const TextStyle(fontSize: 14),
            ),
            const Divider(height: 32),
            for (final e in _flags.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    // 큼직하게 그려서 국기 그림/글자를 눈으로 구분
                    SizedBox(
                      width: 80,
                      child: Text(
                        e.value,
                        style: const TextStyle(fontSize: 40),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${e.key}\n폭 ${_width(e.value).toStringAsFixed(1)}',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
