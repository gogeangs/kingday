// 확률 안내 페이지(저장소 맨 위 odds.html)를 앱 데이터(Dart)로 만들고, 지금 파일과 같은지 확인한다.
// 법으로 정해진 확률 공개라서, 앱의 확률(성유물 상자 baseOdds·boxF·primalP, 동료 카드 wCardFix·wCardW·등급,
// 신년축제 복주머니·윷)을 바꾸면 이 시험이 실패한다 → 다시 만들어서 odds.html 을 같이 커밋:
//   cd app && flutter test test/odds_page_test.dart --dart-define=WRITE_ODDS=true
// (2026-12 웹을 닫으며 tools/odds/make_odds_page.py(웹 게임을 읽던 도구)를 이 시험으로 바꿈)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/core/calc.dart';
import 'package:kingday/core/data.dart';
import 'package:kingday/core/event.dart';
import 'package:kingday/core/game_data.dart';
import 'package:kingday/core/state.dart';
import 'package:kingday/screens/event_sheet.dart' show evRwTxt;

const _write = bool.fromEnvironment('WRITE_ODDS');

/// 표에 넣는 상자 레벨 (예전 도구와 같음)
final _lv = [for (var i = 1; i <= 30; i++) i, 31, 32, 33, 35, 40, 45, 50, 60, 75, 100];

/// 예전 파이썬 도구와 같은 글자: 소수 셋째 자리까지, 끝의 0 지움
String pct(num v) {
  if (v <= 0) return '—';
  var t = v.toStringAsFixed(3);
  t = t.replaceFirst(RegExp(r'0+$'), '');
  t = t.replaceFirst(RegExp(r'\.$'), '');
  return '$t%';
}

/// 파이썬 html.escape 와 같게
String esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#x27;');

