/// 정기 이벤트 (docs/content/EVENT_SNOW.md · EVENT_NEWYEAR.md) — 웹 index.html 「정기 이벤트 틀」 구역(EVT·evS·evKill·눈사람 대장·
/// 출석·상점·크리스마스 주간·외형 · 신년축제 윷놀이 판·복주머니·새해 첫날·설날)을 그대로 옮긴 것.
/// 표는 web_data.g.dart 의 wEvt·wMgev·wSkins·wYutb·wYutr·wSeol(웹 evInstall·nyInstall 뒤의 표).
/// 표 안의 함수(보스 보상 win·mile, 끝 장면 대사 end, 외형 꼬리표 tag)는 JSON 으로 옮겨지지 않아 여기서 같은 식으로 둔다.
///
/// 저장: S.evs[이벤트 id] = { sf, day, boss, att, shop, seen, xm, mg, hi, yut, bok, first } (웹과 같은 칸) · S.skin · S.skins · S.seol
/// 날짜: 서버 kd_event_list(서버 시각 포함)를 읽으면 그 값([EvClock]), 못 읽으면 표의 기본값.
library;

import 'dart:math' as math;

import 'actions.dart';
import 'attendance.dart';
import 'calc.dart';
import 'data.dart';
import 'fmt.dart';
import 'js.dart';
import 'profile_data.dart';
import 'web_data.g.dart';

Map<String, dynamic> _m(Object? v) => (v as Map).cast<String, dynamic>();
List<Map<String, dynamic>> _ml(Object? v) => [for (final x in (v as List? ?? const [])) _m(x)];

/// 영지 10에 닿으면 열림 (웹 EV_OPEN)
final int evOpenLand = asNum(wEvc['open']).toInt();

/// 미리보기로 켜는 이벤트 (웹 EV_MAIN)
final String evMain = wEvc['main'] as String;

/// 마을 광장 트리 [x, 바닥 y, 너비] (웹 EV_TREE, 마을 그림 좌표)
final List<num> evTreePos = (wEvc['tree'] as List).cast<num>();

const evBackMsg = '날짜가 이상해요. 휴대폰 시간을 확인해 주세요.';

/// ISO 날짜 → ms (못 읽으면 null) (웹 evT)
int? evT(Object? s) {
  if (s is num) return s.isFinite ? s.toInt() : null;
  if (s is! String) return null;
  return DateTime.tryParse(s)?.millisecondsSinceEpoch;
}

/// 이벤트 날짜(한국 시간 자정 기준) 'Y-M-D' — today() 와 같은 모양 (웹 kstDay)
String kstDay(num t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t.toInt() + 9 * 3600000, isUtc: true);
  return '${d.year}-${d.month}-${d.day}';
}

/// 「12/24」 (웹 kstDate)
String kstDate(num t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t.toInt() + 9 * 3600000, isUtc: true);
  return '${d.month}/${d.day}';
}

/// 'Y-M-D' → YYYYMMDD 숫자 (웹 dnum)
int dnum(String t) {
  final p = t.split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.any((x) => x == null || x < 0)) return 0;
  return p[0]! * 10000 + p[1]! * 100 + p[2]!;
}

/// 서버 시각·서버 날짜 (웹 evSkew·evRows·evDemoOn). 앱 전체에서 하나
class EvClock {
  /// 서버 시간 − 기기 시간 (이번 접속에서 서버를 읽었을 때만)
  static int skew = 0;

  /// 서버 kd_events 줄 (마지막으로 읽은 것은 기기에 남겨 둠 — 저장 키 'kd-ev')
  static List<Map<String, dynamic>>? rows;

  /// 미리보기·시험용: 'snow'(기간 무시하고 켬) · 'xmas'(크리스마스 주간도) — 앱에서는 시험에서만 씀
  static String? demo;
}

class EvBossSk {
  EvBossSk(Map<String, dynamic> m) : n = m['n'], every = asNum(m['every']), warn = asNum(m['warn']), dmg = asNum(m['dmg']), slow = asNum(m['slow']);
  final String n;
  final num every, warn, dmg, slow;
}

class EvBossDef {
  EvBossDef(Map<String, dynamic> m)
      : n = m['n'],
        tries = asNum(m['tries']).toInt(),
        lim = asNum(m['lim']),
        ri = asNum(m['ri']).toInt(),
        hp0 = asNum(m['hp0']),
        hpG = asNum(m['hpG']),
        atk = asNum(m['atk']),
        atkG = m['atkG'] == null ? 1.05 : asNum(m['atkG']),
        lose = asNum(m['lose']).toInt(),
        santaX = asNum(m['santaX']),
        sk = EvBossSk(_m(m['sk'])),
        spr = _m(m['spr']),
        sprX = _m(m['sprX']),
        fx = m['fx'],
        sayStart = (_m(m['say'])['start'] as List).cast<String>(),
        sayWin = _m(m['say'])['win'],
        sayLose = _m(m['say'])['lose'];
  final String n, fx, sayWin, sayLose;
  final int tries, ri, lose;
  final num lim, hp0, hpG, atk, atkG, santaX;
  final EvBossSk sk;
  final Map<String, dynamic> spr, sprX;
  final List<String> sayStart;

  /// 이기면 받는 재화 (웹 boss.win: min(60, 20 + 2×단계))
  int win(int st) => math.min(60, 20 + 2 * st);

  /// 단계 첫 돌파 보상 (웹 boss.mile: 10단계마다 전설 만능 2장, 5단계마다 이삭 30)
  List<Map<String, dynamic>>? mile(int st) => st % 10 == 0
      ? [
          {'k': 'lcard', 'n': 2, 'alt': 60}
        ]
      : st % 5 == 0
          ? [
              {'k': 'gem', 'n': 30}
            ]
          : null;
}

class EvShopItem {
  EvShopItem(Map<String, dynamic> m) : k = m['k'], r = _ml(m['r']), p = asNum(m['p']).toInt(), lim = asNum(m['lim']).toInt(), hot = truthy(m['hot']), day = truthy(m['day']);
  final String k;
  final List<Map<String, dynamic>> r;
  final int p, lim;
  final bool hot;

  /// 하루 한도 (신년축제 윷, 웹 it.day — 오늘 칸 yut.shop 에 셈)
  final bool day;
}

class EventDef {
  EventDef(this.m)
      : id = m['id'],
        n = m['n'],
        start = m['start'],
        end = m['end'],
        shopEnd = m['shopEnd'],
        xmas = (m['xmas'] as List?)?.cast<String>(),
        curN = _m(m['cur'])['n'],
        curImg = (_m(m['cur'])['img'] as String).replaceFirst('assets/', 'assets/game/'),
        shopN = m['shopN'],
        art = _m(m['art']).cast<String, String>(),
        bat = m['bat'] == null ? null : _m(m['bat']),
        att = [for (final d in (m['att'] as List? ?? const [])) _ml(d)],
        boss = m['boss'] == null ? null : EvBossDef(_m(m['boss'])),
        shop = [for (final x in (m['shop'] as List? ?? const [])) EvShopItem(_m(x))],
        comp = m['comp'],
        xm = m['xm'] == null ? null : _m(m['xm']),
        mg = m['mg'],
        lines = _m(m['lines']),
        curS = _m(m['cur'])['s'] as String?,
        sym = m['sym'] as String?,
        col = m['col'] as String?,
        sky = m['sky'] as String?,
        yut = m['yut'] == null ? null : EvYutDef(_m(m['yut'])),
        bok = [for (final x in (m['bok'] as List? ?? const [])) (asNum((x as List)[0]), _ml(x[1]))],
        first = m['first'] == null ? null : _m(m['first']);
  final Map<String, dynamic> m;
  final String id, n, start, end, shopEnd, curN, curImg, shopN;

