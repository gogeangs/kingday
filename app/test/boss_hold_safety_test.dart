// 0.0.12 기획 검토 3번: 「성주를 놓쳤어요」 창은 성주마다 한 번(강해지면 다시) · 옛 저장(d 없음)도 읽힘
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/boss_ready.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/state.dart';

void main() {
  final saves = (jsonDecode(File('test/fixtures/web_parity.json').readAsStringSync()) as Map<String, dynamic>)['saves'] as Map<String, dynamic>;
  GameCalc mk() {
    final now = DateTime(2026, 12, 6).millisecondsSinceEpoch;
    return GameCalc(GameState.hydrate(jsonDecode(jsonEncode(saves.values.first)) as Map<String, dynamic>, now, GameCalc.rankIdxOf), clock: () => now);
  }

  test('첫 패배는 창 없음, 두 번째에 창, 강해지기 전 세 번째는 창 없음', () {
    final c = mk(), st = c.fightSt();
    expect(c.bossLossRec(50, 100, 0).show, isFalse);
    expect(c.bossLossRec(50, 100, 0).show, isTrue);
    expect(c.bossLossRec(50, 100, 0).show, isFalse);
    expect(c.blS(st)!.n, 3);
  });

  test('화력이 오르면 다음 패배 때 창을 다시 띄움', () {
    final c = mk();
    c.bossLossRec(50, 100, 0);
    c.bossLossRec(50, 100, 0);
    final up = c.s.raw['up'] as Map;
    up['atk'] = ((up['atk'] as num?) ?? 0) + 50;
    expect(c.bossLossRec(50, 100, 0).show, isTrue);
  });

  test('옛 저장 {n, k}만 있어도 창이 뜸', () {
    final c = mk(), st = c.fightSt();
    c.s.raw['bossLoss'] = <String, dynamic>{'$st': <String, dynamic>{'n': 4, 'k': 1}};
    expect(c.bossLossRec(50, 100, 0).show, isTrue);
  });
}
