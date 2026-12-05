// 신년축제 화면 (0.0.12): 이벤트 창 4탭(윷놀이·복주머니·출석·등불 상점) · 던지기·모두 던지기·무료 복주머니·열기·모두 열기 ·
// 확률 보기 2곳 · 새해 첫날 선물 · 설날 선물 · 상단 버튼 두 개(신년축제 + 눈꽃 상점) — 폭 320·430 에서 오류·넘침 없이.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/js.dart';
import 'package:kingday/core/save_store.dart';
import 'package:kingday/game/controller.dart';
import 'package:kingday/main.dart';
import 'package:kingday/screens/event_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

int kst(int y, int m, int d, [int h = 12]) => DateTime.utc(y, m, d, h - 9).millisecondsSinceEpoch;

Map<String, Object> _save() {
  final t = DateTime.now();
  return {
    'acorn-idle-v1': jsonEncode({
      'gold': 9.87e12, 'stage': 30, 'wave': 3, 'best': 30, 'gem': 500, 'started': true, 'pfSeen': 1,
      'joined': {'margo': true, 'haral': true, 'riel': true, 'bron': true},
      'done': {'marta': true, 'margo': true, 'haral': true, 'riel': true, 'bron': true, 'tutSkill': true, 'pete': true},
      'lv': {'bron': 30, 'haral': 30, 'riel': 30, 'margo': 30}, 'cards': {'mong': 20},
      'att': {'intro': 1, 'w': 1, 'ym': '', 'm': 0, 'last': '${t.year}-${t.month}-${t.day}'},
      'last': t.millisecondsSinceEpoch, 'v': 3,
    }),
  };
}

