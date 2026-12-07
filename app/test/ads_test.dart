// 보상형 광고 (0.0.12 다시 넣음 — claude/PLAN_광고_재도입.md): 하루 횟수 · 날짜 바뀌면 새로 · 옛 저장 읽기 · 자리별 보상
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/battle/sim.dart';
import 'package:kingday/core/actions.dart';
import 'package:kingday/core/ads_def.dart';
import 'package:kingday/core/attendance.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/challenge.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/rng.dart';
import 'package:kingday/core/state.dart';
import 'package:kingday/core/village.dart';

int kst(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h - 9).millisecondsSinceEpoch;

void main() {
  var now = kst(2027, 1, 3);
  GameCalc calcFor(Map<String, dynamic> save) => GameCalc(GameState.hydrate(jsonDecode(jsonEncode(save)) as Map<String, dynamic>, now, GameCalc.rankIdxOf), clock: () => now);
  Map<String, dynamic> base([Map<String, dynamic>? x]) => {
        'gold': 1e9, 'stage': 30, 'best': 30, 'started': true, 'joined': {'bron': true, 'haral': true, 'riel': true, 'margo': true},
        'bld': {'chapel': 3, 'farm': 3, 'inn': 3}, ...?x
      };

  setUp(() {
    now = kst(2027, 1, 3);
    EvClock.skew = 0;
    EvClock.rows = null;
    EvClock.demo = null;
  });

  test('하루 횟수는 광고가 있던 때 값 · 날짜가 바뀌면 다시', () {
    final c = calcFor(base());
    expect({for (final d in adDefs.values) d.k: d.n}, {'retry': 5, 'spd': 4, 'farm': 2, 'offline': 2, 'att': 2, 'dun': 1, 'bless': 1});
    expect(adOfflineMul, 1.5, reason: '기획 12-08: 방치 보상 광고는 ×1.5 (이삭 2배는 그대로)');
    for (var i = 0; i < 5; i++) {
      c.adCount('retry');
    }
    expect(c.adLeft('retry'), 0);
    expect(c.adLeft('spd'), 4);
    now += 864e5.toInt();
    expect(c.adLeft('retry'), 5);
  });

  test('0.0.11 저장(광고 칸 없음 · ads2 없음)도 오류 없이 읽히고, 옛 광고 흔적은 한 번만 지움', () {
    final c = calcFor(base({'daily': {'d': 'x', 'ad': {'retry': 3}}, 'adSpd': 9e15}));
    expect(c.s.raw['ads2'], 1);
    expect(c.s.raw.containsKey('adSpd'), isFalse);
    expect(c.adLeft('retry'), 5);
    // 0.0.12에서 저장한 것(ads2 있음)은 광고 x3 시간을 그대로 둠
    final c2 = calcFor(base({'ads2': 1, 'adSpd': 9e15, 'adDay': {'d': c.today(), 'retry': 2}}));
    expect(c2.s.raw['adSpd'], 9e15);
    expect(c2.adLeft('retry'), 3);
    // 망가진 광고 칸
    final c3 = calcFor(base({'ads2': 1, 'adDay': 'abc'}));
    expect(c3.adLeft('dun'), 1);
  });

  test('던전 입장권 +1 · 축복 한 번 더는 그날만', () {
    final c = calcFor(base());
    final dl = c.dunLeft();
    c.dunDay()['ad'] = 1;
    expect(c.dunLeft(), dl + 1);
    final bl = c.blessLeft();
    c.blessDay()['ad'] = 1;
    expect(c.blessLeft(), bl + 1);
    now += 864e5.toInt();
    expect(c.dunLeft(), dl);
    expect(c.blessLeft(), bl);
  });

  test('신년축제 윷 1번 더 (하루 1번)', () {
    final c = calcFor(base({'stage': 20, 'best': 20}));
    const id = 'newyear2027';
    expect(c.evAdCan(id, 'yut'), isTrue);
    final y = c.evToday(c.evS(id))['yut'] as Map, n0 = y['n'] as num;
    c.evAdGive(id, 'yut');
    expect(y['n'], n0 + 1);
    expect(c.evAdCan(id, 'yut'), isFalse);
    now += 864e5.toInt();
    expect(c.evAdCan(id, 'yut'), isTrue);
  });

  test('출석 광고 2배: 받은 판만 · 판마다 하루 1번', () {
    final c = calcFor(base());
    final a = GameActions(c, rng: Mulberry32(1));
    final t = c.today();
    expect(a.attAdDo(t, 'w'), isNull, reason: '받기 전에는 없음');
    a.attDo(t, 'w');
    final rows = a.attAdDo(t, 'w');
    expect(rows, isNotNull);
    expect(rows!.every((r) => r.again), isTrue);
    expect(a.attAdDo(t, 'w'), isNull, reason: '두 번째는 없음');
  });

  test('광고 보고 다시 도전: 그 성주전만 공격력 +30%, 지면 꺼짐', () {
    final c = calcFor(base());
    final b = BattleSim(c, rng: Mulberry32(3), gobT: 1e9)..syncParty();
    final atk0 = c.stats('bron').atk;
    b.retryBoss(c.s.stage);
    expect(c.stats('bron').atk / atk0, closeTo(1.3, 1e-9));
    expect(c.s.wave, 10);
    b.resetFight('졌다');
    expect(c.stats('bron').atk, closeTo(atk0, 1e-9));
  });
}
