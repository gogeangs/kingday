// 신년축제 (docs/content/EVENT_NEWYEAR.md): 윷놀이 판·복주머니·출석·등불 상점·새해 첫날·설날·전투 등불·윷이
// 웹과 같은 결과인지 — 같은 저장·같은 날짜·같은 난수로 같은 조작을 해서 매 단계 저장 칸을 비교.
// 정답 값: test/fixtures/ny_parity.json (웹 index.html 코드를 그대로 실행해 뽑은 값, 2026-12 웹을 닫으며 고정 — app/README.md 「정답 값」)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/actions.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/js.dart';
import 'package:kingday/core/rng.dart';
import 'package:kingday/core/state.dart';

void same(Object? a, Object? e, String where) {
  if (e is num && a is num) {
    if (a == e) return;
    final tol = 1e-9 * (e.abs() > 1 ? e.abs() : 1);
    if ((a - e).abs() <= tol) return;
    fail('$where: 앱 $a ≠ 웹 $e');
  }
  if (e is Map) {
    if (a is! Map) fail('$where: 앱은 Map 이 아님 ($a)');
    for (final k in {...e.keys, ...a.keys}) {
      if (!e.containsKey(k)) fail('$where.$k: 앱에만 있음 (${a[k]})');
      if (!a.containsKey(k)) fail('$where.$k: 웹에만 있음 (${e[k]})');
      same(a[k], e[k], '$where.$k');
    }
    return;
  }
  if (e is List) {
    if (a is! List) fail('$where: 앱은 List 가 아님 ($a)');
    if (a.length != e.length) fail('$where: 길이 앱 ${a.length} ≠ 웹 ${e.length} ($a)');
    for (var i = 0; i < e.length; i++) {
      same(a[i], e[i], '$where[$i]');
    }
    return;
  }
  if (a != e) fail('$where: 앱 $a ≠ 웹 $e');
}

dynamic j(Object? v) => jsonDecode(jsonEncode(v));

void main() {
  final fx = jsonDecode(File('test/fixtures/ny_parity.json').readAsStringSync()) as Map<String, dynamic>;
  final saves = (jsonDecode(File('test/fixtures/web_parity.json').readAsStringSync()) as Map<String, dynamic>)['saves'] as Map<String, dynamic>;
  const id = 'newyear2027';

  setUp(() {
    EvClock.skew = 0;
    EvClock.rows = null;
    EvClock.demo = null;
  });

  for (final e in (fx['cases'] as Map<String, dynamic>).entries) {
    test('신년축제 「${e.key}」 — 웹과 같은 결과', () {
      final cs = e.value as Map<String, dynamic>;
      var clock = cs['at'] as int;
      final s = GameState.hydrate(j(saves[cs['save']]) as Map<String, dynamic>, clock, GameCalc.rankIdxOf);
      if (!truthy(s.raw['started'])) s.raw['started'] = 1;
      final c = GameCalc(s, clock: () => clock);
      final rng = Mulberry32(cs['seed'] as int);
      final a = GameActions(c, rng: rng);
      final ev = evts[id]!;

      Map<String, dynamic> snap() {
        final x = asMap(asMap(s.raw['evs'])?[id]);
        return j({
          'ev': x == null
              ? null
              : {for (final k in const ['sf', 'day', 'att', 'shop', 'yut', 'bok', 'first', 'hi']) k: x[k]},
          'cards': s.raw['cards'] ?? {},
          'gem': s.gem,
          'ore': orNum(asMap(s.raw['items'])?['ore'], 0),
          'tbox': orNum(asMap(s.raw['tix'])?['box'], 0),
          'gold': s.gold,
          'bd': s.raw['bdUnl'] ?? {},
          'pf': s.raw['pfUnl'] ?? {},
          'seol': s.raw['seol'],
        }) as Map<String, dynamic>;
      }

      var i = 0;
      for (final st in (cs['steps'] as List).cast<Map<String, dynamic>>()) {
        final op = st['op'] as String, p = op.split(':'), k = p[0], arg = p.length > 1 ? p[1] : '';
        Object? r;
        switch (k) {
          case 'day':
            clock += (num.parse(arg) * 864e5).round();
          case 'daily':
            a.yutDaily(ev);
          case 'first':
            a.evFirstTake(id);
          case 'kill':
            c.evKill(int.parse(arg));
          case 'idle':
            r = c.evIdle(num.parse(arg));
          case 'att':
            a.evAttClaim(id);
          case 'bok':
            a.bokGo(id, arg);
          case 'yut':
            if (arg == 'all') {
              a.yutGo(id, true);
            } else {
              final x = c.evToday(c.evS(id));
              if (c.evBack(x) || !c.yutCan(ev) || asNum((x['yut'] as Map)['n']) <= 0) {
                r = null;
              } else {
                final t = a.yutThrow(id)!;
                a.evGive(id, t.got);
                r = {'res': t.res.n, 'flat': t.flat, 'from': t.from, 'path': t.path, 'cell': t.cell, 'lap': t.lap};
              }
            }
          case 'buy':
            a.evBuy(id, arg);
          case 'seol':
            a.seolTake();
          case 'set':
            final kv = arg.split('='), path = kv[0].split('.').skip(1).toList(), v = num.parse(kv[1]);
            Map m = c.evS(id);
            for (var q = 0; q < path.length - 1; q++) {
              m = m[path[q]] as Map;
            }
            m[path.last] = v;
          case 'rate':
            r = {'rate': c.goldRate(), 'idle': c.idleGold(3600), 'mul': c.evGoldMul()};
          default:
            fail('모르는 조작 $op');
        }
        final want = st['r'];
        if (want != null || r != null) same(j(r), want, '[${i}] $op 결과');
        same(snap(), st['after'], '[${i}] $op 뒤');
        i++;
      }
    });
  }
}