  /// 짧은 재화 이름 (출석 칸, 웹 cur.s) · 떠오르는 글자 기호·색 (웹 sym·col) · 하늘 효과 (웹 sky: 'lantern')
  final String? curS, sym, col, sky;

  /// 신년축제 윷놀이 판 (웹 E.yut) · 복주머니 확률표 [확률, 보상] (웹 E.bok) · 새해 첫날 (웹 E.first)
  final EvYutDef? yut;
  final List<(num, List<Map<String, dynamic>>)> bok;
  final Map<String, dynamic>? first;
  final List<String>? xmas;
  final Map<String, String> art;
  final Map<String, dynamic>? bat, xm;
  final List<List<Map<String, dynamic>>> att;
  final EvBossDef? boss;
  final List<EvShopItem> shop;
  final String? comp, mg;
  final Map<String, dynamic> lines;

  List<String> line(String k) => ((lines[k] as List?) ?? const []).cast<String>();

  /// 끝 장면 대사 (웹 lines.end(own))
  List<String> endLines(bool own) => yut != null
      ? [
          own ? 'm:몽글이|신년축제가 끝났어요. 저는 원정대에 남을게요… 졸리지만요, 메에.' : 'm:몽글이|신년축제가 끝났어요. 내년 새해에 또 만나요, 메에.',
          'sys:등불 상점은 1월 28일까지 열려 있어요. 남은 소원 등불은 그 뒤에 사라져요',
        ]
      : [
          own ? 'm:소복이|올해 눈꽃제도 끝이에요. 저는 계속 같이 있을게요, 소복!' : 'm:소복이|올해 눈꽃제도 끝이에요. 다음 겨울에 또 만나요, 소복!',
          'sys:눈꽃 상점은 1월 7일까지 열려 있어요. 남은 눈송이는 그 뒤에 사라져요',
        ];
}

/// 신년축제 윷 얻기·바퀴 보상 (웹 E.yut)
class EvYutDef {
  EvYutDef(Map<String, dynamic> m)
      : login = asNum(m['login']).toInt(),
        per = asNum(m['per']).toInt(),
        cap = asNum(m['cap']).toInt(),
        lap = _ml(m['lap']),
        laps = {for (final e in _m(m['laps']).entries) int.parse(e.key): _ml(e.value)};

  /// 매일 접속 윷 · 켜 둔 사냥 마물 몇 마리마다 1 · 하루 사냥 윷 한도
  final int login, per, cap;

  /// 한 바퀴마다 · 바퀴 수별 누적 보상
  final List<Map<String, dynamic>> lap;
  final Map<int, List<Map<String, dynamic>>> laps;

  /// 다음 바퀴 보상 (웹 yutNextLap)
  int? nextLap(int done) {
    final ks = laps.keys.toList()..sort();
    for (final k in ks) {
      if (k > done) return k;
    }
    return null;
  }
}

/// 윷판 칸 (웹 YUTB): 그림 위 자리(1024 기준) · 칸 보상 · 모서리 · 가운데
class YutCell {
  YutCell(this.k, Map<String, dynamic> m)
      : x = asNum((m['xy'] as List)[0]),
        y = asNum((m['xy'] as List)[1]),
        r = m['r'] == null ? null : _ml(m['r']),
        corner = truthy(m['corner']),
        mid = truthy(m['mid']);
  final String k;
  final num x, y;
  final List<Map<String, dynamic>>? r;
  final bool corner, mid;
}

final Map<String, YutCell> yutCells = {for (final e in wYutb.entries) e.key: YutCell(e.key, _m(e.value))};

/// 다음 칸 (웹 YUTN) · 모서리·가운데에 딱 멈춘 다음 번 지름길 (웹 YUT_SHORT)
final Map<String, String> yutNext = wYutn.cast<String, String>();
final Map<String, String> yutShort = wYutShort.cast<String, String>();

/// 윷 결과 (웹 YUTR): 평평한 면 수 0~4 → 모·도·개·걸·윷
class YutRes {
  YutRes(Map<String, dynamic> m) : n = m['n'], m = asNum(m['m']).toInt(), p = asNum(m['p']), more = truthy(m['more']);
  final String n;
  final int m;
  final num p;
  final bool more;
}

final List<YutRes> yutRes = [for (final x in wYutr) YutRes(_m(x))];

/// 설날 보너스 (웹 SEOL)
class SeolDef {
  SeolDef(Map<String, dynamic> m)
      : id = m['id'],
        n = m['n'],
        start = m['start'],
        end = m['end'],
        r = _ml(m['r']),
        gold = asNum(m['gold']),
        lines = (m['lines'] as List).cast<String>();
  final String id, n, start, end;
  final List<Map<String, dynamic>> r;
  final num gold;
  final List<String> lines;
}

final SeolDef seolDef = SeolDef(_m(wSeol));

/// 윷 하나 던진 결과 (웹 yutThrow 의 돌려주는 값)
class YutThrow {
  YutThrow(this.res, this.flat, this.from, this.path, this.cell, this.lap, this.got);
  final YutRes res;
  final int flat;
  final String from, cell;
  final List<String> path;
  final int lap;
  final List<Map<String, dynamic>> got;
}

/// 말 옮기기 (웹 yutMove: 칸 이름만 계산, 저장은 안 건드림) → (지나간 칸들, 들어간 대각선)
({List<String> path, String rt}) yutMove(String pos, String rt, int m) {
  var cur = yutCells.containsKey(pos) ? pos : 'o0';
  if (cur == 'o5') {
    rt = 'a';
  } else if (cur == 'o10' || cur == 'c') {
    rt = 'b';
  } else if (cur.startsWith('o')) {
    rt = '';
  }
  final path = <String>[];
  for (var k = 0; k < m; k++) {
    if (k == 0 && yutShort.containsKey(cur)) {
      cur = yutShort[cur]!;
    } else if (cur == 'c') {
      cur = rt == 'b' ? 'b3' : 'a3';
    } else {
      cur = yutNext[cur]!;
    }
    path.add(cur);
    if (cur == 'END') break;
  }
  return (path: path, rt: rt);
}

/// 같은 보상끼리 합치기 (모두 던지기·모두 열기 결과를 한 줄씩, 웹 evSum)
List<Map<String, dynamic>> evSum(List<Map<String, dynamic>> list) {
  final o = <Map<String, dynamic>>[];
  final keys = <String>[];
  for (final r in list) {
    final k = '${r['k']}|${r['id'] ?? ''}';
    final i = keys.indexOf(k);
    if (i >= 0 && r['n'] != null) {
      o[i]['n'] = asNum(o[i]['n']) + asNum(r['n']);
    } else if (i >= 0 && r['h'] != null) {
      o[i]['h'] = asNum(o[i]['h']) + asNum(r['h']);
    } else if (i < 0) {
      keys.add(k);
      o.add({...r});
    }
  }
  return o;
}

/// 이벤트 표 (웹 EVT)
final Map<String, EventDef> evts = {for (final e in wEvt.entries) e.key: EventDef(_m(e.value))};

