// 화면 틀이 폰 크기 4종(320·360·390·430 폭)에서 넘치거나 깨지지 않는지 확인.
// (웹 버전을 Playwright 로 확인하던 크기와 같음) Flutter 는 글자·상자가 넘치면 테스트를 실패시킨다.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/challenge.dart';
import 'package:kingday/core/retire.dart';
import 'package:kingday/core/save_code.dart';
import 'package:kingday/core/save_store.dart';
import 'package:kingday/game/controller.dart';
import 'package:kingday/main.dart';
import 'package:kingday/screens/challenge_sheet.dart';
import 'package:kingday/screens/mp_page.dart';
import 'package:kingday/screens/pt_page.dart';
import 'package:kingday/screens/settings_sheet.dart';
import 'package:kingday/screens/vl_page.dart';
import 'package:kingday/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 오늘 출석을 이미 한 것으로 (출석부가 자동으로 뜨지 않게)
String _today() {
  final t = DateTime.now();
  return '${t.year}-${t.month}-${t.day}';
}

/// 후반 저장 (긴 칭호·큰 숫자·5명 원정대)
Map<String, Object> _lateSave() => {
      'acorn-idle-v1': '{"gold":9.87e14,"stage":51,"best":51,"gem":123456,"started":true,"chOpen":1,"tower":{"top":14,"day":""},'
          '"joined":{"margo":true,"haral":true,"riel":true,"bron":true},'
          '"done":{"marta":true,"margo":true,"haral":true,"riel":true,"bron":true,"tutSkill":true,"toby":true,"toby2":true,"capRoad":true,"cap56":true,"cap57":true},'
          '"lv":{"bron":60,"haral":61,"riel":58,"margo":55},"bld":{"inn":10,"farm":6,"diner":10,"dock":10,"apiary":9,"mine":10,"forge":3,"market":4,"ranch":2,"chapel":5},'
          '"work":{"dock":["bron"]},"orders":[{"who":"pete","need":{"fish":40,"egg":10},"gold":0,"extra":{"k":"gem","n":4},"at":0},{"at":9999999999999},{"who":"nella","need":{"honey":30},"gold":0,"extra":{"k":"card","n":2},"at":0}],'
          '"bless":{"d":"","used":0,"ad":0,"k":"gold","until":9999999999999,"opts":[]},"vlv":2,'
          '"rec":{"brida":3},"party":{"miner":"brida"},"seeds":{"wheat":5,"carrot":2,"pumpkin":1},"items":{"wheat":40,"carrot":9,"pumpkin":4,"fish":120,"honey":80,"ore":999},"plots":[{"k":"wheat","at":0},{"k":"carrot","at":9999999999999},null],"plotTag":[null,"carrot"],"build":{"k":"dock","end":9999999999999,"dur":3600},"bq":["apiary"],"gemPlots":2,"buffs":{"atk":9999999999999,"gold":9999999999999},"att":{"intro":1,"last":"${_today()}"},"v":3}',
    };

