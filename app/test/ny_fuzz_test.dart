// 신년축제 무작위 시험 (0.0.12): 망가진 신년축제 저장 + 날짜를 앞뒤로 옮기며(12/28~2/10 · 1/1 첫날·상점만·설날 포함)
// 윷·복주머니·출석·상점·첫날 선물·설날·전투·방치를 수천 번. 멈추지 않고, 윷·복주머니·말 칸·한도가 늘 바른 범위여야 한다.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/actions.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/js.dart';
import 'package:kingday/core/rng.dart';
import 'package:kingday/core/state.dart';

int kst(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h - 9).millisecondsSinceEpoch;

const _id = 'newyear2027';
final Map<String, Map<String, dynamic>> _bad = {
  '정상': {},
  '윷 칸이 글자': {'evs': {_id: {'yut': 'x', 'bok': 5}}},
  '윷 칸이 목록': {'evs': {_id: {'yut': [], 'bok': []}}},
  '말이 없는 칸': {'evs': {_id: {'yut': {'pos': 'zz', 'rt': 'q', 'n': 3}}}},
  '말 칸이 숫자': {'evs': {_id: {'yut': {'pos': 7, 'rt': 1}}}},
  '윷·바퀴 음수': {'evs': {_id: {'yut': {'n': -5, 'laps': -2, 'bat': -9, 'kc': -100, 'shop': -3}}}},
  '윷·바퀴 아주 큼': {'evs': {_id: {'yut': {'n': 1e12, 'laps': 1e9}, 'bok': {'n': 1e15}}}},
  '윷 소수·글자': {'evs': {_id: {'yut': {'n': 2.7, 'laps': '4', 'kc': 'x'}, 'bok': {'n': '3', 'free': 9}}}},
  '첫날 선물 칸 이상': {'evs': {_id: {'first': 'yes'}}},
  '출석 음수': {'evs': {_id: {'att': {'cnt': -3, 'last': 4}}}},
  '상점 기록 이상': {'evs': {_id: {'shop': {'yut': 99, 'mong': -1, 'frame': 'y', 'x': {}}}}},
  '미래를 본 기록': {'evs': {_id: {'hi': 99991231}}},
  '설날 칸 이상': {'seol': 'x'},
  '설날 날짜 칸 이상': {'seol': {'d': [], 'hi': 'z'}},
  '몽글이 카드·별 이상': {'cards': {'mong': -30}, 'rec': {'mong': 99}},
};