class MgEvDef {
  MgEvDef(this.k, Map<String, dynamic> m)
      : ev = m['ev'],
        n = m['n'],
        from = m['from'],
        to = m['to'],
        settle = m['settle'],
        year = asNum(m['year']).toInt(),
        daily = asNum(m['daily']).toInt(),
        rew = [for (final r in m['rew'] as List) ((r as List)[0] as String, r[1] as String)];
  final String k, ev, n, from, to, settle;
  final int year, daily;
  final List<(String, String)> rew;
}

/// 미니게임 랭킹 표 (웹 MGEV)
final Map<String, MgEvDef> mgEvs = {for (final e in wMgev.entries) e.key: MgEvDef(e.key, _m(e.value))};

class SkinDef {
  SkinDef(this.k, Map<String, dynamic> m) : n = m['n'], spr = m['spr'], face = m['face'], how = m['how'];
  final String k, n, spr, face, how;

  /// 받은 해 꼬리표 (웹 SKINS.santa.tag)
  String tag(List<int> ys) => '${ys.join('·')} 선물 배달 TOP 10';
}

/// 외형 표 (웹 SKINS)
final Map<String, SkinDef> skinDefs = {for (final e in wSkins.entries) e.key: SkinDef(e.key, _m(e.value))};

/// 이벤트 한정 동료 (일반 카드 뽑기 제외, 웹 EVCARD)
final Set<String> evCards = {...wEvcard.keys};

typedef EvDates = ({num start, num end, num shop, num xs, num xe});

/// 보상 한 줄 (출석·상점·선물 공통 — 창에 보여 줄 것)
class EvRow {
  EvRow(this.kind, this.text, {this.sub = '', this.img});
  final String kind, text, sub;

  /// 칸 그림 (없으면 kind 로 고름)
  final String? img;
}

// ════════════════════ 계산 (화면 없이) ════════════════════
extension EventCalc on GameCalc {
  int get evNow => now + EvClock.skew;
  String evDay() => kstDay(evNow);

  /// 웹 evDates(E): 서버 날짜가 있으면 그 값, 없으면 표의 기본값
  EvDates evDates(EventDef e) {
    Map<String, dynamic>? r;
    for (final x in EvClock.rows ?? const <Map<String, dynamic>>[]) {
      if (x['id'] == e.id) r = x;
    }
    final x = asMap(r?['extra']) ?? const <String, dynamic>{};
    num pick(Object? a, Object? b) => (evT(a) ?? evT(b) ?? double.nan);
    final xl = x['xmas'] is List ? x['xmas'] as List : const [];
    var d = (
      start: pick(r?['start_at'], e.start),
      end: pick(r?['end_at'], e.end),
      shop: pick(r?['shop_end_at'], e.shopEnd),
      xs: e.xmas != null ? pick(xl.isNotEmpty ? xl[0] : null, e.xmas![0]) : double.nan,
      xe: e.xmas != null ? pick(xl.length > 1 ? xl[1] : null, e.xmas![1]) : double.nan,
    );
    final demo = EvClock.demo;
    if (demo != null && e.id == evDemoId()) {
      final n = evNow;
      final end = n + 12.5 * 864e5;
      d = (
        start: n - (demo == 'newyear1st' ? 0 : 3) * 864e5,
        end: end,
        shop: end + 7 * 864e5,
        xs: demo != 'snow' ? n - 864e5 : n + 7 * 864e5,
        xe: demo != 'snow' ? n + 3.5 * 864e5 : n + 12 * 864e5,
      );
    }
    return d;
  }

  /// 미리보기로 켜는 이벤트 (웹 evDemoId): newyear·newyear1st → 신년축제 · seol → 없음 · 그 밖 → 눈꽃제
  String evDemoId() {
    final d = EvClock.demo ?? '';
    return d.startsWith('newyear') ? 'newyear2027' : d == 'seol' ? '' : evMain;
  }

  /// 'pre' 열리기 전 · 'on' 기간 중 · 'shop' 상점만 · 'off' 끝 (웹 evPhase)
  String evPhase(EventDef e) {
    final t = evNow, d = evDates(e);
    return t < d.start
        ? 'pre'
        : t < d.end
            ? 'on'
            : t < d.shop
                ? 'shop'
                : 'off';
  }

  /// 크리스마스 주간인지 (웹 evXmas)
  bool evXmas(EventDef e) {
    if (e.xm == null || evPhase(e) != 'on') return false;
    final d = evDates(e), t = evNow;
    return t >= d.xs && t < d.xe;
  }

  bool evOpen() => s.best >= evOpenLand;

  /// 지금 화면에 보일 이벤트 (기간 중 → 상점만 순, 웹 evList)
  List<EventDef> evList() => [for (final e in evts.values) if (const ['on', 'shop'].contains(evPhase(e))) e];

  EventDef? evCur() {
    final l = evList();
    for (final e in l) {
      if (evPhase(e) == 'on') return e;
    }
    return l.isEmpty ? null : l.first;
  }

