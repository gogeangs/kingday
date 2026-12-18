// 전투 화면 개선 A~D (claude/PROTO_BATTLE_UI.md · 0.0.12): 성주 준비도·진 기록·기다림·화력 알림 이유·졌을 때 강화 3개가
// 웹과 같은 값인지. 정답 값: test/fixtures/bui_parity.json (2026-12 웹을 닫으며 고정 — app/README.md 「정답 값」)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/boss_ready.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/js.dart';
import 'package:kingday/core/state.dart';

void near(Object? a, Object? e, String where) {
  if (e == 'inf') {
    expect(a is num && !a.isFinite, isTrue, reason: '$where: 앱 $a ≠ 웹 무한');
    return;
  }
  if (e is num && a is num) {
    expect((a - e).abs() <= 1e-9 * (e.abs() > 1 ? e.abs() : 1), isTrue, reason: '$where: 앱 $a ≠ 웹 $e');
    return;
  }
  expect(a, e, reason: where);
}

void main() {
  final fx = jsonDecode(File('test/fixtures/bui_parity.json').readAsStringSync()) as Map<String, dynamic>;
  final saves = (jsonDecode(File('test/fixtures/web_parity.json').readAsStringSync()) as Map<String, dynamic>)['saves'] as Map<String, dynamic>;
  for (final e in (fx['cases'] as Map<String, dynamic>).entries) {
    test('전투 준비도 「${e.key}」 — 웹과 같은 값', () {
      final w = e.value as Map<String, dynamic>;
      final now = fx['now'] as int;
      final c = GameCalc(GameState.hydrate(jsonDecode(jsonEncode(saves[e.key])) as Map<String, dynamic>, now, GameCalc.rankIdxOf), clock: () => now);
      void ready(String k) {
        final r = c.bossReady(), x = w[k] as Map;
        near(r.st, x['st'], '$k.st');
        near(r.dps, x['dps'], '$k.dps');
        near(r.k, x['k'], '$k.k');
        near(r.hp, x['hp'], '$k.hp');
        near(r.lim, x['lim'], '$k.lim');
        near(r.eta, x['eta'], '$k.eta');
      }

      ready('ready0');
      expect(c.bossHold(c.fightSt()), w['hold0']);
      final st = c.fightSt(), hp = GameCalc.monHp(st, true);
      for (final (k, f, t) in [('loss1', .6, 4), ('loss2', .4, 0)]) {
        final r = c.bossLossRec(hp * f, hp, t), x = w[k] as Map;
        near(r.st, x['st'], '$k.st');
        near(r.n, x['n'], '$k.n');
        near(r.left, x['left'], '$k.left');
      }
      ready('ready2');
      expect(c.bossHold(c.fightSt()), w['hold2']);
      c.s.raw['bossAuto'] = false;
      expect(c.bossHold(c.fightSt()), w['auto0']);
      c.s.raw.remove('bossAuto');
      final ups = c.bossUps(), wu = w['ups'] as List;
      expect(ups.length, wu.length);
      for (var i = 0; i < ups.length; i++) {
        expect(ups[i].n, wu[i]['n']);
        near(ups[i].cost, wu[i]['cost'], 'ups[$i].cost');
        near(ups[i].g, wu[i]['g'], 'ups[$i].g');
      }
      final sv = asMap(c.s.raw['bossLoss'])!, ws = w['save'] as Map;
      expect(sv.keys.toSet(), ws.keys.toSet());
      for (final k in ws.keys) {
        near((sv[k] as Map)['n'], ws[k]['n'], 'save.$k.n');
        near((sv[k] as Map)['k'], ws[k]['k'], 'save.$k.k');
      }
      final a = c.pwrSig();
      c.s.up['atk'] = orNum(c.s.up['atk'], 0) + 12;
      String? id;
      for (final m in c.members()) {
        if (m != 'kael' && m != GameCalc.chiefId) {
          id = m;
          break;
        }
      }
      if (id != null) c.s.lv[id] = orNum(c.s.lv[id], 1) + 3;
      final b = c.pwrSig();
      expect(c.pwrReason(a, b), (w['why'] as List)[0]);
      near(b.dps / a.dps, (w['why'] as List)[1], 'why.ratio');
    });
  }

  test('같은 성주에게 진 기록: 망가진 값은 0번·비율 1로 읽음 · 잡으면 지움', () {
    final c = GameCalc(GameState.hydrate({'stage': 12, 'best': 12, 'bossLoss': {'12': {'n': -3, 'k': 'x'}, '13': 'bad'}}, 1760929200000, GameCalc.rankIdxOf));
    expect(c.blS(12), (n: 0, k: 1));
    expect(c.blS(13), isNull);
    expect(c.bossHold(12), isFalse);
    c.bossLossClear(12);
    expect(asMap(c.s.raw['bossLoss'])!.containsKey('12'), isFalse);
    expect(etaTx(24), '0:24');
    expect(etaTx(double.infinity), '99:59+');
  });
}
