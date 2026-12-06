// 보상형 광고 화면 QA (0.0.12, 기획 RELEASE_0.0.12.md 광고 장면): 광고가 준비 안 됨(비행기 모드) · 중간에 닫음 · 끝까지 봄 ·
// 하루 횟수를 다 쓴 뒤 · 0.0.11 저장 · 눈꽃제 +1
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/battle/sim.dart';
import 'package:kingday/core/ads_def.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/save_store.dart';
import 'package:kingday/game/ads.dart';
import 'package:kingday/game/controller.dart';
import 'package:kingday/main.dart';
import 'package:kingday/screens/battle_ui.dart';
import 'package:kingday/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _save([Map<String, Object?> x = const {}]) => {
      'acorn-idle-v1': jsonEncode({
        'gold': 9.87e14, 'stage': 30, 'best': 30, 'started': true, 'pfSeen': 1, 'chOpen': 1,
        'joined': {'margo': true, 'haral': true, 'riel': true, 'bron': true},
        'done': {'marta': true, 'margo': true, 'haral': true, 'riel': true, 'bron': true, 'tutSkill': true, 'pete': true},
        'lv': {'bron': 30, 'haral': 30, 'riel': 30, 'margo': 30}, 'att': {'intro': 1, 'w': 0, 'ym': '', 'm': 0},
        'last': DateTime.now().millisecondsSinceEpoch, 'v': 3, ...x,
      }),
    };

void main() {
  tearDown(() => Ads.fake = null);

  Future<GameController> boot(WidgetTester tester, Map<String, Object> save) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(360 * 2, 780 * 2);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(save);
    final store = await SaveStore.open();
    final g = GameController(store: store, state: store.load(DateTime.now().millisecondsSinceEpoch));
    await tester.pumpWidget(KingdayApp(g: g));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('게임 시작'));
    for (var i = 0; i < 30; i++) {
      final nav = g.navKey.currentState!;
      if (nav.canPop()) nav.pop();
      await tester.pump(const Duration(milliseconds: 100));
    }
    return g;
  }

  Future<void> frames(WidgetTester tester, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openLoss(WidgetTester tester, GameController g) async {
    g.queue((ctx) => showKdSheet<void>(ctx, builder: (c) => bossLossBody(g, c, BossLossEvent(g.state.stage, 2, .4, null))));
    await frames(tester);
  }

  Future<void> tapAd(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('blAd')));
    await frames(tester, 2);
    await tester.tap(find.byKey(const ValueKey('blAd')));
    await frames(tester, 12);
  }

  testWidgets('광고가 준비 안 됨(비행기 모드) → 보상 없음 · 안내 · 횟수 그대로', (tester) async {
    final g = await boot(tester, _save());
    Ads.fake = () async => null;
    await openLoss(tester, g);
    await tapAd(tester);
    expect(g.calc.adLeft('retry'), 5);
    expect(g.calc.adRetry, 0);
    expect(g.toastMsg.value ?? '', contains('불러오지 못했어요'));
    await tester.pumpWidget(const SizedBox());
    g.dispose();
  });

  testWidgets('중간에 닫음 → 보상 없음', (tester) async {
    final g = await boot(tester, _save());
    Ads.fake = () async => false;
    await openLoss(tester, g);
    await tapAd(tester);
    expect(g.calc.adLeft('retry'), 5);
    expect(g.calc.adRetry, 0);
    expect(g.toastMsg.value ?? '', contains('끝까지'));
    await tester.pumpWidget(const SizedBox());
    g.dispose();
  });

  testWidgets('끝까지 봄 → 바로 성주부터 · 공격력 +30% · 횟수 1 줄어듦', (tester) async {
    final g = await boot(tester, _save());
    Ads.fake = () async => true;
    await openLoss(tester, g);
    await tapAd(tester);
    expect(g.calc.adLeft('retry'), 4);
    expect(g.calc.adRetry, g.state.stage);
    expect(g.calc.retryAtk(), 1.3);
    await tester.pumpWidget(const SizedBox());
    g.dispose();
  });

  testWidgets('하루 횟수를 다 쓴 뒤 → 광고 버튼 없음 · 0.0.11 저장(광고 칸 없음)도 열림', (tester) async {
    final today = '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}';
    final g = await boot(tester, _save({'ads2': 1, 'adDay': {'d': today, 'retry': 5}}));
    await openLoss(tester, g);
    expect(find.byKey(const ValueKey('blAd')), findsNothing);
    expect(find.text('바로 다시 도전'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    g.dispose();
    final g2 = await boot(tester, _save());
    expect(g2.state.raw['ads2'], 1);
    expect(g2.calc.adLeft('offline'), adDefs['offline']!.n);
    await tester.pumpWidget(const SizedBox());
    g2.dispose();
  });

  testWidgets('눈꽃제 기간: 눈사람 대장 도전 +1 광고', (tester) async {
    final g = await boot(tester, _save());
    EvClock.skew = DateTime.utc(2026, 12, 15, 3).millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch;
    addTearDown(() => EvClock.skew = 0);
    final e = evts['snow2026']!;
    expect(g.calc.evAdCan('snow2026', 'boss'), isTrue);
    final t0 = g.calc.evTriesLeft(e);
    Ads.fake = () async => true;
    unawaited(g.evAdWatch('snow2026', 'boss')); // 끝나면 이벤트 창을 다시 엶 (창이 닫힐 때까지 기다리지 않음)
    await frames(tester, 12);
    final nav = g.navKey.currentState!;
    if (nav.canPop()) nav.pop();
    await frames(tester, 4);
    expect(g.calc.evTriesLeft(e), t0 + 1);
    expect(g.calc.evAdCan('snow2026', 'boss'), isFalse);
    await tester.pumpWidget(const SizedBox());
    g.dispose();
    await tester.pump(const Duration(seconds: 3));
  });
}