  /// 이벤트 저장 칸 (모양이 깨졌으면 기본값, 웹 evS)
  Map<String, dynamic> evS(String id) {
    var all = s.raw['evs'];
    if (all is! Map) all = s.raw['evs'] = <String, dynamic>{};
    final evs = all;
    var e = evs[id];
    if (e is! Map) e = evs[id] = <String, dynamic>{};
    final em = e;
    Map<String, dynamic> d() => <String, dynamic>{
          'sf': 0,
          'day': <String, dynamic>{'d': '', 'bat': 0, 'kc': 0},
          'boss': <String, dynamic>{'d': '', 'n': 0, 'st': 1, 'best': 0, 'mile': <String, dynamic>{}, 'ref': 0},
          'att': <String, dynamic>{'last': '', 'cnt': 0},
          'shop': <String, dynamic>{},
          'seen': <String, dynamic>{'start': 0, 'end': 0, 'xmas': 0, 'mgEnd': 0, 'warn': ''},
          'xm': <String, dynamic>{'gift': <String, dynamic>{}, 'tree': '', 'days': <String, dynamic>{}},
          'mg': <String, dynamic>{'d': '', 'n': 0, 'best': 0},
          'hi': 0,
          // 신년축제: 윷(n 가진 개수 · pos 말 칸 · rt 들어간 대각선 · laps 바퀴 · d 오늘 · dl 오늘 접속 윷 · bat 오늘 전투 윷 · kc 처치 · shop 오늘 상점 윷)
          // · 복주머니(n · free 무료 받은 날) · 첫날 선물
          'yut': <String, dynamic>{'n': 0, 'pos': 'o0', 'rt': '', 'laps': 0, 'd': '', 'dl': '', 'bat': 0, 'kc': 0, 'shop': 0},
          'bok': <String, dynamic>{'n': 0, 'free': ''},
          'first': 0,
        };
    final def = d();
    bool sameType(Object? a, Object? b) => (a is num && b is num) || (a is String && b is String) || (a is Map && b is Map) || (a is bool && b is bool);
    for (final k in def.keys) {
      final v = em[k];
      if (v == null || !sameType(v, def[k]) || v is List) em[k] = def[k];
    }
    for (final k in const ['day', 'boss', 'seen', 'xm', 'mg', 'yut', 'bok']) {
      final sub = em[k] as Map, dd = def[k] as Map;
      for (final j in dd.keys) {
        final v = sub[j];
        if (v == null || !sameType(v, dd[j])) sub[j] = dd[j];
      }
    }
    num fl(Object? v) {
      final n = v is num ? v : num.tryParse('$v') ?? 0;
      return n.isFinite ? n.floor() : 0;
    }

    em['sf'] = math.min(1e7, math.max(0, fl(em['sf']))).toInt();
    final b = em['boss'] as Map;
    b['st'] = math.min(999, math.max(1, fl(b['st']))).toInt();
    b['best'] = math.min(999, math.max(0, fl(b['best']))).toInt();
    // QA 0.0.7 (2026-11-08): 망가진 저장의 횟수 칸 (음수·소수·글자) — 음수 출석 칸이면 보상 표 밖을 읽어 멈췄고,
    // 음수 횟수면 하루 한도보다 더 받을 수 있었음. 정상 저장 값은 그대로 (0 이상 정수).
    int cnt(Object? v) => math.max(0, fl(v)).toInt();
    b['n'] = cnt(b['n']);
    final a = em['att'] as Map;
    final def0 = evts[id];
    a['cnt'] = def0 == null ? cnt(a['cnt']) : math.min(def0.att.length, cnt(a['cnt']));
    if (a['last'] is! String) a['last'] = '';
    final day = em['day'] as Map, mg = em['mg'] as Map;
    day['bat'] = cnt(day['bat']);
    if (!(asNum(day['kc']) >= 0)) day['kc'] = 0;
    mg['n'] = cnt(mg['n']);
    mg['best'] = cnt(mg['best']);
    em['hi'] = cnt(em['hi']);
    // 신년축제 (웹과 같게): 윷·바퀴·복주머니 0~9999 · 말은 판 위 칸만 · 대각선은 '', 'a', 'b'
    final y = em['yut'] as Map, bk = em['bok'] as Map;
    y['n'] = math.min(9999, cnt(y['n']));
    y['laps'] = math.min(9999, cnt(y['laps']));
    y['bat'] = cnt(y['bat']);
    y['shop'] = cnt(y['shop']);
    if (!(asNum(y['kc']) >= 0)) y['kc'] = 0;
    if (!yutCells.containsKey(y['pos'])) y['pos'] = 'o0';
    if (!const ['', 'a', 'b'].contains(y['rt'])) y['rt'] = '';
    bk['n'] = math.min(9999, cnt(bk['n']));
    final shop = em['shop'] as Map;
    for (final k in shop.keys.toList()) {
      var lim = 1 << 30;
      for (final it in def0?.shop ?? const <EvShopItem>[]) {
        if (it.k == k) lim = it.lim;
      }
      shop[k] = math.min(lim, cnt(shop[k]));
    }
    return em.cast<String, dynamic>();
  }

  /// 하루가 바뀌면 오늘 칸을 새로 (웹 evToday)
  Map<String, dynamic> evToday(Map<String, dynamic> e) {
    final t = evDay();
    if ((e['day'] as Map)['d'] != t) e['day'] = <String, dynamic>{'d': t, 'bat': 0, 'kc': 0};
    for (final k in const ['boss', 'mg']) {
      final b = e[k] as Map;
      if (b['d'] != t) {
        b['d'] = t;
        b['n'] = 0;
        b.remove('ad'); // 광고 +1 은 그날만 (0.0.12)
      }
    }
    final y = e['yut'] as Map?;
    if (y != null && y['d'] != t) {
      y['d'] = t;
      y['bat'] = 0;
      y['kc'] = 0;
      y['shop'] = 0;
      y.remove('ad');
    }
    return e;
  }

  // ── 이벤트 광고 +1 (0.0.12 다시 넣음: 이벤트마다 하루 1번) ──
  /// [k] 'yut' 신년축제 윷 1번 · 'boss' 눈사람 대장 도전 1번 · 'mg' 선물 배달 1판
  bool evAdCan(String id, String k) {
    final e = evts[id];
    if (e == null || evPhase(e) != 'on' || !evOpen()) return false;
    final x = evToday(evS(id));
    if (evBack(x)) return false;
    if (k == 'yut' && e.yut == null) return false;
    if (k == 'boss' && e.boss == null) return false;
    if (k == 'mg' && !evMgOn(e)) return false;
    final m = x[k];
    return m is Map && !truthy(m['ad']);
  }

  void evAdGive(String id, String k) {
    final x = evToday(evS(id)), m = x[k] as Map;
    m['ad'] = 1;
    if (k == 'yut') m['n'] = asNum(m['n']) + 1;
  }

  /// 시계 되돌림: 이 이벤트에서 본 가장 늦은 날보다 앞이면 true (그날 보상 없음, 웹 evBack)
  bool evBack(Map<String, dynamic> e) => dnum(evDay()) < asNum(e['hi']);
  void evTouch(Map<String, dynamic> e) => e['hi'] = math.max(asNum(e['hi']).toInt(), dnum(evDay()));

  /// 이벤트 재화 더하기 (상점이 닫힌 이벤트는 무시, 웹 evAdd)
  int evAdd(String id, num n) {
    final e = evts[id];
    if (e == null || !(n > 0) || !const ['on', 'shop'].contains(evPhase(e))) return 0;
    final s0 = evS(id);
    s0['sf'] = asNum(s0['sf']) + n.floor();
    return n.floor();
  }

  /// 끝난 이벤트(상점까지 닫힘)·표에 없는 옛 이벤트 저장 지우기 (웹 evClean)
  void evClean() {
    final all = s.raw['evs'];
    if (all is! Map) return;
    for (final id in all.keys.toList()) {
      final e = evts[id];
      if (e == null || evPhase(e) == 'off') all.remove(id);
    }
  }

  // ── 전투 눈송이: 처치 25마리마다 1, 하루 100 (방치 포함) ──
  /// 웹 evKill(n): 켜 둔 전투 처치. 돌려주는 값 = 이번에 얻은 재화 수 (화면 「❄ +1」).
  /// 신년축제 윷은 [onYut] 로 알려 줌 (화면 「🎲 윷 +1」)
  int evKill([int n = 1, void Function(EventDef e, int yut)? onYut]) {
    if (!truthy(s.raw['started']) || !evOpen()) return 0;
    var got = 0;
    for (final e in evList()) {
      final bat = e.bat;
      if (bat == null || evPhase(e) != 'on') continue;
      final x = evToday(evS(e.id)), day = x['day'] as Map, per = asNum(bat['per']), cap = asNum(bat['cap']);
      if (evBack(x)) continue;
      // 신년축제 윷: 켜 둔 사냥 마물 100마리마다 1 (하루 2) — 방치 처치는 세지 않음
      final yd = e.yut, y = x['yut'] as Map;
      if (yd != null && asNum(y['bat']) < yd.cap) {
        var yg = 0;
        y['kc'] = asNum(y['kc']) + n;
        while (asNum(y['kc']) >= yd.per && asNum(y['bat']) < yd.cap) {
          y['kc'] = asNum(y['kc']) - yd.per;
          y['bat'] = asNum(y['bat']) + 1;
          y['n'] = asNum(y['n']) + 1;
          yg++;
        }
        if (yg > 0) onYut?.call(e, yg);
      }
      if (asNum(day['bat']) >= cap) continue;
      evTouch(x);
      day['kc'] = asNum(day['kc']) + n;
      while (asNum(day['kc']) >= per && asNum(day['bat']) < cap) {
        day['kc'] = asNum(day['kc']) - per;
        day['bat'] = asNum(day['bat']) + 1;
        x['sf'] = asNum(x['sf']) + 1;
        got++;
      }
    }
    return got;
  }