void main() {
  for (final w in [320.0, 430.0]) {
    testWidgets('신년축제 창 · 폭 ${w.round()}', (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = Size(w * 2, 844 * 2);
      addTearDown(tester.view.reset);
      // 기기 시계는 못 바꾸므로 서버 시각 차이로 2027-01-01 10시(새해 첫날 · 눈꽃 상점도 열림)
      EvClock.demo = null;
      EvClock.rows = null;
      EvClock.skew = kst(2027, 1, 1, 10) - DateTime.now().millisecondsSinceEpoch;
      addTearDown(() => EvClock.skew = 0);
      SharedPreferences.setMockInitialValues(_save());
      final store = await SaveStore.open();
      final g = GameController(store: store, state: store.load(DateTime.now().millisecondsSinceEpoch));
      await tester.pumpWidget(KingdayApp(g: g));
      Future<void> frames([int n = 6]) async {
        for (var i = 0; i < n; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> closeAll() async {
        for (var i = 0; i < 25; i++) {
          final nav = g.navKey.currentState!;
          if (nav.canPop()) nav.pop();
          await frames(3);
        }
      }

      await frames(2);
      await tester.tap(find.text('게임 시작'));
      await frames(8);
      // 시작 장면 → 새해 첫날 선물 → (눈꽃제 끝 장면) 차례로 닫음
      await closeAll();
      final x = g.calc.evS('newyear2027');
      expect(x['first'], 1, reason: '새해 첫날 선물을 받음');
      expect(asNum((x['yut'] as Map)['n']), greaterThanOrEqualTo(5), reason: '첫날 윷 5 + 오늘의 윷');
      expect(asMap(g.state.raw['bdUnl'])?['firstday'], 1);
      await frames(20);
      expect(find.byKey(const ValueKey('evBtn')), findsOneWidget);
      expect(find.byKey(const ValueKey('evBtn2')), findsOneWidget, reason: '1/1~1/7 은 신년축제 + 눈꽃 상점 버튼 두 개');

      await tester.tap(find.byKey(const ValueKey('evBtn')));
      await frames();
      expect(find.text('윷놀이'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('evt-yut'))); // 마지막으로 본 탭을 기억하므로 윷놀이로
      await frames();
      // 윷 던지기 한 번 → 결과 · 모두 던지기
      await tester.tap(find.byKey(const ValueKey('yutGo')));
      await frames(12);
      expect(find.byKey(const ValueKey('yutRes')), findsOneWidget);
      // 여러 번 던져 도·개·걸·윷·모·지름길·바퀴 결과 줄이 모두 넘치지 않는지 (윷·모가 한 번도 안 나올 확률 0.5% 미만)
      ((g.calc.evS('newyear2027')['yut'] as Map))['n'] = 40;
      for (var i = 0; i < 40; i++) {
        await tester.ensureVisible(find.byKey(const ValueKey('yutGo')));
        await tester.tap(find.byKey(const ValueKey('yutGo')));
        await frames(3);
      }
      await tester.ensureVisible(find.byKey(const ValueKey('yutAll')));
      await tester.tap(find.byKey(const ValueKey('yutAll')));
      await frames(6);
      expect(find.byKey(const ValueKey('yutAllRes')), findsOneWidget);
      expect(asNum((g.calc.evS('newyear2027')['yut'] as Map)['n']), 0);
      // 확률 보기 (윷) → 돌아가기
      await tester.ensureVisible(find.byKey(const ValueKey('yutOdds')));
      await tester.tap(find.byKey(const ValueKey('yutOdds')));
      await frames(8);
      expect(find.text('윷 던지기 확률'), findsOneWidget);
      await tester.tap(find.text('돌아가기'));
      await frames(8);
      // 복주머니: 무료 받기 → 열기 → 모두 열기 → 확률 보기
      await tester.tap(find.byKey(const ValueKey('evt-bok')));
      await frames();
      await tester.ensureVisible(find.byKey(const ValueKey('bokFree')));
      await frames(2);
      await tester.tap(find.byKey(const ValueKey('bokFree')));
      await frames();
      await tester.ensureVisible(find.byKey(const ValueKey('bokOne')));
      await frames(2);
      await tester.tap(find.byKey(const ValueKey('bokOne')));
      await frames(8);
      await tester.ensureVisible(find.byKey(const ValueKey('bokAll')));
      await frames(2);
      await tester.tap(find.byKey(const ValueKey('bokAll')));
      await frames(8);
      expect(asNum((g.calc.evS('newyear2027')['bok'] as Map)['n']), 0);
      await tester.ensureVisible(find.byKey(const ValueKey('bokOdds')));
      await tester.tap(find.byKey(const ValueKey('bokOdds')));
      await frames(8);
      expect(find.text('복주머니 확률'), findsOneWidget);
      await tester.tap(find.text('돌아가기'));
      await frames(8);
      // 출석 · 등불 상점
      await tester.tap(find.byKey(const ValueKey('evt-att')));
      await frames();
      await tester.tap(find.byKey(const ValueKey('evt-shop')));
      await frames();
      g.calc.evS('newyear2027')['sf'] = 2000;
      g.refresh();
      await frames(2);
      await tester.ensureVisible(find.byKey(const ValueKey('evbuy-yut')));
      await frames(2);
      await tester.tap(find.byKey(const ValueKey('evbuy-yut')));
      await frames();
      await closeAll();
      // 두 번째 버튼 = 눈꽃 상점
      await tester.tap(find.byKey(const ValueKey('evBtn2')));
      await frames();
      expect(find.text('눈꽃 상점'), findsWidgets);
      await closeAll();

      // 설날 (2/7): 선물 창 · 떡국
      EvClock.skew = kst(2027, 2, 7, 10) - DateTime.now().millisecondsSinceEpoch;
      g.evSeolCheck();
      await frames(8);
      expect(find.text('🧧 설날 선물'), findsOneWidget);
      await closeAll();
      expect(g.calc.evGoldMul(), 1.3);
      await frames(10);
      expect(find.text('떡국', skipOffstage: false).evaluate().isNotEmpty || find.textContaining('떡국').evaluate().isNotEmpty, isTrue);

      await tester.pumpWidget(const SizedBox());
      g.dispose();
      await tester.pump(const Duration(seconds: 3));
    });
  }

  test('확률 창 본문: 윷 5줄 · 복주머니 7줄', () {
    final e = evts['newyear2027']!;
    expect(yutRes.length, 5);
    expect(e.bok.length, 7);
    expect(e.bok.fold<num>(0, (a, b) => a + b.$1), 100);
    expect(evRwTxt(e, {'k': 'sf', 'n': 20}, short: true), '등불 20');
  });
}
