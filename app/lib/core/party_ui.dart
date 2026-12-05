/// 원정대 화면 개선 A~C (claude/PROTO_PARTY_UI.md · 0.0.12) — 웹 index.html 의 JOB_ROLE·powerWith·autoPick·autoGain·swapGain·
/// soonList·metCount 를 그대로 옮긴 것. 편성을 잠깐 바꿔 전투력을 다시 세고 되돌린다 (저장은 그대로).
library;

import 'calc.dart';
import 'data.dart';
import 'js.dart';

/// 자리 역할 꼬리표 (웹 JOB_ROLE)
const jobRole = {'miner': '방어', 'kael': '근접', 'fisher': '원거리', 'keeper': '광역', 'cook': '회복'};

/// 전투력 바뀜 글자 「+6%」 「−3%」 (웹 pctTx)
String pctTx(num g) {
  final p = (g.abs() * 100).round();
  return '${g >= 0 ? '+' : '−'}${p < 1 && g > 0 ? 1 : p}%';
}

extension PartyUiCalc on GameCalc {
  /// 편성을 map 대로 잠깐 바꿨을 때의 원정대 전투력 (웹 powerWith)
  num powerWith(Map<String, String> map) {
    final had = s.raw.containsKey('party'), p0 = s.raw['party'];
    s.raw['party'] = <String, dynamic>{...?asMap(p0), ...map};
    final v = power();
    if (had) {
      s.raw['party'] = p0;
    } else {
      s.raw.remove('party');
    }
    return v;
  }

  /// 추천 편성: 자리마다 가장 강한 동료 (웹 autoPick — autoForm 과 같은 고르기)
  Map<String, String> autoPick() {
    final m = <String, String>{};
    for (final j in jobSlots) {
      if (j == 'kael') continue;
      final ms = jobMembers(j);
      if (ms.isEmpty) continue;
      final best = ms.reduce((a, b) => cPow(b) > cPow(a) ? b : a);
      if (best != slotMember(j)) m[j] = best;
    }
    return m;
  }

  /// 추천 편성 전투력 / 지금 전투력 − 1 (웹 autoGain)
  num autoGain() {
    final m = autoPick(), p = power();
    return m.isNotEmpty && p > 0 ? powerWith(m) / p - 1 : 0;
  }

  /// 이 동료가 자기 자리로 출전하면 원정대 전투력이 얼마나 바뀌나 (출전 중이면 0, 웹 swapGain)
  num swapGain(String id) {
    final j = jobOf[id], p = power();
    if (j == null || j == 'kael' || !owned(id) || slotMember(j) == id || !(p > 0)) return 0;
    return powerWith({j: id}) / p - 1;
  }

  /// 카드 도감 「곧 만날 동료」: 아직 합류 전인 동료를 거의 다 모은 순 → (id, 지금, 목표) (웹 soonList)
  List<(String, num, num)> soonList() {
    final out = <(String, num, num)>[];
    for (final id in cardList()) {
      if (owned(id) || !cardOpen(id) || recStar(id) > 0) continue;
      out.add((id, orNum(s.cards?[id], 0), starNeed(id) ?? 30));
    }
    if (!owned(GameCalc.chiefId) && chiefSoon()) {
      final r = orNum(s.raw['retires'], 0);
      out.add((GameCalc.chiefId, r < GameCalc.chiefRet ? r : GameCalc.chiefRet, GameCalc.chiefRet));
    }
    for (final id in const [GameCalc.ttukId, GameCalc.lucId, GameCalc.goldId]) {
      if (owned(id)) continue;
      final (_, v, g) = uqHow(id);
      out.add((id, v < g ? v : g, g));
    }
    // 웹 Array.sort 는 안정 정렬: 같은 값이면 원래 순서
    final idx = {for (var i = 0; i < out.length; i++) out[i].$1: i};
    out.sort((a, b) {
      final d = b.$2 / b.$3 - a.$2 / a.$3;
      if (d != 0) return d > 0 ? 1 : -1;
      final w = GameCalc.gr(a.$1).w - GameCalc.gr(b.$1).w;
      if (w != 0) return w > 0 ? 1 : -1;
      return idx[a.$1]! - idx[b.$1]!;
    });
    return out;
  }

  /// 만난 동료 수 / 전체 (카드 동료 + 유니크, 웹 metCount)
  (int, int) metCount() {
    final all = <String>{...cardList(), GameCalc.chiefId, GameCalc.ttukId, GameCalc.lucId, GameCalc.goldId};
    return (all.where(owned).length, all.length);
  }
}
