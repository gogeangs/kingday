/// 전투 화면 개선 A~D (claude/PROTO_BATTLE_UI.md · 0.0.12) — 웹 index.html 의 blS·partyDps·bossReady·bossHold·bossLossRec·
/// pwrSig·pwrReason·bossUps 를 그대로 옮긴 것. 성주 준비도 줄(A-7)·성주전 예상 처치(B-2)·졌을 때 창(C)·화력 알림(D)이 모두
/// [BossReadyCalc.bossReady] 하나로 계산한다 (전투 공식·재화는 그대로).
///
/// 저장: S.bossLoss[영지] = { n: 같은 성주에게 진 횟수, k: 실제로 넣은 피해 ÷ 예상 피해(0.2~2) } — 그 성주를 잡으면 지움 ·
/// S.bossAuto (강해지면 자동으로 다시 도전, 기본 켬) — 웹과 같은 칸.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'calc.dart';
import 'data.dart';
import 'js.dart';

/// 성주 준비도 (웹 bossReady 의 돌려주는 값)
class BossReady {
  BossReady(this.st, this.dps, this.k, this.hp, this.lim);
  final int st;

  /// 예상 초당 피해 (진 적이 있으면 그때 잰 비율 k 를 곱한 값)
  final num dps, k, hp;
  final int lim;

  /// 예상 처치 시간(초) · 필요 배수 (예상 처치 ÷ 제한)
  num get eta => dps > 0 ? hp / dps : double.infinity;
  num get need => eta / lim;
}