  /// 방치(꺼 둔 동안) 처치 수: 방치 골드와 같은 계산 (웹 idleKills)
  num idleKills(num sec) {
    num dps = 0;
    for (final id in members()) {
      final t = stats(id);
      dps = dps + t.atk * t.aps * critE(t);
    }
    if (!(dps > 0)) return 0;
    return sec / (GameCalc.monHp(fightSt(), false) / dps + 1.2);
  }

  /// 웹 evIdle(sec): 방치 처치도 눈송이 (×idleK, 하루 한도 안). 돌려주는 값 = 얻은 재화
  int evIdle(num sec) {
    if (!evOpen()) return 0;
    var got = 0;
    for (final e in evList()) {
      final bat = e.bat;
      if (bat == null || evPhase(e) != 'on') continue;
      final x = evToday(evS(e.id)), day = x['day'] as Map, per = asNum(bat['per']), cap = asNum(bat['cap']), b0 = asNum(day['bat']);
      if (evBack(x)) continue;
      evTouch(x);
      day['kc'] = asNum(day['kc']) + idleKills(sec) * (bat['idleK'] == null ? 1 : asNum(bat['idleK']));
      while (asNum(day['kc']) >= per && asNum(day['bat']) < cap) {
        day['kc'] = asNum(day['kc']) - per;
        day['bat'] = asNum(day['bat']) + 1;
        x['sf'] = asNum(x['sf']) + 1;
      }
      if (asNum(day['bat']) >= cap) day['kc'] = 0;
      got += (asNum(day['bat']) - b0).toInt();
    }
    return got;
  }

  // ── 눈사람 대장 ──
  /// 기준 영지: 지금 되찾은 가장 먼 영지 (웹 evBossSt)
  int evBossSt() => math.max(1, math.min(s.best - 1, land));

  /// 이번 이벤트 첫 도전 때 고정한 기준 영지 (웹 evBossRef)
  int evBossRef(Map<String, dynamic>? e) {
    final r = e == null ? 0 : asNum((e['boss'] as Map)['ref']);
    return r > 0 ? math.min(r.toInt(), land) : evBossSt();
  }

  static num evBossHp(EvBossDef b, int stg, int ref) => GameCalc.monHp(ref, false) * Balance.bossHp * b.hp0 * math.pow(b.hpG, stg - 1);
  static num evBossAtk(EvBossDef b, int stg, int ref) => GameCalc.monAtk(ref, false) * Balance.bossAtk * b.atk * math.pow(b.atkG, stg - 1);
  int evTries(EventDef e, Map<String, dynamic> x) => e.boss!.tries + (truthy((x['boss'] as Map)['ad']) ? 1 : 0);
  int evTriesLeft(EventDef e) {
    final x = evToday(evS(e.id));
    return math.max(0, evTries(e, x) - asNum((x['boss'] as Map)['n']).toInt());
  }

  /// 눈사람 대장이 나오는 이벤트가 기간 중인지 (원정 일지 점수 「눈사람 대장 도전」, 웹 evPassSrc)
  bool evBossOn() => evts.values.any((e) => e.boss != null && evPhase(e) == 'on');

  // ── 이벤트 출석 14칸 ──
  bool evAttCan(EventDef e) {
    if (e.att.isEmpty || evPhase(e) != 'on' || !evOpen()) return false;
    final x = evS(e.id), a = x['att'] as Map;
    return asNum(a['cnt']) < e.att.length && a['last'] != evDay() && !evBack(x);
  }

  // ── 상점 ──
  int evShopLeft(EventDef e, EvShopItem it) =>
      it.lim - (it.day ? asNum((evToday(evS(e.id))['yut'] as Map)['shop']).toInt() : orNum(asMap(evS(e.id)['shop'])?[it.k], 0).toInt());

  /// 테두리·배지는 이미 가진 사람에게는 「받음」 (웹 evShopOwned)
  bool evShopOwned(EvShopItem it) => it.r.any((r) => (r['k'] == 'frame' && pfHas(r['id'] as String)) || (r['k'] == 'badge' && bdHas(r['id'] as String)));

  /// 합류까지 남은 카드 (웹 evJoinLeft)
  int evJoinLeft(String id) => owned(id) ? 0 : math.max(0, 30 - orNum(asMap(s.raw['cards'])?[id], 0).toInt());

  // ── 크리스마스 주간 ──
  int evXmDay() => int.parse(evDay().split('-')[2]);

  /// 크리스마스 주간에 들어온 날 수 (배지 「메리 크리스마스」, 웹 evXmasCount)
  int evXmasCount() {
    var n = 0;
    final all = asMap(s.raw['evs']);
    if (all == null) return 0;
    for (final id in evts.keys) {
      final days = asMap(asMap(asMap(all[id])?['xm'])?['days']);
      if (days != null) n = math.max(n, days.length);
    }
    return n;
  }

  /// 크리스마스 트리가 서 있는 이벤트 (웹 evTreeE)
  EventDef? evTreeE() {
    if (!evOpen()) return null;
    for (final e in evts.values) {
      if (e.xm != null && evXmas(e)) return e;
    }
    return null;
  }

  // ── 미니게임 「선물 배달」 ──
  /// 판을 할 수 있는 때 (크리스마스 주간, 웹 evMgOn)
  bool evMgOn(EventDef e) => e.mg != null && mgEvs[e.mg] != null && (evXmas(e) || (const ['xmas', 'mg', 'mgrank'].contains(EvClock.demo) && e.id == evMain));

  /// 탭을 보일 때 (기록 시작 뒤 ~ 상점이 닫힐 때까지, 웹 evMgShow)
  bool evMgShow(EventDef e) => e.mg != null && mgEvs[e.mg] != null && evNow >= (evT(mgEvs[e.mg]!.from) ?? 0) && const ['on', 'shop'].contains(evPhase(e));

  int evMgLeft(EventDef e) {
    if (!evMgOn(e)) return 0;
    final mm = mgEvs[e.mg]!, x = evToday(evS(e.id)), g = x['mg'] as Map;
    return math.max(0, mm.daily + (truthy(g['ad']) ? 1 : 0) - asNum(g['n']).toInt());
  }

  /// 상단 버튼 빨간 점 (웹 evDot)
  bool evDot(EventDef e) {
    if (evPhase(e) != 'on') return false;
    final x = evToday(evS(e.id));
    if (evBack(x)) return false;
    final t = evDay(), xm = x['xm'] as Map;
    return evAttCan(e) ||
        (e.boss != null && evTriesLeft(e) > 0) ||
        (evXmas(e) && (!truthy(asMap(xm['gift'])?[t]) || xm['tree'] != t || evMgLeft(e) > 0)) ||
        (e.yut != null && asNum((x['yut'] as Map)['n']) > 0) ||
        (e.bok.isNotEmpty && bokFreeCan(e, x));
  }

  // ── 신년축제: 윷놀이 판 · 복주머니 · 새해 첫날 · 설날 ──
  /// 윷을 던질 수 있는 때 (웹 yutCan)
  bool yutCan(EventDef e) => e.yut != null && evPhase(e) == 'on' && evOpen();

  /// 오늘 무료 복주머니를 받을 수 있는지 (웹 bokFreeCan)
  bool bokFreeCan(EventDef e, Map<String, dynamic> x) => e.bok.isNotEmpty && evPhase(e) == 'on' && evOpen() && (x['bok'] as Map)['free'] != evDay() && !evBack(x);