String oddsPage() {
  final now = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
  final c = GameCalc(GameState.hydrate(<String, dynamic>{}, now, GameCalc.rankIdxOf), clock: () => now);
  final head = [for (final g in itemGrades) '<th style="color:${g.color}">${esc(g.n)}</th>'].join();
  var rows = [
    for (final l in _lv) '<tr><td>$l</td>${[for (final v in c.odds(l, true)) '<td>${pct(v)}</td>'].join()}</tr>'
  ].join();
  rows += '<tr class="end"><td>끝</td>${[for (final v in c.odds(99999, true)) '<td>${pct(v)}</td>'].join()}</tr>';
  num fix(String src, String g) => ((wCardFix[src] as Map)[g] as num);
  num cw(String g) => wCardW[g] as num;
  (String, String) gn(String g) => (compGrades[g]!.n, compGrades[g]!.color);
  final restShop = 1 - fix('shop', 'legend') - fix('shop', 'epic');
  final restBat = 1 - fix('battle', 'legend') - fix('battle', 'epic');
  final by = <String, List<String>>{};
  for (final id in GameCalc.cardIds()) {
    by.putIfAbsent(gradeOf[id]!, () => []).add(comps[id]!.n);
  }
  final compRows = [
    for (final g in const ['legend', 'epic', 'rare', 'common'])
      '<tr><td style="color:${gn(g).$2}">${gn(g).$1}</td><td>${esc((by[g] ?? const []).join(', '))}</td></tr>',
  ].join();
  final ny = evts['newyear2027']!;
  final nyBok = [for (final (p, r) in ny.bok) '<tr><td>${pct(p)}</td><td>${esc(r.map((x) => evRwTxt(ny, x)).join(' · '))}</td></tr>'].join();
  final yr = [
    for (final i in const [1, 2, 3, 4, 0]) yutRes[i]
  ];
  final nyYut = [for (final y in yr) '<tr><td>${esc(y.n)}${y.more ? ' (한 번 더)' : ''}</td><td>${y.m}칸</td><td>${pct(y.p)}</td></tr>'].join();
  return """<!doctype html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>확률 안내 · 왕이 되는 그날까지</title>
<style>
:root{--bg:#0d1220;--panel:#171e36;--text:#e8ecf6;--muted:#9aa6c1;--gold:#ffc94a;--line:rgba(255,201,74,.25)}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:15px/1.7 -apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo","Noto Sans KR","Malgun Gothic",sans-serif}
main{max-width:820px;margin:0 auto;padding:32px 16px 64px}h1{font-size:24px;margin:0 0 4px;color:var(--gold)}h2{font-size:17px;margin:28px 0 8px;color:var(--gold)}
.muted{color:var(--muted);font-size:13px}a{color:var(--gold)}ul{padding-left:20px}
.tw{overflow-x:auto;border:1px solid var(--line);border-radius:12px;background:var(--panel)}
table{border-collapse:collapse;width:100%;font-size:13px;font-variant-numeric:tabular-nums}th,td{padding:6px 8px;text-align:right;white-space:nowrap;border-bottom:1px solid rgba(255,255,255,.06)}
th:first-child,td:first-child{text-align:left}th{position:sticky;top:0;background:#1d2645}tr.end td{font-weight:700;color:var(--gold)}
.names td:last-child{white-space:normal;text-align:left;color:var(--muted)}
</style></head><body><main>
<h1>확률 안내</h1>
<p class="muted">「왕이 되는 그날까지」 · 「게임산업진흥에 관한 법률」에 따른 확률형 아이템 정보 공개 · 게임 안 「확률 보기」와 같은 공식으로 만든 표입니다.</p>

<h2>1. 동료 카드</h2>
<p>동료 카드는 마을 「피트의 가게」(황금 이삭)·우편과 전투(보스·몬스터·황금 고블린)에서 얻습니다. 카드 한 묶음마다 어느 동료에게 갈지 아래 확률로 정합니다.</p>
<div class="tw"><table><tr><th>등급</th><th>가게·우편</th><th>전투</th></tr>
<tr><td style="color:${gn('legend').$2}">${gn('legend').$1}</td><td>${pct(fix('shop', 'legend') * 100)}</td><td>${pct(fix('battle', 'legend') * 100)}</td></tr>
<tr><td style="color:${gn('epic').$2}">${gn('epic').$1}</td><td>${pct(fix('shop', 'epic') * 100)}</td><td>${pct(fix('battle', 'epic') * 100)}</td></tr>
<tr><td>${gn('rare').$1}·${gn('common').$1}</td><td>${pct(restShop * 100)}</td><td>${pct(restBat * 100)}</td></tr></table></div>
<ul class="muted">
<li>전설·영웅이 뽑히면 그 등급에서 <b>지금 모을 수 있는 동료</b> 가운데 한 명이 같은 확률로 나옵니다.</li>
<li>희귀·일반 몫(${pct(restShop * 100)} / 전투 ${pct(restBat * 100)})은 지금 열린 희귀·일반 동료에게 나뉘며, 희귀 동료 한 명은 ${cw('rare')}, 일반 동료 한 명은 ${cw('common')}의 비율(가중치)로 나눕니다. 예: 희귀 2명·일반 4명이 열려 있으면 희귀 한 명 = ${pct(restShop * 100)} × ${cw('rare')} ÷ (${cw('rare')}×2 + ${cw('common')}×4).</li>
<li>희망 동료를 정하면 뽑을 때마다 절반 확률로 그 동료가 나옵니다(영웅·전설 희망 동료는 그 등급이 뽑혔을 때만).</li>
<li>별을 모두 채운 동료의 몫이나, 모을 동료가 없는 등급의 몫은 골드로 바뀝니다.</li>
<li>동료는 게임을 진행하면서 차례로 열리므로 동료 한 명당 확률은 이용자마다 다릅니다. 지금 내 확률은 게임 안 「피트의 상점 → 동료 카드 → 확률 보기」에서 동료별로 볼 수 있습니다.</li>
<li>유니크 동료(카엘 촌장·뚝딱이·루시안·골디 등)는 카드 뽑기에 나오지 않고, 게임 안 조건(은퇴 횟수·영지·시장 주문·출석 등)을 채우면 맞이합니다.</li>
<li>기간 한정 이벤트 동료(눈꽃제 소복이·신년축제 몽글이)는 카드 뽑기에 나오지 않고, 이벤트 출석·이벤트 상점·윷놀이 바퀴 보상에서 정해진 수만큼 얻습니다. 몽글이 카드는 신년축제 복주머니에서도 아래 3장의 확률로 나옵니다.</li></ul>
<div class="tw"><table class="names"><tr><th>등급</th><th>동료</th></tr>${compRows}</table></div>

<h2>2. 성유물 상자</h2>
<p>성유물 상자에서 나오는 성유물의 등급 확률입니다. 상자 레벨이 오를수록 좋은 등급이 잘 나오며, 레벨에는 끝이 없지만 「끝」 줄의 확률을 넘지 않습니다. 단위 %.</p>
<div class="tw"><table><tr><th>상자 Lv</th>${head}</tr>${rows}</table></div>
<ul class="muted">
<li>「${esc(itemGrades.last.n)}」 등급은 첫 은퇴를 한 뒤 상자 Lv.31부터 나옵니다. 그 전에는 「${esc(itemGrades.last.n)}」 칸의 몫이 다른 등급에 같은 비율로 나뉩니다.</li>
<li>성유물의 부위(무기·갑옷 등)는 같은 확률로 정해집니다. 지금 내 상자 레벨의 확률은 게임 안 「장비 탭 → 성유물 상자 → 레벨별 확률표」에서 볼 수 있습니다.</li></ul>

<h2>3. 신년축제 복주머니·윷 (기간 한정)</h2>
<p>신년축제(2027년 1월 1일 ~ 21일) 동안 복주머니를 하나 열 때마다 아래 확률로 하나가 나옵니다. 복주머니는 매일 무료 1개·윷판 복 칸·이벤트 출석·새해 첫날 선물로만 얻고, 돈으로는 팔지 않습니다.</p>
<div class="tw"><table class="names"><tr><th>확률</th><th>내용</th></tr>${nyBok}</table></div>
<p>윷은 윷가락 4개를 던져 평평한 면이 1개면 도, 2개 개, 3개 걸, 4개 윷, 0개 모입니다(실제 윷과 같은 확률, 빽도 없음). 윷·모가 나오면 윷을 쓰지 않고 한 번 더 던집니다.</p>
<div class="tw"><table><tr><th>결과</th><th>칸</th><th>확률</th></tr>${nyYut}</table></div>

<h2>문의</h2>
<p>확률에 대한 문의는 게임 안 「⚙ 설정 → 문의하기」 또는 <a href="mailto:biz@project30s.co.kr">biz@project30s.co.kr</a> 로 보내 주세요. 확률이 바뀌면 바뀌기 전에 게임 안과 이 페이지로 알립니다.</p>
<p class="muted"><a href="./">처음 화면</a> · <a href="terms.html">이용약관</a> · <a href="support.html">고객 지원</a></p>
</main></body></html>
""";
}

void main() {
  test('odds.html = 앱 확률로 만든 확률 안내 페이지', () {
    final f = File('../odds.html'), page = oddsPage();
    if (_write) {
      f.writeAsStringSync(page);
      return;
    }
    expect(page, f.readAsStringSync(), reason: '앱 확률이 odds.html 과 다름 → flutter test test/odds_page_test.dart --dart-define=WRITE_ODDS=true 로 다시 만들어 같이 커밋');
  });
}