void main() {
  // 이 시험들은 이벤트 창이 없는 날을 가정함 → 이벤트 시계를 이벤트가 없는 11월로 고정 (12-11 눈꽃제가 시작되며 창이 먼저 떠서 깨졌음)
  setUp(() => EvClock.skew = DateTime.utc(2026, 11, 20, 3).millisecondsSinceEpoch - DateTime.now().millisecondsSinceEpoch);
  tearDown(() => EvClock.skew = 0);
  for (final save in ['new', 'late']) {
    for (final w in [320.0, 360.0, 390.0, 430.0]) {
      testWidgets('화면 틀 · ${save == 'new' ? '새 게임' : '후반'} · 폭 ${w.toInt()}', (tester) async {
        tester.view.devicePixelRatio = 3;
        tester.view.physicalSize = Size(w * 3, 760 * 3);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues(save == 'new' ? {} : _lateSave());
        final store = await SaveStore.open();
        final g = GameController(store: store, state: store.load(DateTime.now().millisecondsSinceEpoch));

        await tester.pumpWidget(KingdayApp(g: g));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('게임 시작'), findsOneWidget);

        await tester.tap(find.text('게임 시작'));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('게임 시작'), findsNothing);

        Future<void> frames([int n = 6]) async {
          for (var i = 0; i < n; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        Future<void> press(String label) async {
          expect(find.text(label), findsOneWidget, reason: '「$label」 버튼이 있어야 함');
          await tester.ensureVisible(find.text(label));
          await frames(1);
          await tester.tap(find.text(label));
          await frames();
        }

        // 새 게임: 프롤로그 → 첫 지역 소개
        if (save == 'new') {
          await frames();
          expect(find.text('밭에 박힌 쇠막대'), findsOneWidget);
          await press('일단 마을부터 지키자');
          await press('진격한다');
          expect(find.text('할 일'), findsOneWidget);
        }

        // 탭 화면 모두 열어 보기 (반쯤 열림 → 크게 보기)
        for (final full in [false, true]) {
          if (g.pgFull != full) g.togglePgFull();
          for (final t in GameTab.values) {
            g.setTab(t);
            await tester.pump(const Duration(milliseconds: 50));
            expect(find.text(t.title), findsWidgets);
          }
        }
        g.setTab(null);
        await tester.pump(const Duration(milliseconds: 50));

        // 이야기 창 (대사 줄·금테 창·버튼) — 앞에 열린 창이 있으면 실패 때 무엇인지 보여 줌
        printOnFailure('앞에 열린 창: ${tester.widgetList<Text>(find.descendant(of: find.byType(KdSheetFrame), matching: find.byType(Text))).map((t) => t.data).take(6).toList()} · 단계 ${g.state.stage}');
        // 이 저장에서 아직 안 본 옛 이야기·칭호 창이 있으면 먼저 모두 닫음 (전투가 빠르면 시험 중에 뜸)
        // (영지 50을 넘은 저장은 접속할 때 유니크 합류 장면도 뜸 — 2026-11-16)
        for (var i = 0; i < 30; i++) {
          final nav = g.navKey.currentState!;
          if (!nav.canPop()) {
            await tester.pump(const Duration(milliseconds: 300));
            if (!g.navKey.currentState!.canPop()) break;
            continue;
          }
          nav.pop();
          await tester.pump(const Duration(milliseconds: 100));
        }
        g.scene('동료 합류', '요리사 마고', [
          '풍차 언덕 식당 주방에서, 국자 하나로 마물을 막아 내던 아주머니가 있었다.',
          'm:마고@laugh|배고픈 원정대는 못 이겨. 상처엔 수프가 최고야.',
          'k:…네. 사실 그게 제일 하고 싶은 일이에요.',
          'q@proud:훌륭한 안목을 가진 아이로군.',
          'sys:마고가 합류했어요.',
        ], '함께 간다', illust: 'join', altLabel: '나중에');
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('함께 간다'), findsOneWidget);
        // 좁은 폰에서는 창이 길어 버튼이 아래에 있으므로 내려서 누름
        await tester.ensureVisible(find.text('함께 간다'));
        await tester.pump(const Duration(milliseconds: 100));
        var went = false;
        g.scene('확인', '눌러지는지', ['sys:두 번째 창'], '확인했어', onGo: () => went = true);
        await tester.tap(find.text('함께 간다'), warnIfMissed: true);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text('함께 간다'), findsNothing, reason: 'modalOpen=${g.modalOpen}');
        // 대기열: 첫 창을 닫으면 다음 창이 뜸
        expect(find.text('확인했어'), findsOneWidget);
        await tester.ensureVisible(find.text('확인했어'));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('확인했어'));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(went, isTrue);

        Future<void> closeTop() async {
          g.navKey.currentState!.pop();
          await frames();
        }

        // 4단계 화면: 장비·원정대(하위 탭 3개)·단련
        g.state.raw['pgFull'] = false;
        for (final t in [GameTab.eq, GameTab.up]) {
          g.setTab(t);
          await frames(2);
        }
        // 단련 「강화」 버튼을 손가락으로 눌러 실제로 오르는지 (2026-10-26 아이폰 「강화가 안 눌려요」)
        g.state.raw['upMul'] = 1;
        g.state.gold = 1e9;
        g.refresh();
        await frames(2);
        final upSum0 = ['atk', 'hp', 'spd', 'crit'].fold<num>(0, (a, k) => a + g.state.upLv(k));
        final upBtn = find.text('강화').first;
        await tester.ensureVisible(upBtn);
        await frames(1);
        await tester.tap(upBtn);
        await frames(2);
        expect(['atk', 'hp', 'spd', 'crit'].fold<num>(0, (a, k) => a + g.state.upLv(k)), upSum0 + 1, reason: '강화 버튼을 누르면 한 단계 올라야 함');
        for (final sub in ['form', 'list', 'card']) {
          g.state.raw['ptTab'] = sub;
          g.setTab(null);
          g.setTab(GameTab.pt);
          await frames(2);
        }
        // 원정대 B안: 격자에서 카엘을 누르면 아래 상세가 카엘로 (장비 탭 가기)
        g.state.raw['ptTab'] = 'team';
        g.setTab(null);
        g.setTab(GameTab.pt);
        await frames(2);
        expect(find.byKey(const ValueKey('tpanel')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('tsel-kael')));
        await frames(1);
        await tester.tap(find.byKey(const ValueKey('tsel-kael')));
        await frames(2);
        expect(g.ptSel, 'kael');
        expect(find.text('장비 탭 가기'), findsOneWidget);
        g.setTab(null);
        await frames(2);

        // 5단계: 마을(건물 6곳·밭·식당)·지도
        g.setTab(GameTab.vl);
        for (final k in ['farm', 'inn', 'diner', 'dock', 'apiary', 'mine', 'forge', 'market', 'ranch', 'chapel']) {
          g.vlSelect(k);
          await frames(2);
          // 건물 창 탭(기능·정보·일꾼)과 크게 보기
          for (final t in g.vbTabs(k)) {
            g.vbTabSet(k, t);
            await frames(1);
          }
        }
        g.vbFull = true;
        g.vlSelect('market', tab: 'order');
        await frames(2);
        g.vbFull = false;
        g.vbClose();
        await frames(1);
        // 일꾼 관리 창 · 마을 레벨 창
        showWorkSheet(g);
        await frames(2);
        await closeTop();
        showVlSheet(g);
        await frames(2);
        await closeTop();
        if (g.calc.plotCount() > 0) {
          g.vlSelect('farm');
          g.state.seeds['wheat'] = 3;
          g.plotEdit = true;
          await frames(2);
          g.plotEdit = false;
          g.acts.ensurePlots();
          g.state.plots[0] = null;
          await frames(2);
        }
        g.setTab(GameTab.mp);
        await frames(2);
        expect(find.textContaining('대륙 탐험'), findsOneWidget);
        // 지역 확대 → 아래 반 창(영지 10곳) → 전체 지도
        mapZoomTo(g, 0, 360);
        await frames(2);
        expect(find.textContaining('되찾은 영지'), findsOneWidget);
        expect(find.text('1-1'), findsOneWidget);
        mapZoomOut(g);
        await frames(2);
        expect(find.textContaining('되찾은 영지'), findsNothing);
        g.setTab(null);

        // 유니크 카엘 촌장: 은퇴 10번 → 맞이하기 장면 → 카엘 자리 → 정보 창 · 카엘 자리 창 (2026-11-16 결제 상품 없앰)
        final ret0 = g.state.raw['retires'];
        g.state.raw['retires'] = 10;
        g.act((a) => a.chiefCheck());
        await frames();
        expect(find.text('은퇴하면 더 바빠진다'), findsOneWidget);
        await tester.ensureVisible(find.text('출전시키기'));
        await frames(1);
        await tester.tap(find.text('출전시키기'));
        await frames();
        expect(g.calc.slotMember('kael'), 'kael_chief');
        g.state.raw['ucard'] = 30;
        g.setTab(GameTab.pt);
        g.state.raw['ptTab'] = 'card';
        g.refresh();
        await frames(2);
        expect(find.textContaining('유니크 카드 30 / 10'), findsWidgets); // ★2 10장 (2026-11-16) · 영지 50 넘은 저장은 뚝딱이도 같이 보임
        chiefSheet(g);
        await frames();
        expect(find.text('다 함께 울력'), findsOneWidget);
        await closeTop();
        kaelSeatSheet(g);
        await frames();
        expect(find.text('누가 출전할까요?'), findsOneWidget);
        await closeTop();
        g.state.raw['ptTab'] = 'form';
        g.state.raw['retires'] = ret0; // 아래 은퇴 시험이 보는 이야기 창이 그대로 나오게
        g.setTab(null);
        await frames(2);

        // 상자 열기 → 비교 창 → 장착
        g.state.gold = 1e12;
        g.state.done['pete'] = true;
        g.openBox();
        await frames();
        expect(find.text('성유물을 얻었어요'), findsOneWidget);
        await tester.ensureVisible(find.text('장착'));
        await frames(1);
        await tester.tap(find.text('장착'));
        await frames();
        expect(find.text('성유물을 얻었어요'), findsNothing);

        // 10연속 결과 창
        g.state.gem = 1000;
        g.act((a) => a.open10());
        await frames();
        expect(find.text('피트의 특별 배달'), findsOneWidget);
        await closeTop();

        // 동료 정보 창·자리 고르기 창·장비 칸 창
        for (final id in ['margo', 'brida']) {
          if (!g.calc.owned(id)) continue;
          compSheet(g, id);
          await frames();
          expect(find.byKey(const ValueKey('cdLv')), findsOneWidget);
          await closeTop();
        }
        if (g.calc.jobMembers('miner').length > 1) {
          seatSheet(g, 'miner');
          await frames();
          expect(find.text('누구를 출전시킬까요?'), findsOneWidget);
          await closeTop();
        }

        // 도전 (후반 저장만): 창 → 탑 15층(쌍둥이) 전투 화면 → 나가기 / 던전 전투 화면 → 나가기(★0 환불 창)
        if (save == 'late') {
        openChallenge(g);
        await frames();
        expect(find.text('시련의 탑'), findsWidgets);
        expect(find.text('요일 던전'), findsOneWidget);
        await closeTop();
        g.towerStart(15);
        await frames(3);
        expect(find.text('나가기'), findsOneWidget);
        expect(find.text('시련의 탑 15층'), findsOneWidget);
        g.chExitTap();
        await frames();
        expect(g.sim.ch, isNull);
        g.dunEnter(g.calc.dunOpenK().first);
        await frames();
        if (find.text('입장하기').evaluate().isNotEmpty) await press('입장하기');
        await frames(2);
        expect(g.sim.ch?.mode, 'dun');
        final kills = g.sim.ch?.kills;
        g.chExitTap();
        await frames();
        // 앞서 대기열에 있던 창(칭호 상승 등)이 먼저 뜨면 닫고 결과 창까지 감
        for (var i = 0; i < 5 && find.text('한 마리도 못 잡았어요').evaluate().isEmpty; i++) {
          final nav = g.navKey.currentState!;
          if (!nav.canPop()) break;
          nav.pop();
          await frames();
        }
        final open = tester.widgetList<Text>(find.descendant(of: find.byType(KdSheetFrame), matching: find.byType(Text))).map((t) => t.data).take(8).toList();
        expect(g.sim.ch, isNull);
        expect(g.calc.dunLeft(), 2, reason: '★0 이면 입장권 환불 (처치 $kills)');
        expect(find.text('한 마리도 못 잡았어요'), findsOneWidget, reason: '처치 $kills · modalOpen ${g.modalOpen} · 열린 창 $open');
        await press('확인');
        }

        // 은퇴 일기 (docs/content/RETIRE.md): 처음 대사 → 특성 찍기 → 갈래·탭 바꾸기 → 초기화 확인
        // 앞에서 대기열에 쌓인 창(지도 첫 대사 등)이 남아 있으면 먼저 닫음 (탈환 보고서로 창 수·차례가 바뀜)
        for (var i = 0; i < 8 && g.navKey.currentState!.canPop(); i++) {
          g.navKey.currentState!.pop();
          await frames();
        }
        g.state.memory = 40;
        g.setTab(GameTab.up);
        await frames(2);
        expect(find.byKey(const ValueKey('diaryBtn')), findsOneWidget);
        g.openDiary();
        await frames();
        expect(find.text('카엘의 은퇴 일기'), findsOneWidget);
        await press('일기 펼치기');
        await frames();
        // 고른 탭·갈래는 창을 닫아도 남음(웹 diaryTab·diaryBr) → 앞 시험에서 고른 것이 남아 있을 수 있어 처음으로 돌림
        await tester.tap(find.byKey(const ValueKey('dyTab-tr')));
        await frames(2);
        await tester.tap(find.byKey(const ValueKey('dyBr-sword')));
        await frames(2);
        expect(find.text('날 선 괭이'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('dyTr-sharp')));
        await frames(2);
        expect(g.calc.tl('sharp'), 1);
        await tester.tap(find.byKey(const ValueKey('dyBr-travel')));
        await frames(2);
        expect(find.text('지름길'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('dyBr-farm')));
        await frames(2);
        expect(find.text('풍년의 기억'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('dyReset')));
        await frames(1);
        await tester.tap(find.byKey(const ValueKey('dyReset')));
        await frames(2);
        expect(find.text('특성 초기화'), findsOneWidget);
        await press('초기화');
        expect(g.calc.tl('sharp'), 0);
        expect(g.calc.trResetGem(), 100, reason: '첫 초기화는 무료, 다음부터 이삭 100');
        await tester.tap(find.byKey(const ValueKey('dyTab-log')));
        await frames(2);
        expect(find.text('은퇴 횟수'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('dyTab-rw')));
        await frames(2);
        expect(find.textContaining('은퇴 20회'), findsOneWidget);
        await press('닫기');

        // 6단계: 은퇴 (단련 탭 상자 → 은퇴하기 → 확인 → 몇 년 뒤 → 첫 지역)
        g.state.stage = 25;
        g.state.best = 25;
        g.setTab(GameTab.up);
        await frames(2);
        g.askRetire();
        await frames();
        await press('은퇴 준비하기');
        expect(find.text('정말 은퇴할까요?'), findsOneWidget);
        await press('은퇴 확정');
        expect(find.text('…다시 끌려 나오다'), findsOneWidget);
        await press('괭이 대신 검을 든다');
        await press('진격한다');
        expect(g.state.stage, 1);
        expect(g.state.retires, greaterThan(0));

        // 알림
        g.toast('세 줄이 넘을 수도 있는 아주 긴 알림 문장이 잘 줄바꿈되는지 확인해요. 황금 고블린 처치! 골드 +1.23M · 이삭 +9');
        await tester.pump(const Duration(milliseconds: 100));

        await tester.pumpWidget(const SizedBox());
        g.dispose();
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }

  // 7단계: 방치 보상 창 → 설정(카엘의 수첩) 진동·효과음 → 게임 초기화
  for (final w in [320.0, 390.0]) {
    testWidgets('방치 보상·설정·저장 코드 · 폭 ${w.toInt()}', (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = Size(w * 3, 760 * 3);
      addTearDown(tester.view.reset);
      final away = DateTime.now().millisecondsSinceEpoch - 3 * 3600 * 1000;
      SharedPreferences.setMockInitialValues({
        'acorn-idle-v1': '{"gold":5000,"stage":12,"best":12,"gem":40,"started":true,"done":{"marta":true},"bld":{"inn":2,"farm":1},"att":{"intro":1,"last":"${_today()}"},"last":$away,"v":3}',
      });
      final store = await SaveStore.open();
      final g = GameController(store: store, state: store.load(DateTime.now().millisecondsSinceEpoch));
      expect(g.state.gold, greaterThan(5000), reason: '꺼 둔 3시간 동안의 세금이 바로 더해짐');

      await tester.pumpWidget(KingdayApp(g: g));
      Future<void> frames([int n = 6]) async {
        for (var i = 0; i < n; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> press(String label) async {
        expect(find.text(label), findsOneWidget, reason: '「$label」 버튼이 있어야 함');
        await tester.ensureVisible(find.text(label));
        await frames(1);
        await tester.tap(find.text(label));
        await frames();
      }

      await frames(1);
      await press('게임 시작');
      expect(find.text('영지에서 세금이 걷혔어요'), findsOneWidget);
      expect(find.text('3시간 0분 동안'), findsOneWidget);
      await press('받기');
      expect(find.text('영지에서 세금이 걷혔어요'), findsNothing);

      // 설정 창 (10-27: 저장 코드 칸 없음 · 진동·효과음 켬/끔 스위치 · 아래 「닫기」 없음)
      openSettings(g);
      await frames();
      expect(find.text('카엘의 수첩'), findsOneWidget);
      expect(find.text('코드 만들기·복사'), findsNothing);
      expect(find.text('닫기'), findsNothing);
      expect(find.text('켜짐'), findsNWidgets(3), reason: '진동·배경음(0.0.13)·효과음');
      await tester.tap(find.byKey(const ValueKey('set-vib')));
      await frames();
      expect(g.state.raw['vib'], false);
      // 「효과 줄이기」(0.0.7) 스위치는 처음에 꺼짐 → 꺼짐 글자 하나 더
      expect(find.text('꺼짐'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('set-snd')));
      await frames();
      expect(g.state.raw['snd'], false);
      expect(find.text('꺼짐'), findsNWidgets(3));
      await tester.tap(find.byKey(const ValueKey('set-snd')));
      await frames();
      expect(g.state.raw['snd'], true);
      // 저장 코드 자체(웹에서 옮겨 올 때 쓰는 형식)는 그대로
      expect(importSaveCode(exportSaveCode(g.state))!['stage'], 12);

      // 게임 초기화 (두 번 확인)
      await press('게임 초기화');
      expect(find.text('모두 지우기'), findsOneWidget);
      await press('모두 지우기');
      final g3 = tester.state<KingdayAppState>(find.byType(KingdayApp)).g;
      expect(g3.state.stage, 1);
      expect(g3.state.gold, 60);
      await press('게임 시작');
      await frames();
      expect(find.text('밭에 박힌 쇠막대'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      g3.dispose();
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