  /// 복주머니 하나 고르기 (웹 bokPick: 0~100 사이 수로 확률표를 차례로 뺌)
  List<Map<String, dynamic>> bokPick(EventDef e, num Function() rnd) {
    var x = rnd() * 100;
    for (final (p, r) in e.bok) {
      if (x < p) return r;
      x -= p;
    }
    return e.bok.first.$2;
  }

  /// 오늘이 새해 첫날인지 (웹 evFirstDayNow: 미리보기 newyear1st 는 늘 첫날)
  bool evFirstDayNow(EventDef? e) => e?.first != null && evDay() == (EvClock.demo == 'newyear1st' ? evDay() : e!.first!['day']);

  /// 새해 첫날 선물을 받을 수 있는지 (웹 evFirstCan)
  bool evFirstCan(EventDef e) => e.first != null && evPhase(e) == 'on' && evOpen() && evFirstDayNow(e) && !truthy(evS(e.id)['first']) && !evBack(evS(e.id));

  /// 전투 하늘 소원 등불 이벤트 (웹 evSkyE — 효과 줄이기 확인은 화면 쪽)
  EventDef? evSkyE() {
    if (!evOpen()) return null;
    for (final e in evts.values) {
      if (e.sky != null && evPhase(e) == 'on') return e;
    }
    return null;
  }

  /// 설날 날짜 (웹 seolDates): 서버 줄이 있으면 그 값, 없으면 표의 기본값
  ({num start, num end}) seolDates() {
    Map<String, dynamic>? r;
    for (final x in EvClock.rows ?? const <Map<String, dynamic>>[]) {
      if (x['id'] == seolDef.id) r = x;
    }
    num pick(Object? a, Object? b) => (evT(a) ?? evT(b) ?? double.nan);
    var d = (start: pick(r?['start_at'], seolDef.start), end: pick(r?['end_at'], seolDef.end));
    if (EvClock.demo == 'seol') {
      final n = evNow;
      d = (start: n - 864e5, end: n + 2 * 864e5);
    }
    return d;
  }

  /// 설날 사흘 중인지 (웹 seolOn)
  bool seolOn() {
    if (!evOpen()) return false;
    final d = seolDates(), t = evNow;
    return t >= d.start && t < d.end;
  }

  /// 마르타의 떡국: 설날 동안 골드 +30% (웹 evGoldMul — 사냥·방치·시간당 골드)
  num evGoldMul() => seolOn() ? 1 + seolDef.gold : 1;

  // ── 외형 ──
  Map<String, dynamic> get _skins => asMap(s.raw['skins']) ?? (s.raw['skins'] = <String, dynamic>{});
  bool skinHas(String k) => s.raw['skins'] is Map && (s.raw['skins'] as Map)[k] is List && ((s.raw['skins'] as Map)[k] as List).isNotEmpty;

  /// 지금 입은 외형 (웹 skinOn)
  SkinDef? skinOn() {
    final k = s.raw['skin'];
    if (k is! String || k.isEmpty || skinDefs[k] == null || !skinHas(k)) return null;
    return skinDefs[k];
  }

  /// 그림 id: 카엘만 외형 그림 (카엘 촌장 제외, 웹 skinSpr·skinFace)
  String skinSpr(String id) => id == 'kael' ? (skinOn()?.spr ?? id) : id;
  String skinFace(String id) => id == 'kael' ? (skinOn()?.face ?? id) : id;

  /// 외형 받기 (y = 받은 해, 0 = 해 없음). 처음 받은 외형이면 바로 입음 (웹 skinGive)
  bool skinGive(String k, int y) {
    if (skinDefs[k] == null) return false;
    final sk = _skins;
    final a = sk[k] is List ? sk[k] as List : (sk[k] = <dynamic>[]);
    final nw = a.isEmpty;
    if (y > 0 && !a.contains(y)) {
      a.add(y);
      a.sort((p, q) => asNum(p).compareTo(asNum(q)));
    } else if (a.isEmpty) {
      a.add(0);
    }
    final cur = s.raw['skin'];
    if (nw && (cur is! String || cur.isEmpty)) s.raw['skin'] = k;
    return nw;
  }
}

// ════════════════════ 보상 주기 (출석·상점·선물·보스 첫 돌파 공통) ════════════════════
extension EventAct on GameActions {
  /// 웹 evGive(id, list): 보상을 넣고 보여 줄 줄을 돌려줌
  List<EvRow> evGive(String id, List<Map<String, dynamic>> list) {
    final e = evts[id]; // 설날(seol2027)은 이벤트 표에 없음 — 재화·윷 없이 선물만
    attA();
    final rows = <EvRow>[];
    for (final r in list) {
      final k = r['k'];
      if (k == 'sf' && e != null) {
        final x = c.evS(id);
        x['sf'] = asNum(x['sf']) + asNum(r['n']);
        rows.add(EvRow('sf', '${e.curN} +${fmt(asNum(r['n']))}', img: e.curImg));
      } else if (k == 'yut' && e != null) {
        final y = c.evS(id)['yut'] as Map;
        y['n'] = asNum(y['n']) + asNum(r['n']);
        rows.add(EvRow('yut', '윷 +${asNum(r['n']).toInt()}', sub: '윷놀이 탭에서 던져요', img: 'assets/game/event/yut_front.png'));
      } else if (k == 'bok' && e != null) {
        final b = c.evS(id)['bok'] as Map;
        b['n'] = asNum(b['n']) + asNum(r['n']);
        rows.add(EvRow('bok', '복주머니 +${asNum(r['n']).toInt()}', sub: '복주머니 탭에서 열어요', img: 'assets/game/ui/item_bok.png'));
      } else if (k == 'evcard') {
        final cid = r['id'] as String, n = asNum(r['n']).toInt();
        final cards = asMap(s.raw['cards']) ?? (s.raw['cards'] = <String, dynamic>{});
        cards[cid] = orNum(cards[cid], 0) + n;
        c.stat('card', n);
        final left = c.evJoinLeft(cid);
        rows.add(EvRow('evcard', '${comps[cid]!.n} 카드 +$n',
            sub: left > 0 ? '합류까지 $left장' : c.owned(cid) ? '★ 올리기에 써요' : '원정대 → 카드 탭에서 맞이해요', img: 'assets/game/portraits/portrait_${cid}_idle.png'));
      } else if (k == 'frame') {
        final fid = r['id'] as String;
        final u = asMap(s.raw['pfUnl']) ?? (s.raw['pfUnl'] = <String, dynamic>{});
        if (!truthy(u[fid])) {
          u[fid] = 1;
          (asMap(s.raw['pfNew']) ?? (s.raw['pfNew'] = <String, dynamic>{}))['f_$fid'] = 1;
        }
        rows.add(EvRow('frame', '테두리 「${decoName(pframes, fid)}」', sub: '프로필에서 쓸 수 있어요', img: frameAsset(fid)));
      } else if (k == 'badge') {
        final bid = r['id'] as String;
        final u = asMap(s.raw['bdUnl']) ?? (s.raw['bdUnl'] = <String, dynamic>{});
        if (!truthy(u[bid])) {
          u[bid] = 1;
          (asMap(s.raw['pfNew']) ?? (s.raw['pfNew'] = <String, dynamic>{}))['b_$bid'] = 1;
        }
        rows.add(EvRow('badge', '배지 「${decoName(badges, bid)}」', sub: '프로필에서 대표 배지로 달 수 있어요', img: badgeAsset(bid)));
      } else {
        final g = attGive(r).$2;
        rows.add(EvRow(g.kind, g.text, sub: g.sub));
      }
    }
    c.pfCheck();
    return rows;
  }