/// 「12:34」 · 아주 길면 「99:59+」 (웹 etaTx)
String etaTx(num t) {
  if (!t.isFinite || t >= 5999) return '99:59+';
  final s = t.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// 화력 알림 비교용 찍어 둔 값 (웹 pwrSig)
class PwrSig {
  PwrSig(this.dps, this.st, this.up, this.lv, this.rec, this.eq, this.mem, this.en);
  final num dps;
  final int st;
  final Map<String, num> up, lv, rec;
  final String eq, mem, en;
}

/// 졌을 때 창의 강화 하나 (웹 bossUps 의 줄)
class BossUp {
  BossUp(this.n, this.cost, this.g, this.tab, [this.comp]);
  final String n;
  final num cost, g;

  /// 바로 가기: 'up'(단련) · 'pt'(원정대)
  final String tab;
  final String? comp;
}

extension BossReadyCalc on GameCalc {
  /// 같은 성주에게 진 기록 (웹 blS: 저장 칸을 만들지 않고 읽기만)
  ({int n, num k})? blS(int st) {
    final all = s.raw['bossLoss'];
    final e = all is Map ? all['$st'] : null;
    if (e is! Map) return null;
    final k = num.tryParse('${e['k']}') ?? double.nan;
    final n = num.tryParse('${e['n']}') ?? 0;
    return (n: n.isFinite ? math.max(0, n.floor()) : 0, k: k >= .2 && k <= 2 ? k : 1);
  }

  /// 원정대 예상 초당 피해 (방치 골드와 같은 식, 웹 partyDps)
  num partyDps() {
    num a = 0;
    for (final id in members()) {
      final t = stats(id);
      a = a + t.atk * t.aps * critE(t);
    }
    return a;
  }

  /// 웹 bossReady(st)
  BossReady bossReady([int? st]) {
    st ??= fightSt();
    final e = blS(st), k = e?.k ?? 1;
    return BossReady(st, partyDps() * k, k, GameCalc.monHp(st, true), bossLimT(st));
  }

  /// 같은 성주에게 두 번 이상 졌고 「강해지면 자동으로 다시 도전」이 켜져 있으면 예상 처치 시간이 제한 시간보다 짧아질 때까지
  /// 성주 앞 웨이브에서 기다림 (웹 bossHold)
  bool bossHold(int st, {bool goNow = false, bool inCh = false}) {
    if (goNow || inCh || s.raw['bossAuto'] == false || st > land) return false;
    final e = blS(st);
    if (e == null || e.n < 2) return false;
    final r = bossReady(st);
    return !(r.eta < r.lim);
  }

  /// 성주를 놓쳤을 때 기록 (웹 bossLossRec): 횟수 +1 · 이번 판에 실제로 넣은 피해로 k 를 다시 잼 → (영지, 횟수, 남은 체력 비율)
  /// [atkMul]: 그 판에 붙어 있던 광고 공격력 배수(광고 다시 도전 +30%) — 잰 피해에서 빼서 k 가 부풀지 않게
  ({int st, int n, num left, bool show}) bossLossRec(num bossHp, num bossMax, num bossT, {num atkMul = 1}) {
    final st = fightSt(), lim = bossLimT(st);
    final el = math.max(0, lim - math.max(0, bossT)), dealt = math.max(0, bossMax - math.max(0, bossHp)) / atkMul, raw = partyDps();
    final e0 = blS(st);
    var n = e0?.n ?? 0;
    num k = e0?.k ?? 1;
    n++;
    if (el >= 3 && raw > 0 && dealt > 0) k = math.min(2, math.max(.2, dealt / (raw * el)));
    var all = s.raw['bossLoss'];
    if (all is! Map) all = s.raw['bossLoss'] = <String, dynamic>{};
    // 「성주를 놓쳤어요」 창은 성주마다 한 번 — 그때 화력(d)을 적어 두고, 강해진 뒤에만 다시 띄움 (기획 검토 3번)
    final old = all['$st'];
    final d0 = old is Map ? (num.tryParse('${old['d']}') ?? 0) : 0;
    final show = n >= 2 && !(d0 > 0 && raw <= d0 * 1.000001);
    final rec = <String, dynamic>{'n': n, 'k': k};
    if (show) {
      rec['d'] = raw;
    } else if (d0 > 0) {
      rec['d'] = d0;
    }
    all['$st'] = rec;
    return (st: st, n: n, left: math.max(0, bossHp) / bossMax, show: show);
  }

  /// 성주를 잡으면 진 횟수 0 (웹 delete S.bossLoss[st0])
  void bossLossClear(int st) {
    final all = s.raw['bossLoss'];
    if (all is Map) all.remove('$st');
  }

  // ── D. 강화 직후 화력 알림 ──
  PwrSig pwrSig() {
    Map<String, num> nums(Object? m) => {if (m is Map) for (final e in m.entries) '${e.key}': num.tryParse('${e.value}') ?? 0};
    final eq = asMap(s.raw['eq']) ?? const <String, dynamic>{};
    return PwrSig(
      partyDps(),
      fightSt(),
      nums(s.raw['up']),
      nums(s.raw['lv']),
      nums(s.raw['rec']),
      [for (final k in eq.keys) jsonEncode(eq[k])].join('|'),
      members().join(','),
      jsonEncode([s.raw['slotEn'] ?? {}, s.raw['cwEn'] ?? {}]),
    );
  }

  /// 무엇 때문에 올랐는지 한 줄 (웹 pwrReason): 가장 크게 오른 단련·동료 레벨 + 「외 n」
  String pwrReason(PwrSig a, PwrSig b) {
    final rs = <String>[];
    (num, String)? bu, bl;
    for (final u in upgrades) {
      final x = a.up[u.k] ?? 0, y = b.up[u.k] ?? 0;
      if (y > x && (bu == null || y - x > bu.$1)) bu = (y - x, '단련 · ${u.n} Lv.${x.toInt()} → ${y.toInt()}');
    }
    for (final id in b.lv.keys) {
      final x = a.lv[id] ?? 1, y = b.lv[id] ?? 1;
      if (y > x && (bl == null || y - x > bl.$1)) bl = (y - x, '원정대 · ${comps[id]?.n ?? id} Lv.${x.toInt()} → ${y.toInt()}');
    }
    if (bu != null && (bl == null || bu.$1 >= bl.$1)) {
      rs.add(bu.$2);
      if (bl != null) rs.add(bl.$2);
    } else if (bl != null) {
      rs.add(bl.$2);
      if (bu != null) rs.add(bu.$2);
    }
    for (final id in b.rec.keys) {
      if ((b.rec[id] ?? 0) > (a.rec[id] ?? 0)) rs.add('★ ${comps[id]?.n ?? id} ★${(a.rec[id] ?? 0).toInt()} → ${b.rec[id]!.toInt()}');
    }
    if (a.eq != b.eq) rs.add('장비 · 성유물 바뀜');
    if (a.mem != b.mem) rs.add('편성 바뀜');
    if (a.en != b.en) rs.add('대장간 강화');
    return rs.isEmpty ? '' : rs.first + (rs.length > 1 ? ' 외 ${rs.length - 1}' : '');
  }

  // ── C. 효과 큰 강화 3개 (웹 bossUps): 지금 골드로(안 되면 한 단계) 했을 때 예상 초당 피해가 가장 많이 오르는 순 ──
  List<BossUp> bossUps() {
    final base = partyDps();
    if (!(base > 0)) return const [];
    final out = <BossUp>[];
    final up = s.up, lv = s.lv, gold = s.gold;
    for (final u in upgrades) {
      final l0 = orNum(up[u.k], 0).toInt();
      if (u.k == 'hp' || l0 >= u.max) continue;
      var l = l0;
      num c = 0;
      while (l < u.max && c + upgradeCost(u.k, l) <= gold && l - l0 < 50) {
        c += upgradeCost(u.k, l++);
      }
      if (l == l0) c = upgradeCost(u.k, l++);
      final d = l - l0;
      up[u.k] = l0 + d;
      final g = partyDps() / base - 1;
      up[u.k] = l0;
      if (g > 0) out.add(BossUp('단련 · ${u.n} +$d', c, g, 'up'));
    }
    for (final id in members()) {
      if (id == 'kael' || id == GameCalc.chiefId || !comps.containsKey(id)) continue;
      final had = lv.containsKey(id), l0 = orNum(lv[id], 1).toInt();
      var l = l0;
      num c = 0;
      while (c + GameCalc.compCost(l) <= gold && l - l0 < 50) {
        c += GameCalc.compCost(l++);
      }
      if (l == l0) c = GameCalc.compCost(l++);
      final d = l - l0;
      lv[id] = l0 + d;
      final g = partyDps() / base - 1;
      if (had) {
        lv[id] = l0;
      } else {
        lv.remove(id);
      }
      if (g > 0) out.add(BossUp('원정대 · ${comps[id]!.n} Lv +$d', c, g, 'pt', id));
    }
    out.sort((a, b) => b.g != a.g ? b.g.compareTo(a.g) : a.cost.compareTo(b.cost));
    return out.take(3).toList();
  }
}
