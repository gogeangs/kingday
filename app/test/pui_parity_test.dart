// 원정대 화면 개선 A~C (claude/PROTO_PARTY_UI.md · 0.0.12): 추천 편성 전투력·출전 바꾸기·「곧 만날 동료」 순서·만난 동료 수가
// 웹과 같은 값인지. 정답 값: test/fixtures/pui_parity.json (2026-12 웹을 닫으며 고정 — app/README.md 「정답 값」)
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/data.dart';
import 'package:kingday/core/party_ui.dart';
import 'package:kingday/core/state.dart';

void near(num a, num e, String where) => expect((a - e).abs() <= 1e-9 * (e.abs() > 1 ? e.abs() : 1), isTrue, reason: '$where: 앱 $a ≠ 웹 $e');

void main() {
  final fx = jsonDecode(File('test/fixtures/pui_parity.json').readAsStringSync()) as Map<String, dynamic>;
  final now = fx['now'] as int;
  for (final e in (fx['cases'] as Map<String, dynamic>).entries) {
    test('원정대 화면 「${e.key}」 — 웹과 같은 값', () {
      final w = e.value as Map<String, dynamic>;
      final c = GameCalc(GameState.hydrate(jsonDecode(jsonEncode(w['save'])) as Map<String, dynamic>, now, GameCalc.rankIdxOf), clock: () => now);
      near(c.power(), w['power'] as num, 'power');
      expect(c.autoPick(), (w['pick'] as Map).cast<String, String>());
      near(c.autoGain(), w['gain'] as num, 'gain');
      expect(pctTx(c.autoGain()), w['gainTx']);
      final sw = (w['swap'] as Map).cast<String, num>();
      final ids = [for (final j in jobSlots) if (j != 'kael') ...c.jobMembers(j)];
      expect(ids.toSet(), sw.keys.toSet());
      for (final id in ids) {
        near(c.swapGain(id), sw[id]!, 'swap $id');
      }
      expect([for (final x in c.soonList()) [x.$1, x.$2, x.$3]], w['soon']);
      final (m, t) = c.metCount();
      expect([m, t], w['met']);
      // 미리 계산해도 편성은 그대로
      expect(c.s.raw['party'], w['partyAfter']);
    });
  }
}