  /// 눈사람 대장 도전 시작 (웹 evBossStart 의 확인·기록 부분). 막히면 알림 글, 되면 null
  ({String? err, int stg, bool santa, int ref}) evBossBegin(String id, {bool inCh = false}) {
    final e = evts[id];
    const none = (err: '', stg: 0, santa: false, ref: 0);
    if (e == null || e.boss == null) return none;
    if (!c.evOpen()) return (err: '${e.n}은(는) 영지 $evOpenLand부터 함께해요', stg: 0, santa: false, ref: 0);
    if (c.evPhase(e) != 'on') return (err: '눈사람 대장은 이벤트 기간에만 나와요', stg: 0, santa: false, ref: 0);
    final x = c.evToday(c.evS(id)), b = x['boss'] as Map;
    if (c.evBack(x)) return (err: evBackMsg, stg: 0, santa: false, ref: 0);
    if (asNum(b['n']) >= c.evTries(e, x)) return (err: '오늘 도전을 다 했어요. 내일 다시 와요', stg: 0, santa: false, ref: 0);
    if (inCh) return (err: '지금 하는 도전을 먼저 끝내요', stg: 0, santa: false, ref: 0);
    b['n'] = asNum(b['n']) + 1;
    if (!(asNum(b['ref']) > 0)) b['ref'] = c.evBossSt();
    c.evTouch(x);
    passAdd('snow');
    return (err: null, stg: asNum(b['st']).toInt(), santa: c.evXmas(e), ref: c.evBossRef(x));
  }

  /// 눈사람 대장 결과 (웹 evBossWin·evBossLose 의 보상 부분) → (받은 재화, 첫 돌파 보상 줄)
  (int, List<EvRow>) evBossResult(String id, bool won, int stg, bool santa) {
    final e = evts[id]!, b = e.boss!, x = c.evS(id), bs = x['boss'] as Map;
    if (!won) {
      x['sf'] = asNum(x['sf']) + b.lose;
      return (b.lose, const []);
    }
    final sf = (b.win(stg) * (santa ? b.santaX : 1)).toInt();
    x['sf'] = asNum(x['sf']) + sf;
    bs['st'] = math.max(asNum(bs['st']).toInt(), stg + 1);
    bs['best'] = math.max(asNum(bs['best']).toInt(), stg);
    final mile = asMap(bs['mile']) ?? (bs['mile'] = <String, dynamic>{});
    final mr = !truthy(mile['$stg']) ? b.mile(stg) : null;
    var rows = const <EvRow>[];
    if (mr != null) {
      mile['$stg'] = 1;
      rows = evGive(id, mr);
    }
    return (sf, rows);
  }

  /// 이벤트 출석 받기 (웹 evAttClaim) → (몇 번째, 받은 줄) 또는 알림 글
  ({String? err, int i, List<EvRow> rows}) evAttClaim(String id) {
    final e = evts[id]!, x = c.evS(id), a = x['att'] as Map;
    if (c.evBack(x)) return (err: evBackMsg, i: 0, rows: const []);
    if (!c.evAttCan(e)) return (err: asNum(a['cnt']) >= e.att.length ? '출석 ${e.att.length}칸을 모두 채웠어요' : '오늘은 이미 받았어요. 내일 또 만나요', i: 0, rows: const []);
    final i = asNum(a['cnt']).toInt();
    a['cnt'] = i + 1;
    a['last'] = c.evDay();
    c.evTouch(x);
    return (err: null, i: i, rows: evGive(id, e.att[i]));
  }

  /// 상점 사기 (웹 evBuy)
  ({String? err, List<EvRow> rows}) evBuy(String id, String k) {
    final e = evts[id]!, x = c.evS(id);
    EvShopItem? it;
    for (final s0 in e.shop) {
      if (s0.k == k) it = s0;
    }
    if (it == null || !const ['on', 'shop'].contains(c.evPhase(e))) return (err: '', rows: const []);
    if (c.evShopLeft(e, it) <= 0 || c.evShopOwned(it)) return (err: '더 살 수 없어요', rows: const []);
    if (it.r.any((r) => r['k'] == 'lcard') && !lcardCan()) return (err: '전설 동료 카드가 나오기 시작하면 살 수 있어요', rows: const []);
    if (it.r.any((r) => r['k'] == 'evcard' && c.recStar(r['id'] as String) >= c.starMax(r['id'] as String))) return (err: '별을 모두 모았어요', rows: const []);
    if (asNum(x['sf']) < it.p) return (err: '${e.curN}이(가) 부족해요', rows: const []);
    x['sf'] = asNum(x['sf']) - it.p;
    if (it.day) {
      final y = c.evToday(x)['yut'] as Map;
      y['shop'] = asNum(y['shop']) + 1;
    } else {
      final shop = x['shop'] as Map;
      shop[k] = orNum(shop[k], 0) + 1;
    }
    return (err: null, rows: evGive(id, it.r));
  }

  /// 크리스마스 주간 오늘 들어옴 기록 (배지 「메리 크리스마스」, 웹 evXmasCheck 앞부분) → 기록했으면 true
  bool evXmasMark(EventDef e) {
    if (!c.evXmas(e) || !c.evOpen()) return false;
    final x = c.evS(e.id), t = c.evDay(), days = (x['xm'] as Map)['days'] as Map;
    if (c.evBack(x) || truthy(days[t])) return false;
    days[t] = 1;
    c.evTouch(x);
    c.pfCheck();
    return true;
  }

  /// 산타 피트 오늘 선물 (25일은 큰 선물, 웹 evGiftSheet) → null 이면 줄 것 없음
  ({bool big, List<EvRow> rows})? evGift(String id) {
    final e = evts[id]!, x = c.evS(id), t = c.evDay(), gift = (x['xm'] as Map)['gift'] as Map;
    if (!c.evXmas(e) || truthy(gift[t]) || c.evBack(x)) return null;
    final xm = e.xm!, big = c.evXmDay() == asNum(_mm(xm['big'])['day']);
    gift[t] = 1;
    c.evTouch(x);
    return (big: big, rows: evGive(id, big ? _ml(_mm(xm['big'])['r']) : _ml(xm['gift'])));
  }

  /// 마을 광장 트리 선물 (하루 1번, 3가지 중 하나, 웹 evTreeHit) → 알림 글 또는 받은 줄
  ({String? err, List<EvRow> rows}) evTreeTake(EventDef e) {
    final x = c.evS(e.id), t = c.evDay(), xm = x['xm'] as Map;
    if (c.evBack(x)) return (err: evBackMsg, rows: const []);
    if (xm['tree'] == t) return (err: '🎄 오늘 선물은 받았어요. 내일 또 생겨요', rows: const []);
    xm['tree'] = t;
    c.evTouch(x);
    final opts = e.xm!['tree'] as List, r = _ml(opts[(rng.next() * opts.length).floor()]);
    return (err: null, rows: evGive(e.id, r));
  }