void main() {
  setUp(() {
    EvClock.skew = 0;
    EvClock.rows = null;
    EvClock.demo = null;
  });

  for (final b in _bad.entries) {
    test('신년축제 망가진 저장 + 날짜 앞뒤로 · ${b.key}', () {
      for (var seed = 1; seed <= 5; seed++) {
        final r = Mulberry32(seed * 104729 + b.key.length);
        var now = kst(2026, 12, 30);
        final save = <String, dynamic>{
          'gold': 1e9, 'gem': 500, 'stage': 30, 'best': 31, 'started': true,
          'joined': {'bron': true, 'haral': true, 'riel': true, 'margo': true},
          ...jsonDecode(jsonEncode(b.value)) as Map<String, dynamic>,
        };
        final c = GameCalc(GameState.hydrate(save, now, GameCalc.rankIdxOf), clock: () => now);
        final a = GameActions(c, rng: Mulberry32(seed));
        final e = evts[_id]!;
        final where = '${b.key} #$seed';
        for (var i = 0; i < 500; i++) {
          final p = r.next();
          if (p < .55) {
            now += (r.next() * 8 * 3600000).floor();
          } else if (p < .7) {
            now -= (r.next() * 3 * 86400000).floor();
          } else if (p < .76) {
            now += (r.next() * 15 * 86400000).floor();
          }
          if (now > kst(2027, 2, 10) || now < kst(2026, 12, 28)) now = kst(2026, 12, 28 + (r.next() * 44).floor());
          switch ((r.next() * 14).floor()) {
            case 0:
              c.evKill((r.next() * 150).floor());
            case 1:
              c.evIdle(r.next() * 20000);
            case 2:
              a.yutDaily(e);
            case 3:
              a.evAttClaim(_id);
            case 4:
              a.bokGo(_id, 'free');
            case 5:
              a.bokGo(_id, r.next() < .5 ? 'one' : 'all');
            case 6:
              a.yutGo(_id, false);
            case 7:
              a.yutGo(_id, true);
            case 8:
              final it = e.shop[(r.next() * e.shop.length).floor()];
              c.evS(_id)['sf'] = asNum(c.evS(_id)['sf']) + 300;
              a.evBuy(_id, it.k);
            case 9:
              a.evFirstTake(_id);
            case 10:
              a.seolTake();
            case 11:
              c.evClean();
            case 12:
              c.evDot(e);
              c.goldRate();
              c.idleGold(3600);
            default:
              final y = c.evS(_id)['yut'] as Map;
              y['n'] = asNum(y['n']) + (r.next() * 6).floor();
          }
          // 늘 바른 범위
          expect(() => jsonEncode(c.s.raw), returnsNormally, reason: '$where: JSON');
          if (asMap(c.s.raw['evs'])?[_id] is Map) {
            final x = c.evS(_id), y = x['yut'] as Map, bk = x['bok'] as Map;
            expect(asNum(y['n']), inInclusiveRange(0, 1e7), reason: '$where: 윷 ${y['n']}');
            expect(asNum(bk['n']), inInclusiveRange(0, 1e7), reason: '$where: 복주머니');
            expect(yutCells.containsKey(y['pos']), isTrue, reason: '$where: 말 칸 ${y['pos']}');
            expect(const ['', 'a', 'b'].contains(y['rt']), isTrue, reason: '$where: 대각선');
            expect(asNum(y['bat']), inInclusiveRange(0, e.yut!.cap), reason: '$where: 오늘 사냥 윷');
            expect(asNum((x['att'] as Map)['cnt']), inInclusiveRange(0, e.att.length), reason: '$where: 출석');
            expect(asNum((x['day'] as Map)['bat']), inInclusiveRange(0, 100), reason: '$where: 오늘 전투 등불');
            for (final it in e.shop) {
              expect(c.evShopLeft(e, it), inInclusiveRange(0, it.lim), reason: '$where: 상점 ${it.k}');
            }
          }
          expect(c.s.gem, greaterThanOrEqualTo(0), reason: '$where: 이삭');
          expect(c.evGoldMul(), anyOf(1, 1.3));
        }
      }
    });
  }

  test('윷 확률: 10만 번 던져 도 25 · 개 37.5 · 걸 25 · 윷 6.25 · 모 6.25% (±0.5)', () {
    final r = Mulberry32(2027), n = <String, int>{};
    for (var i = 0; i < 100000; i++) {
      var flat = 0;
      for (var k = 0; k < 4; k++) {
        if (r.next() < .5) flat++;
      }
      n[yutRes[flat].n] = (n[yutRes[flat].n] ?? 0) + 1;
    }
    for (final q in yutRes) {
      expect((n[q.n] ?? 0) / 1000, closeTo(q.p, .5), reason: q.n);
    }
  });

  test('윷판: 바깥 한 바퀴 20칸 · 모서리 지름길 · 왼쪽 아래 모서리는 지름길 없음', () {
    expect(yutMove('o0', '', 5).path, ['o1', 'o2', 'o3', 'o4', 'o5']);
    expect(yutMove('o5', '', 3).path, ['a1', 'a2', 'c']);
    expect(yutMove('c', 'a', 3).path, ['b3', 'b4', 'END'], reason: '가운데 딱 멈추면 출발점 쪽 지름길');
    expect(yutMove('a2', 'a', 3).path, ['c', 'a3', 'a4'], reason: '지나가면 그대로');
    expect(yutMove('o10', '', 2).path, ['b1', 'b2']);
    expect(yutMove('o15', '', 2).path, ['o16', 'o17']);
    expect(yutMove('o18', '', 5).path, ['o19', 'END']);
  });
}
