// 배경음 (0.0.13 — claude/BGM.md): 화면별 곡 · 설정 저장 칸 기본값 · 설정 화면
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/save_store.dart';
import 'package:kingday/game/bgm.dart';
import 'package:kingday/game/controller.dart';
import 'package:kingday/main.dart';
import 'package:kingday/screens/settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  String? pick({bool title = false, bool story = false, bool event = false, GameTab? tab, String? ch, int stage = 20, bool boss = false}) =>
      bgmPick(title: title, story: story, event: event, tab: tab, chMode: ch, stage: stage, boss: boss);

  test('화면별 곡', () {
    expect(pick(tab: GameTab.vl), 'village');
    expect(pick(), 'hunt');
    expect(pick(boss: true), 'boss');
    expect(pick(stage: 55), 'final', reason: '왕도');
    expect(pick(stage: 60, boss: true), 'final', reason: '발타사르');
    expect(pick(event: true, tab: GameTab.vl), 'event', reason: '이벤트 창·선물 배달');
    expect(pick(ch: 'ev'), 'event', reason: '눈사람 대장 도전');
    expect(pick(story: true, boss: true), 'story', reason: '이야기 대화·엔딩이 가장 먼저');
    expect(pick(tab: GameTab.eq), isNull, reason: '위에 없는 화면은 지금 곡 그대로');
    expect(pick(tab: GameTab.pt), isNull);
    expect(pick(ch: 'tower'), 'hunt');
    expect(pick(title: true), 'village');
    expect(Bgm.tracks.toSet(), {'village', 'hunt', 'boss', 'final', 'event', 'story'});
  });

  test('새 저장 칸 S.bgm · S.bgmV: 없거나 망가져도 기본값(켬 · 0.5)', () {
    expect(bgmOnOf({}), isTrue);
    expect(bgmVolOf({}), .5);
    expect(bgmOnOf({'bgm': false}), isFalse);
    expect(bgmVolOf({'bgmV': 2}), 1);
    expect(bgmVolOf({'bgmV': -1}), 0);
    expect(bgmVolOf({'bgmV': 'abc'}), .5);
    expect(bgmVolOf({'bgmV': double.nan}), .5);
  });

  test('이야기 곡은 인물 대사가 있는 창만', () {
    expect(GameBgmX.storyParas(['k:좋아', 'sys:안내']), isTrue);
    expect(GameBgmX.storyParas(['sys:광고를 보면 30분 x3']), isFalse);
  });

  testWidgets('설정: 효과음 위에 배경음 · 끄면 음량 막대 숨김 · 저장', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(360 * 2, 780 * 2);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'acorn-idle-v1': jsonEncode({'gold': 100, 'stage': 5, 'best': 5, 'started': true, 'last': DateTime.now().millisecondsSinceEpoch, 'v': 3}),
    });
    final store = await SaveStore.open();
    final g = GameController(store: store, state: store.load(DateTime.now().millisecondsSinceEpoch));
    await tester.pumpWidget(KingdayApp(g: g));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('게임 시작'));
    for (var i = 0; i < 20; i++) {
      final nav = g.navKey.currentState!;
      if (nav.canPop()) nav.pop();
      await tester.pump(const Duration(milliseconds: 100));
    }
    openSettings(g);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final bgmY = tester.getTopLeft(find.byKey(const ValueKey('set-bgm'))).dy, sndY = tester.getTopLeft(find.byKey(const ValueKey('set-snd'))).dy;
    expect(bgmY, lessThan(sndY));
    expect(find.byKey(const ValueKey('set-bgmV')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('set-bgm')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(g.state.raw['bgm'], isFalse);
    expect(find.byKey(const ValueKey('set-bgmV')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    g.dispose();
  });
}