  // ── 신년축제 ──
  /// 윷 하나 던지기 (웹 yutThrow) → 결과 또는 null (던질 수 없음). 보상은 아직 안 줌
  YutThrow? yutThrow(String id, [num Function()? rnd]) {
    final e = evts[id];
    if (e == null) return null;
    final x = c.evToday(c.evS(id)), y = x['yut'] as Map, yd = e.yut;
    if (yd == null || !c.yutCan(e) || c.evBack(x) || asNum(y['n']) <= 0) return null;
    rnd ??= rng.next;
    var flat = 0;
    for (var i = 0; i < 4; i++) {
      if (rnd() < .5) flat++;
    }
    final res = yutRes[flat], from = y['pos'] as String, mv = yutMove(from, y['rt'] as String, res.m), end = mv.path.last;
    y['n'] = asNum(y['n']) - 1;
    final got = <Map<String, dynamic>>[];
    var lap = 0;
    if (end == 'END') {
      y['laps'] = asNum(y['laps']) + 1;
      lap = asNum(y['laps']).toInt();
      y['pos'] = 'o0';
      y['rt'] = '';
      got.addAll([...yd.lap, ...?yd.laps[lap]]);
    } else {
      y['pos'] = end;
      y['rt'] = mv.rt;
      got.addAll(yutCells[end]!.r ?? const []);
    }
    if (res.more) y['n'] = asNum(y['n']) + 1; // 윷·모: 한 번 더
    c.evTouch(x);
    return YutThrow(res, flat, from, mv.path, end, lap, got);
  }

  /// 윷 던지기 (웹 yutGo): all 이면 가진 윷(한 번 더·모서리 칸 윷 포함)을 한꺼번에.
  /// → 알림 글, 또는 (한 번 결과 | 모두 던진 횟수·결과별 수·바퀴·모서리 윷) + 받은 줄
  ({String? err, YutThrow? one, int n, Map<String, int> cnt, int laps, int yg, List<EvRow> rows}) yutGo(String id, bool all, [num Function()? rnd]) {
    const no = <EvRow>[];
    final e = evts[id]!, x = c.evToday(c.evS(id)), y = x['yut'] as Map;
    ({String? err, YutThrow? one, int n, Map<String, int> cnt, int laps, int yg, List<EvRow> rows}) fail(String m) =>
        (err: m, one: null, n: 0, cnt: const {}, laps: 0, yg: 0, rows: no);
    if (c.evBack(x)) return fail(evBackMsg);
    if (!c.yutCan(e)) return fail('윷놀이는 ${e.n} 기간에만 던질 수 있어요');
    if (asNum(y['n']) <= 0) return fail('윷이 없어요. 매일 접속·사냥·출석·${e.shopN}에서 얻어요');
    if (!all) {
      final r = yutThrow(id, rnd);
      if (r == null) return fail('');
      return (err: null, one: r, n: 1, cnt: {r.res.n: 1}, laps: r.lap > 0 ? 1 : 0, yg: 0, rows: evGive(id, r.got));
    }
    final got = <Map<String, dynamic>>[], cnt = <String, int>{};
    var n = 0, laps = 0, yg = 0;
    for (var k = 0; k < 2000; k++) {
      final r = yutThrow(id, rnd);
      if (r == null) break;
      n++;
      cnt[r.res.n] = (cnt[r.res.n] ?? 0) + 1;
      if (r.lap > 0) laps++;
      // 모서리 칸 윷은 바로 넣어서 이어서 던짐
      for (final g in r.got) {
        if (g['k'] == 'yut') {
          y['n'] = asNum(y['n']) + asNum(g['n']);
          yg += asNum(g['n']).toInt();
        } else {
          got.add(g);
        }
      }
    }
    return (err: null, one: null, n: n, cnt: cnt, laps: laps, yg: yg, rows: evGive(id, evSum(got)));
  }

  /// 복주머니 (웹 bokGo): k = 'free'(오늘 무료 받기) · 'one' · 'all' → 알림 글 또는 연 개수·받은 줄
  ({String? err, int n, List<EvRow> rows}) bokGo(String id, String k, [num Function()? rnd]) {
    final e = evts[id]!, x = c.evToday(c.evS(id)), b = x['bok'] as Map;
    if (c.evBack(x)) return (err: evBackMsg, n: 0, rows: const []);
    if (k == 'free') {
      if (!c.bokFreeCan(e, x)) return (err: '오늘 무료 복주머니는 받았어요. 내일 또 생겨요', n: 0, rows: const []);
      b['free'] = c.evDay();
      b['n'] = asNum(b['n']) + 1;
      c.evTouch(x);
      return (err: null, n: 1, rows: const []);
    }
    if (!const ['on', 'shop'].contains(c.evPhase(e))) return (err: '', n: 0, rows: const []);
    if (asNum(b['n']) <= 0) return (err: '복주머니가 없어요', n: 0, rows: const []);
    final n = k == 'all' ? asNum(b['n']).toInt() : 1, got = <Map<String, dynamic>>[];
    for (var i = 0; i < n; i++) {
      got.addAll(c.bokPick(e, rnd ?? rng.next));
    }
    b['n'] = asNum(b['n']) - n;
    return (err: null, n: n, rows: evGive(id, evSum(got)));
  }

  /// 매일 접속 윷 (웹 yutDaily: 기간 중 그날 처음) → 받은 수 (0 이면 없음)
  int yutDaily(EventDef e) {
    final yd = e.yut;
    if (yd == null || !c.yutCan(e)) return 0;
    final x = c.evToday(c.evS(e.id)), y = x['yut'] as Map, t = c.evDay();
    if (c.evBack(x) || y['dl'] == t) return 0;
    y['dl'] = t;
    y['n'] = asNum(y['n']) + yd.login;
    c.evTouch(x);
    return yd.login;
  }

  /// 새해 첫날 선물 (웹 evFirstSheet 의 보상 부분) → 받은 줄 또는 null
  List<EvRow>? evFirstTake(String id) {
    final e = evts[id];
    if (e == null) return null;
    final x = c.evS(id); // 웹처럼 먼저 저장 칸을 만듦 (evFirstSheet 의 e = evS(id))
    if (!c.evFirstCan(e)) return null;
    x['first'] = 1;
    c.evTouch(x);
    return evGive(id, [..._ml(e.first!['r']), const {'k': 'badge', 'id': 'firstday'}]);
  }

  /// 설날 오늘 선물 (웹 seolCheck 의 보상 부분) → (처음 받는 날인지, 받은 줄) 또는 null
  ({bool first, List<EvRow> rows})? seolTake() {
    if (!c.seolOn()) return null;
    var sl = s.raw['seol'];
    if (sl is! Map) sl = s.raw['seol'] = <String, dynamic>{'d': <String, dynamic>{}, 'hi': 0};
    if (sl['d'] is! Map) sl['d'] = <String, dynamic>{};
    final d = sl['d'] as Map, t = c.evDay();
    if (truthy(d[t]) || dnum(t) < asNum(sl['hi'] ?? 0)) return null;
    d[t] = 1;
    sl['hi'] = math.max(asNum(sl['hi'] ?? 0).toInt(), dnum(t));
    return (first: d.length == 1, rows: evGive(seolDef.id, seolDef.r));
  }
}

Map<String, dynamic> _mm(Object? v) => (v as Map).cast<String, dynamic>();

/// 테두리·배지 이름 (웹 PFN·BDN)
String decoName(List<Deco> l, String k) {
  for (final d in l) {
    if (d.k == k) return d.n;
  }
  return k;
}
