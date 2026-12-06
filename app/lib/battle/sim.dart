/// 자동 전투 — 웹 index.html 「전투」「특수 스킬」 구역의 step()/spawn()/castSkill() 등을 그대로 옮긴 것.
///
/// 화면과 분리된 순수 계산이다. Flame 화면([BattleGame])은 매 프레임 [step] 을 부르고
/// 여기 있는 상태(원정대·마물·효과·글자)를 그리기만 한다.
///
/// **난수를 쓰는 순서까지 웹과 같다.** 그래서 같은 씨앗(seed)을 넣으면 웹과 똑같이 싸운다.
/// test/battle_parity_test.dart 가 웹 코드를 Node 로 돌린 결과와 프레임 단위로 비교한다.
library;

import 'dart:math' as math;

import '../core/bond.dart';
import '../core/boss_ready.dart';
import '../core/calc.dart';
import '../core/challenge.dart';
import '../core/data.dart';
import '../core/event.dart';
import '../core/fmt.dart';
import '../core/js.dart';
import '../core/profile_data.dart';
import '../core/rng.dart';
import '../core/state.dart';
import '../core/village.dart';
import 'battle_data.dart';

/// 원정대 한 명의 전투 상태 (웹 P[id])
class Member {
  Member({required this.hp, required this.cd});
  num hp, cd;
  num swing = 0, hit = 0, sg = 0;
  bool down = false;

  /// 눈사람 대장 「눈덩이 굴리기」: 느려짐 남은 시간 (웹 P[id].slow)
  num slow = 0;

  /// 덕배 「보양 수라상」: 쓰러질 피해를 한 번 버팀 (웹 P[id].guts)
  bool guts = false;

  /// 버치 「벌통 방패」: 남은 시간·세기 (웹 P[id].bsh·bshK)
  num bsh = 0, bshK = 1;

  /// 오스카 「밀랍 방패」: 남은 보호막 양 (웹 P[id].ward)
  num ward = 0;

  /// 루시안 「불사조의 만찬」: 쓰러지면 한 번 체력 50%로 부활 (웹 P[id].phx)
  bool phx = false;

  /// 바오 「찜통 뚜껑」: 남은 막기 횟수 (웹 P[id].blk)
  int blk = 0;
}

/// 마물 한 마리 (웹 mons[] 원소)
class Mon {
  Mon({
    required this.x, required this.lane, required this.hp, required this.max, required this.atk,
    this.boss = false, this.lord = false, required this.cd, this.alt = false, this.gob = false,
    this.mv, this.cdm, this.life, this.dem = false, this.ghost, this.guard = false,
    this.ri, this.balt = false, this.shell = false, this.snow, this.santa = false,
  });

  /// 눈사람 대장: 이벤트 id · 크리스마스 주간 산타 눈사람 (웹 m.snow·m.santa)
  final String? snow;
  final bool santa;
  num x, lane, hp, max, atk, cd;
  bool boss, lord, alt, gob;
  /// 왕도: dem = 마왕 발타사르, ghost = 군단장 잔영(지역 번호 0~4), guard = 마왕 근위대장
  bool dem, guard;
  int? ghost;
  /// 마왕 2단계, 다음 봉인의 파동까지 남은 시간
  bool ph2 = false;
  num sealT = 0;
  num? mv, cdm, life;
  num hit = 0, dead = 0, sw = 0, slow = 0, bind = 0, psn = 0, psnD = 0, psnT = 0;
  /// 베릴 「약점 감정」 취약(받는 피해 ×vulM), 토비 밀쳐냄(그림만), 카라 화상(0.5초마다 brnD)
  num vul = 0, vulM = 1.3, kb = 0, brn = 0, brnD = 0, brnT = 0;
  /// 묶임 종류: 'net' 넬라 그물 · 'stun' 기절 (그림만 다름)
  String? bindK;

  /// 2026-10-27 새 동료: 마리 먹물(공격력 −weakK) · 반 데르 홀림(다른 적을 charmD 로 공격) · 젬젬 수정 표식(쓰러지면 gemD 폭발)
  num weak = 0, weakK = 0, charm = 0, charmD = 0, gem = 0, gemD = 0;
  bool flee = false, gone = false;
  num? tx, barY;
  num y = 0;

  /// 도전: 그림을 고를 지역(ri) · 탑 100층 발타사르 그림(balt, 2단계 없음) · 시련 「단단한 껍질」(받는 피해 −50%)
  int? ri;
  bool balt, shell;
}

/// 도전 전투 상태 (웹 CH). 들어가도 S.stage·S.wave 는 그대로, 나오면 원래 영지 전투로 돌아감
class ChState {
  ChState.tower(this.f) : mode = 'tower', k = '', l = 0, ms = 0, gobAt = 1e9, info = towerInfo(f) {
    lim = info!.lim;
  }
  ChState.dun(this.k, this.l, this.ms, this.gobAt) : mode = 'dun', f = 0, info = null {
    lim = 30;
    t = dunT;
  }

  /// 눈사람 대장 (웹 CH.mode 'ev': ev·stg·santa·ref·skT·warned)
  ChState.ev(this.ev, this.stg, this.santa, this.ref) : mode = 'ev', f = 0, info = null, k = '', l = 0, ms = 0, gobAt = 1e9 {
    final b = evts[ev]!.boss!;
    lim = b.lim;
    skT = b.sk.every;
  }
  String ev = '';
  int stg = 0, ref = 0;
  bool santa = false, warned = false;
  num skT = 0;
  final String mode;
  final int f;
  final TowerInfo? info;
  num lim = 30;

  /// 추억 속 원정대 배수 (들어올 때 정함, 웹 CH.pm)
  num pm = 1;

  /// 'fight' 싸우는 중 · 'win'/'lose' 탑 결과 · 'done' 던전 끝
  String st = 'fight';
  // 던전
  final String k;
  final int l, ms;
  num t = 0, sp = 0;
  final num gobAt;
  int kills = 0;
  bool gob = false, gobOut = false;
}

class FloatText {
  FloatText(this.x, this.y, this.txt, this.col, this.size);
  num x, y, t = 0;
  final String txt;
  final int col;
  final num size;
}

class Proj {
  Proj({required this.x, required this.y, required this.tx, required this.ty, required this.d, required this.kind, this.big});
  final num x, y, tx, ty, d;
  final String kind;
  final num? big;
  num t = 0;
}

class Fx {
  Fx(this.k, this.x, this.y, this.size, this.d, this.vy);
  final String k;
  final num x, y, size, d, vy;
  num t = 0;

  /// 옆으로 날아가는 빠르기 (눈덩이, 웹 fx.vx)
  num vx = 0;
}

/// 한마디 말풍선
/// 마왕 대사 띠: [(누가, 대사)…] 를 2.6초씩
class BossTalk {
  BossTalk(this.lines);
  final List<(String, String)> lines;
  int i = 0;
  num t = 2.6;
}

/// 봉인의 파동 예고 (남은 초)
class SealWarn {
  num t = 2;
}

class Quip {
  Quip(this.who, this.txt);
  final String who, txt;
  num t = 3.2;

  /// 성주전 대사: 말풍선 대신 스킬 줄 위 대사 칸에 (전투 B-6, 웹 quip.ln)
  bool ln = false;
}

/// 성주 큰 공격 2초 전 경고 (전투 B-4, 웹 bigW)
class BigWarn {
  BigWarn(this.n, this.t);
  final String n;
  num t;
}

/// 같은 성주에게 두 번째로 졌을 때 (전투 C, 웹 bossLossSheet)
class BossLossEvent extends BattleEvent {
  BossLossEvent(this.st, this.n, this.left, this.first);
  final int st, n;
  final num left;
  final String? first;
}

/// 화면 가운데 띠 (영지 탈환! / 황금 고블린 출현!)
class StageBanner {
  StageBanner(this.txt, this.sub);
  final String txt, sub;
  num t = 2;
}

/// 보스 출현 경고
class Warn {
  Warn(this.cmd, [this.txt]);
  final bool cmd;
  /// 왕도 보스용 문구 (없으면 군단장/성주)
  final String? txt;
  num t = 1.4;
}

/// 스킬 컷인
class CutIn {
  CutIn(this.id);
  final String id;
  num t = 1.6;
}

/// 스킬 지속 효과 (웹 SKX)
class SkillTimers {
  num shield = 0, honey = 0, feast = 0, honeyTick = 0, bake = 0, mount = 0, mountK = 1, wall = 0;

  /// 덕배 불굴 남은 시간, 안단테 꿀벌 교향곡 (남은 시간·강화·다음 박자)
  num guts = 0, sym = 0, symK = 1, symTick = 0;

  /// 베티 「등불 밝히기」 치명타 확률↑, 엘름 「생명의 수액」 흡혈 (남은 시간·강화)
  num lamp = 0, lampK = 1, sap = 0, sapK = 1;

  /// 오스카 「밀랍 방패」 남은 시간 (웹 SKX.ward)
  num ward = 0;

  /// 뚝딱이 「금 나와라 뚝딱」 처치 골드↑ 남은 시간·강화 (웹 SKX.dok·dokK)
  num dok = 0, dokK = 1;

  /// 루시안 「불사조의 만찬」 부활 남은 시간 (웹 SKX.phx)
  num phx = 0;

  /// 2026-10-27 새 동료: 그룩 스튜(최대 체력↑) · 브루노 도발 · 바오 막기 · 플로라 꽃밭 (웹 SKX.stew·taunt·blk·bloom)
  num stew = 0, stewK = 1, taunt = 0, tauntK = 1, blk = 0, bloom = 0, bloomK = 1, bloomTick = 0;

  /// 사프란 「향신료 한 줌」 원정대 공격 +15% 남은 시간 (2부, 웹 SKX.spice)
  num spice = 0;

  /// 소복이 「눈꽃 조각」 원정대 치명타 피해 +40% 남은 시간·강화 (눈꽃제, 웹 SKX.flake·flakeK)
  num flake = 0, flakeK = 1;

  /// 몽글이 「포근한 양털 구름」 원정대 공격 속도 +30% 남은 시간·강화 (신년축제, 웹 SKX.wool·woolK)
  num wool = 0, woolK = 1;

  /// 폴리 「따라 해!」가 따라 쓸 마지막 스킬 (웹 SKX.lastSk)
  String lastSk = '';

  /// 카엘 촌장 「다 함께 울력」 남은 시간·공격 배수·공속 배수 (웹 ULB)
  num ul = 0, ulA = 1, ulS = 1;
}

/// 전투가 화면·저장에 알려야 할 일. 화면이 매 프레임 꺼내서 처리한다.
sealed class BattleEvent {}

class ToastEvent extends BattleEvent {
  ToastEvent(this.msg);
  final String msg;
}

/// 효과음 (앱에만 있음: boss · skill · gob)
class SoundEvent extends BattleEvent {
  SoundEvent(this.k);
  final String k;
}

/// 위쪽 진행 바에 잠깐 띄우는 소식 (웹 pillFlash · 성주 처치처럼 자주 나오는 것은 알림 대신)
class PillEvent extends BattleEvent {
  PillEvent(this.msg);
  final String msg;
}

class HapticEvent extends BattleEvent {
  HapticEvent(this.pattern);
  final List<int> pattern;
}

/// 영지 탈환 (보스 처치). [chapter]: 새 지역에 들어섬
class StageClearedEvent extends BattleEvent {
  StageClearedEvent(this.clearedStage, this.lord, this.chapter);
  final int clearedStage;
  final bool lord, chapter;
}

/// 이야기 사건(동료 합류 등) — 장면 보여 주기는 6단계
class StoryEvent extends BattleEvent {
  StoryEvent(this.id);
  final String id;
}

class RankUpEvent extends BattleEvent {
  RankUpEvent(this.rankIdx, this.gem);
  final int rankIdx;
  final num gem;
}

class GemEvent extends BattleEvent {
  GemEvent(this.n, this.why);
  final num n;
  final String why;
}

/// 황금 고블린 처치 전리품 (성유물은 장착·판매를 고르게 해야 함 → 4단계 장비 창)
class GoblinLootEvent extends BattleEvent {
  GoblinLootEvent(this.gold, this.gem, this.relic, this.cardId, this.rare, {this.sold = false});
  final num gold, gem;
  /// 자동 판매로 바로 팔렸으면 true (창 없이 알림 한 줄)
  final bool sold;
  final Relic relic;
  final String? cardId;

  /// 아주 드문 전리품: ['badge'|'frame', 이름]
  final List<(String, String)> rare;
}

class SkillTutorialEvent extends BattleEvent {}

/// 왕도 이야기 (웹 capChapter·capStory): 'road' 처음 왕도 입장 · 'roadAgain' 다시 입장 · 'cap56' · 'cap57'
class CapStoryEvent extends BattleEvent {
  CapStoryEvent(this.kind);
  final String kind;
}

/// 마왕 발타사르 처치 (웹 bossDemonWin): [first] 첫 처치, [bonus] 재탈환 추억
class DemonWinEvent extends BattleEvent {
  DemonWinEvent(this.first, this.bonus);
  final bool first;
  final int bonus;
}

/// 눈사람 대장 끝 (웹 evBossWin·evBossLose): 보상·결과 창은 화면 쪽 (GameActions.evBossResult)
class EvBossEndEvent extends BattleEvent {
  EvBossEndEvent(this.ev, this.won, this.stg, this.santa);
  final String ev;
  final bool won, santa;
  final int stg;
}

/// 2부 나라 장수 처치 (웹 p2Win): [first] 처음 해방(장면·동맹 창), [bonus] 재해방 추억
class P2WinEvent extends BattleEvent {
  P2WinEvent(this.a, this.first, this.bonus);
  final AllyDef a;
  final bool first;
  final int bonus;
}

/// 탑 층 돌파: [first] 처음 돌파, [r] 보상, [unlocked] 새로 얻은 배지·테두리 이름
class TowerWinEvent extends BattleEvent {
  TowerWinEvent(this.f, this.first, this.r, this.unlocked);
  final int f;
  final bool first;
  final Reward r;
  final List<String> unlocked;
}

class TowerLoseEvent extends BattleEvent {
  TowerLoseEvent(this.f);
  final int f;
}

/// 던전 끝 (별 0이면 입장권 돌려줌)
class DunEndEvent extends BattleEvent {
  DunEndEvent(this.k, this.l, this.kills, this.star, this.r, this.gob, this.newStar3);
  final String k;
  final int l, kills, star;
  final Reward? r;
  final bool gob, newStar3;
}

/// 원정대의 정: 함께 싸운 시간으로 ♥가 오름 (웹 step 맨 앞 affTick → affUp). 토스트·안내·관계 이야기는 화면 쪽 GameActions.affUp
class AffUpEvent extends BattleEvent {
  AffUpEvent(this.id, this.lv);
  final String id;
  final int lv;
}

class FightResetEvent extends BattleEvent {
  FightResetEvent(this.msg);
  final String msg;
}

/// 화면 배치 (웹 layout())
class BattleLayout {
  BattleLayout(this.ids, this.pos, this.py, this.dsc, this.front, this.s, this.top, this.bot);
  final List<String> ids;
  final Map<String, num> pos, py, dsc;
  final num front, s, top, bot;
}

class BattleSim {
  BattleSim(this.c, {KdRandom? rng, num? gobT, Set<String>? fxLoaded})
      : rng = rng ?? SystemRandom(),
        fxLoaded = fxLoaded ?? fxFrames.keys.toSet() {
    this.gobT = gobT ?? 150 + this.rng.next() * 120;
    c.bakeProbe = () => skx.bake > 0;
    c.ulProbe = () => skx.ul > 0 ? (a: skx.ulA, s: skx.ulS) : null;
    c.stewProbe = () => skx.stew > 0 ? 1 + .2 * skx.stewK : 1;
    c.spiceProbe = () => skx.spice > 0;
    c.woolProbe = () => skx.wool > 0 ? 1 + .3 * skx.woolK : 1;
  }

  final GameCalc c;
  final KdRandom rng;

  /// 원정 일지 점수·성장 패키지 연결 (웹 passAdd·passKill·growCheck). 화면 쪽이 GameActions 로 이어 줌
  void Function(String src)? onPass;
  void Function()? onKill;
  void Function()? onGrow;

  /// 그림을 불러온 효과 (웹 fxOk). 앱은 모두 있음.
  final Set<String> fxLoaded;

  /// 전투 화면 크기 (웹 W, Ht)
  num w = 390, ht = 330;

  // ── 웹 전역 변수들 ──
  late num gobT;
  Warn? warn;
  num shakeT = 0, shakeX = 0, shakeY = 0;
  StageBanner? banner;
  final Map<String, Member> party = {};
  List<Mon> mons = [];
  num spawnT = .5, bgX = 0, time = 0, bossT = 0, quipT = 6, flash = 0;
  List<FloatText> floats = [];
  List<Proj> proj = [];
  List<Fx> fxs = [];
  bool engaged = false;
  Quip? quip;
  CutIn? cut;

  // ── 전투 화면 개선 A~D (claude/PROTO_BATTLE_UI.md · 웹 hitBy·bossDmg·bossDown·sayLn·bigW·bossGoNow) — 화면에만 쓰고 저장 안 함 ──
  String hitBy = '';
  Map<String, num> bossDmg = {};
  List<String> bossDown = [];
  Quip? sayLn;
  BigWarn? bigW;

  /// 「바로 다시 도전」: 기다림(bossHold) 한 번 건너뜀
  bool bossGoNow = false;

  /// 기다림 안전장치 (0.0.12 기획 검토 3번, 저장 안 함, 웹 holdSince·holdDps): 켜 둔 채 10분 기다렸거나 그사이 화력이 올랐으면 한 번 도전
  num holdSince = -1, holdDps = 0;
  static const holdMax = 600;
  final SkillTimers skx = SkillTimers();
  final List<BattleEvent> events = [];
  /// 마왕 2단계 전환 멈춤 · 대사 띠 · 봉인의 파동 예고
  num holdT = 0;
  BossTalk? talk;
  SealWarn? seal;
  static const balTalkStart = [('발타사르', '왔구나, 루미나르. 이번 주인은… 괭이를 든 농부인가.'), ('q', '괭이 아니다! …아, 아니, 주인 말고 내가 괭이가 아니라는 뜻이다.')];
  static const balTalkReveal = [('발타사르', '300년 전, 너를 처음 뽑은 손이 이 손이었다.'), ('q', '……발타사르. 나의 첫 번째 주인.')];
  static const sealEvery = 8, sealWarn = 2;

  GameState get s => c.s;

  bool fxOk(String k) => fxLoaded.contains(k);

  // ───────────── 도전 (웹 CH) ─────────────
  ChState? ch;

  /// 시련 규칙 「회복 금지」면 회복 효과 0 (웹 healOk)
  bool healOk() => !(ch != null && ch!.mode == 'tower' && ch!.info!.rule == 0);

  /// 그릴 배경 지역: 탑은 그림이 없으면 서리 무덤(3)을 어둡게 (웹 chRi)
  int chRi() => ch == null ? 0 : ch!.mode == 'tower' ? 3 : ch!.mode == 'ev' ? evts[ch!.ev]!.boss!.ri : dunDef(ch!.k).ri;

  void _chPartyReset() {
    skx.shield = skx.honey = skx.feast = skx.guts = skx.sym = skx.lamp = skx.sap = skx.ward = skx.dok = skx.phx = 0;
    skx.stew = skx.taunt = skx.blk = skx.bloom = 0;
    skx.spice = 0;
    skx.flake = 0;
    skx.wool = 0;
    skx.ul = 0;
    for (final id in c.members()) {
      final p = party[id];
      if (p == null) continue;
      p.hp = c.stats(id).hp;
      p.down = false;
      p.bsh = 0;
    }
    seal = null;
    talk = null;
    holdT = 0;
    warn = null;
    banner = null;
  }

  void _chBegin(ChState st) {
    mons = [];
    _chPartyReset();
    c.pkCheck();
    st.pm = c.chPm();
    ch = st;
    _stretch();
    if (st.pm >= pkShow) say('q', st.mode == 'tower' ? '기억해라, 주인. 가장 강했던 때의 너를.' : '몸은 잊어도 검은 기억한다. 가자.');
    spawnT = .6;
  }

  /// 도전에서 나가기 → 원래 영지 전투 (웹 chExit)
  void chExit() {
    ch = null;
    mons = [];
    _chPartyReset();
    spawnT = .8;
  }

  void towerStart(int f) => _chBegin(ChState.tower(f)..lim += 2 * c.tl('stubborn'));

  /// 던전 입장 (입장권은 부르는 쪽에서 씀)
  void dunStart(String k) => _chBegin(ChState.dun(k, c.dunL(), c.dunMs(), k == 'vault' ? 40 + rng.next() * 80 : 1e9));

  void _chSpawn() {
    final h = ch!;
    if (h.st != 'fight') return;
    if (h.mode == 'tower') return _towerSpawn();
    if (h.mode == 'ev') return _evBossSpawn();
    _dunSpawn();
  }

  void _towerSpawn() {
    final i = ch!.info!, a = i.art, n = i.rule == 1 ? 2 : 1;
    ch!.st = 'fight';
    mons = [
      for (var j = 0; j < n; j++)
        Mon(x: w + 70 + j * 50, lane: n > 1 ? const [.4, .72][j] : .55, hp: i.hp, max: i.hp, atk: i.atk, boss: true, lord: a.lord || a.balt,
            balt: a.balt, ghost: a.ghost, guard: a.guard, ri: a.ri, shell: i.rule == 3, cd: .8 + j * .3, mv: .55)
    ];
    bossT = ch!.lim;
    events.add(SoundEvent('boss'));
    if (i.gate) {
      warn = Warn(true, '⚠ ${i.f}층 수문장! ⚠');
      shakeT = .6;
      say('q', '수문장이다. 주인, 집중해라.');
    } else if (i.rule >= 0) {
      final r = towerRules[i.rule];
      banner = StageBanner('시련 · ${r.n}', r.d)..t = 2.4;
      shakeT = .3;
    } else {
      warn = Warn(false, '⚔ ${i.f}층 ⚔')..t = 1.2;
      shakeT = .3;
    }
  }

  void _towerWin() {
    final f = ch!.f, first = f > c.towerTop();
    ch!.st = 'win';
    mons = mons.where((m) => m.dead > 0).toList();
    final r = <String, num>{};
    final had = {for (final k in const ['tower25', 'tower100']) k: c.bdHas(k), 'f_tower': c.pfHas('tower')};
    if (first) {
      r['gold'] = jsFloor(towerGold(f));
      r['ore'] = towerOre(f);
      if (f % 10 == 0) {
        r['gem'] = towerGem;
        r['ucard'] = towerUcard;
      }
      c.rwGive(r);
      c.towerS['top'] = f;
    }
    onPass?.call('tower');
    c.pfCheck();
    final un = <String>[
      if (!had['tower25']! && c.bdHas('tower25')) '배지 「탑 25층」',
      if (!had['f_tower']! && c.pfHas('tower')) '테두리 「시련의 탑」',
      if (!had['tower100']! && c.bdHas('tower100')) '배지 「탑의 주인」',
    ];
    events.add(HapticEvent(const [40, 30, 60]));
    banner = StageBanner('$f층 돌파!', first ? '처음 돌파 보상' : '다시 돌파');
    say('k', f % 10 == 0 ? '수문장도 별거 아니네… 아마도.' : '다음 층으로!');
    events.add(TowerWinEvent(f, first, r, un));
  }

  void _towerLose() {
    final f = ch!.f;
    ch!.st = 'lose';
    mons = [];
    _chPartyReset();
    events.add(TowerLoseEvent(f));
  }

  /// 전멸·시간 초과 (웹 chLose)
  void _chLose() {
    final h = ch!;
    if (h.mode == 'ev') {
      if (h.st == 'fight') _evBossLose();
      return;
    }
    if (h.mode == 'tower') {
      if (h.st == 'fight') _towerLose();
      return;
    }
    if (h.st == 'fight') dunEnd();
  }

  void _dunSpawn() {
    final h = ch!, d = dunDef(h.k), st = h.ms, mx = GameCalc.monHp(st, false) * dunHpM, atk = GameCalc.monAtk(st, false) * dunAtkM;
    final n = 1 + (rng.next() < .6 ? 1 : 0) + (rng.next() < .3 ? 1 : 0);
    const lanes = [.45, .82, .12, .65];
    final base = mons.length;
    for (var i = 0; i < n; i++) {
      mons.add(Mon(x: w + 60 + i * 40, lane: lanes[(base + i) % 4], hp: mx, max: mx, atk: atk, cd: .8 + i * .35, alt: d.alt, ri: d.mri, mv: 1));
    }
    if (h.k == 'vault' && !h.gobOut && dunT - h.t >= h.gobAt) {
      h.gobOut = true;
      final gh = mx * 5;
      mons.insert(0, Mon(x: w + 30, lane: .3, hp: gh, max: gh, atk: 0, cd: 1e9, gob: true, mv: 1.4, life: 12));
      banner = StageBanner('황금 고블린 출현!', '잡으면 금고 보상 +20%');
      events.add(SoundEvent('gob'));
      shakeT = .3;
    }
  }

  /// 던전 타이머·끊김 없는 스폰. 끝나면 true (그 프레임 나머지 처리 건너뜀)
  bool _chDunStep(num dt) {
    final h = ch!;
    if (h.st != 'fight') return false;
    h.t -= dt;
    if (h.t <= 0) {
      dunEnd();
      return true;
    }
    final live = mons.where((m) => m.hp > 0 && m.dead == 0 && !m.gob).length;
    if (live < dunLive) {
      h.sp -= dt;
      if (h.sp <= 0) {
        h.sp = dunSp;
        _dunSpawn();
      }
    }
    return false;
  }

  void _chKill(Mon m, num sc) {
    spawnFx('coin', m.x, m.y - 26 * sc, 34 * sc, .6, -60 * sc);
    final h = ch!;
    if (h.mode == 'ev') {
      if (h.st == 'fight' && m.boss && !mons.any((o) => o.boss && o.hp > 0 && o.dead == 0)) _evBossWin();
      return;
    }
    if (h.mode == 'tower') {
      if (h.st == 'fight' && m.boss && !mons.any((o) => o.boss && o.hp > 0 && o.dead == 0)) _towerWin();
      return;
    }
    if (m.gob) {
      h.gob = true;
      addFloat(m.x, m.y - 50 * sc, '금고 보상 +20%', 0xFFFFE27A, 16);
      events.add(HapticEvent(const [30, 30, 30]));
      return;
    }
    h.kills++;
    addFloat(m.x, m.y - 30 * sc, '${h.kills}', 0xFFFFE08A, 13);
    final si = dunStars.indexOf(h.kills);
    if (si >= 0) {
      banner = StageBanner('★' * (si + 1), '${h.kills}마리 처치')..t = 1.4;
      events.add(HapticEvent(const [30]));
    }
  }

  /// 던전 끝: 별 판정·보상·기록 (별 0 → 입장권 환불) 후 영지 전투로 (웹 dunEnd)
  void dunEnd() {
    final h = ch;
    if (h == null || h.mode != 'dun' || h.st != 'fight') return;
    final star = h.kills >= dunStars[2] ? 3 : h.kills >= dunStars[1] ? 2 : h.kills >= dunStars[0] ? 1 : 0;
    h.st = 'done';
    Reward? r;
    var newStar3 = false;
    if (star == 0) {
      final d = c.dunDay();
      d['used'] = math.max(0, orNum(d['used'], 0) - 1);
    } else {
      r = c.dunReward(h.k, h.l, dunRate[star], h.gob);
      c.rwGive(r);
      newStar3 = star == 3;
      c.setDunStar(h.k, h.l, star);
    }
    chExit();
    events.add(DunEndEvent(h.k, h.l, h.kills, star, r, h.gob, newStar3));
  }

  // ───────────── 배치 ─────────────
  BattleLayout layout() {
    final ids = c.members();
    final sc = math.min(w / 300, ht / 380), top = ht * .43, bot = math.max(top + 60, ht - 118);
    final pos = <String, num>{}, py = <String, num>{}, dsc = <String, num>{};
    final solo = ids.length == 1;
    for (final id in ids) {
      final f = solo ? const [.42, .55] : formation[id]!;
      pos[id] = w * f[0];
      py[id] = top + (bot - top) * f[1];
      dsc[id] = .9 + .14 * f[1];
    }
    final front = ids.map((id) => pos[id]!).reduce(math.max);
    return BattleLayout(ids, pos, py, dsc, front, sc, top, bot);
  }

  num depthAt(BattleLayout l, num lane) => l.top + (l.bot - l.top) * lane;

  /// 웹 say(): 「⚠ 성주 출현!」 띠가 떠 있으면 띠가 사라진 뒤에 말풍선이 보이게
  void say(String who, String txt) {
    quip = Quip(who, txt)..t = 3.2 + (warn != null ? math.max(0, warn!.t) : 0);
    // 전투 B-6: 성주전 동안은 말풍선을 그리지 않고 스킬 줄 위 대사 칸에 (시간·순서는 그대로 — 전투 진행이 웹·앱 같게)
    if (ch == null && mons.any((m) => m.boss && m.dead == 0 && m.hp > 0)) {
      quip!.ln = true;
      sayLn = Quip(who, txt);
    }
  }
  void toast(String m) => events.add(ToastEvent(m));
  void addFloat(num x, num y, String txt, int col, [num? size]) => floats.add(FloatText(x, y, txt, col, size ?? 15));
  void spawnFx(String k, num x, num y, num size, num d, [num? vy]) {
    if (fxOk(k)) fxs.add(Fx(k, x, y, size, d, vy ?? 0));
  }

  void syncParty() {
    for (final id in c.members()) {
      if (!party.containsKey(id)) party[id] = Member(hp: c.stats(id).hp, cd: rng.next() * .5);
    }
  }

  // ───────────── 특수 스킬 ─────────────
  bool skFull(String id) {
    final p = party[id];
    return p != null && !p.down && p.sg >= skills[id]!.need;
  }

  /// 추억 속 원정대: 도전 중 주는 피해 ×, 받는 피해 ÷ (웹 chPmNow)
  num get _pmNow => ch != null && ch!.pm > 1 ? ch!.pm : 1;

  /// 아침 체조: 보스 등장·도전 시작 때 스킬 게이지를 단계마다 10% 채워 둠 (웹 stretchSk)
  void _stretch() {
    final v = .1 * c.tl('stretch');
    if (v == 0) return;
    for (final e in party.entries) {
      final n = skills[e.key]?.need;
      if (n != null) e.value.sg = math.min(n, e.value.sg + n * v);
    }
  }

  void chargeSkill(String id) {
    final p = party[id];
    if (p == null) return;
    // 엘프 동맹: 동료 게이지 +10% (웹 chargeSkill · allySk)
    p.sg = math.min(skills[id]!.need, p.sg + (c.buff('sk') ? 1.2 : 1) * (id == 'kael' || id == GameCalc.chiefId ? 1 : c.allySk()));
    if (p.sg >= skills[id]!.need && !truthy(s.done['tutSkill'])) {
      s.done['tutSkill'] = true;
      events.add(SkillTutorialEvent());
    }
  }

  /// castSkill(id): 초상화를 누르거나 AUTO 일 때
  /// [cp]: 폴리 「따라 해!」가 대신 쓰는 것 (게이지·컷인 그대로, 웹 castSkill(id, cp))
  bool castSkill(String id, {bool cp = false}) {
    final p = party[id];
    hitBy = id; // 전투 B-7: 이번 성주전 피해를 동료별로
    if (!cp && (!skFull(id) || !engaged)) return false;
    final l = layout(), pos = l.pos, py = l.py, sc = l.s, t = c.stats(id);
    final alive = mons.where((m) => m.hp > 0 && m.dead == 0).toList();
    if (alive.isEmpty) return false;
    if (!cp) {
      p!.sg = 0;
      p.swing = .4;
      cut = CutIn(id);
      events.add(SoundEvent('skill'));
      quip = null;
    }
    num cx = 0, cy = 0;
    for (final m in alive) {
      cx = cx + m.x;
    }
    for (final m in alive) {
      cy = cy + m.y;
    }
    cx = cx / alive.length;
    cy = cy / alive.length;
    final feast = skx.feast > 0 ? 1.2 : 1;
    switch (id) {
      case 'kael_chief':
        final k = c.skPow(id);
        skx.ul = 8;
        skx.ulA = 1 + .25 * k;
        skx.ulS = 1 + .2 * k;
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '울력!', 0xFF7EF0A8, 13);
        }
        if (fxOk('skill_kael_chief')) spawnFx('skill_kael_chief', pos[id]!, py[id]! - 40 * sc, 200 * sc, .9);
      case 'kael':
        spawnFx('skill_kael', cx - 10 * sc, cy - 46 * sc, 170 * sc, .6);
        for (final m in alive) {
          hitMon(m, t.atk * 3 * feast, true, sc);
          if (!fxOk('skill_kael')) spawnFx('crit', m.x, m.y - 40 * sc, (m.boss ? 130 : 90) * sc, .5);
        }
        flash = .25;
      case 'bron':
        skx.shield = 5;
      case 'haral':
        for (final m in alive) {
          hitMon(m, t.atk * 3 * (m.boss ? 2 : 1) * feast, true, sc);
        }
        final tg = alive.last;
        if (fxOk('skill_haral')) {
          spawnFx('skill_haral', (pos['haral']! + tg.x) / 2 + 30 * sc, (py['haral']! + tg.y) / 2 - 40 * sc, 120 * sc, .55);
        } else {
          proj.add(Proj(x: pos['haral']! + 12 * sc, y: py['haral']! - 40 * sc, tx: tg.x + 40 * sc, ty: tg.y - 30 * sc, d: .35, kind: 'harpoon', big: 2.4));
        }
      case 'riel':
        skx.honey = 6;
        skx.honeyTick = 0;
        spawnFx('skill_riel', cx, cy - 40 * sc, 150 * sc, .9);
      case 'sobok':
        // 소복이 「눈꽃 조각」: 8초 동안 원정대 치명타 피해 +40% (★3·★5 강화)
        skx.flake = 8;
        skx.flakeK = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '치명 피해↑', 0xFFBFE8FF, 12);
        }
        if (fxOk('skill_sobok')) {
          final ids = c.members();
          num mx = 0, my = 0;
          for (final j in ids) {
            mx = mx + pos[j]!;
            my = my + py[j]!;
          }
          spawnFx('skill_sobok', mx / ids.length, my / ids.length - 40 * sc, 170 * sc, .9);
        }
      case 'mong':
        // 몽글이 「포근한 양털 구름」: 8초 동안 원정대 공격 속도 +30% (★3·★5 강화, 신년축제)
        skx.wool = 8;
        skx.woolK = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '공격 속도↑', 0xFFFFE7A8, 12);
        }
        if (fxOk('skill_mong')) {
          final ids = c.members();
          num mx = 0, my = 0;
          for (final j in ids) {
            mx = mx + pos[j]!;
            my = my + py[j]!;
          }
          spawnFx('skill_mong', mx / ids.length, my / ids.length - 40 * sc, 170 * sc, .9);
        }
      case 'solen':
        // 솔렌 「세계수 꽃가루」: 모든 적에게 공격력 1배 + 3초 느려짐 (2부 이야기 동료, PART2.md 3-5)
        for (final m in alive) {
          hitMon(m, t.atk * feast, false, sc);
          m.slow = math.max(m.slow, 3);
        }
        if (fxOk('skill_solen')) {
          spawnFx('skill_solen', cx, cy - 40 * sc, 160 * sc, .9);
        } else {
          for (final m in alive) {
            spawnFx('bees', m.x, m.y - 30 * sc, 50 * sc, .6);
          }
        }
      case 'saffron':
        // 사프란 「향신료 한 줌」: 8초 동안 원정대 공격 +15% (2부 이야기 동료)
        skx.spice = 8;
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '공격↑', 0xFFFFB35A, 12);
        }
        if (fxOk('skill_saffron')) {
          final ids = c.members();
          num mx = 0, my = 0;
          for (final j in ids) {
            mx = mx + pos[j]!;
            my = my + py[j]!;
          }
          spawnFx('skill_saffron', mx / ids.length, my / ids.length - 60 * sc, 190 * sc, .9);
        }
      case 'einar':
        // 에이나르 「얼음 작살」: 앞의 적 하나 2.5배 + 2초 얼림(멈춤)
        final tg = alive.first;
        hitMon(tg, t.atk * 2.5 * feast, true, sc);
        tg.bind = math.max(tg.bind, 2);
        addFloat(tg.x, tg.y - 80 * sc, '얼음!', 0xFFBFE6FF, 13);
        if (fxOk('skill_einar')) {
          spawnFx('skill_einar', tg.x, tg.y - 40 * sc, 150 * sc, .8);
        } else {
          spawnFx('harpoon', tg.x, tg.y - 30 * sc, 60 * sc, .5);
        }
      case 'margo':
        _healAll(.3, 70 * sc, sc, pos, py);
        skx.feast = 8;
        _teamFx('skill_margo', sc, pos, py);
      case 'gordon':
        final k = c.skPow(id), tg = alive.first;
        hitMon(tg, t.atk * 2.5 * k * feast, true, sc);
        tg.bind = math.max(tg.bind, tg.boss ? 1 : 2);
        addFloat(tg.x, tg.y - 80 * sc, '기절!', 0xFFFFE27A, 13);
        skx.wall = 6;
        shakeT = .25;
        if (fxOk('skill_gordon')) {
          spawnFx('skill_gordon', pos[id]! + 30 * sc, py[id]! - 40 * sc, 150 * sc, .8);
        } else if (fxOk('skill_bron')) {
          spawnFx('skill_bron', pos[id]! + 30 * sc, py[id]! - 40 * sc, 120 * sc, .8);
        }
      case 'daisy':
        final k = c.skPow(id);
        for (final m in alive) {
          m.psn = 8;
          m.psnD = t.atk * .4 * k;
          m.psnT = 0;
        }
        if (fxOk('skill_daisy')) {
          spawnFx('skill_daisy', cx, cy - 40 * sc, 170 * sc, .9);
        } else {
          for (final m in alive) {
            spawnFx('bees', m.x, m.y - 30 * sc, 50 * sc, .6);
          }
        }
      case 'brida':
        final k = c.skPow(id);
        skx.mount = 6 * math.min(k, 1.3);
        skx.mountK = k;
        shakeT = .35;
        for (final j in c.members()) {
          spawnFx('heal', pos[j]!, py[j]! - 24 * sc, 60 * sc, .5);
        }
        if (fxOk('skill_brida')) {
          spawnFx('skill_brida', pos[id]! + 20 * sc, py[id]! - 40 * sc, 170 * sc, .9);
        } else if (fxOk('skill_bron')) {
          spawnFx('skill_bron', pos[id]! + 30 * sc, py[id]! - 40 * sc, 140 * sc, .9);
        }
      case 'malbong':
        // 맨손 잡기: 보스 먼저, 없으면 체력이 가장 많은 적
        final k = c.skPow(id);
        Mon? tg;
        for (final m in alive) {
          if (m.boss && m.hp > 0) {
            tg = m;
            break;
          }
        }
        if (tg == null) {
          for (final m in alive) {
            if (m.hp > 0 && (tg == null || m.hp > tg.hp)) tg = m;
          }
        }
        if (tg != null) {
          hitMon(tg, t.atk * 6 * k * feast, true, sc);
          tg.bind = math.max(tg.bind, tg.boss ? 1 : 1.5);
          addFloat(tg.x, tg.y - 80 * sc, '꽉!', 0xFFFFE27A, 14);
          shakeT = .25;
          if (fxOk('skill_malbong')) spawnFx('skill_malbong', tg.x, tg.y - 40 * sc, 150 * sc, .8);
        }
      case 'deokbae':
        // 보양 수라상: 원정대 모두 불굴
        final k = c.skPow(id);
        skx.guts = 6 * k;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null) continue;
          if (!q.down) q.guts = true;
          spawnFx('heal', pos[j]!, py[j]! - 24 * sc, 60 * sc, .5);
        }
        if (fxOk('skill_deokbae')) _teamFx('skill_deokbae', sc, pos, py);
      case 'peppy':
        // 발파: 모든 적 큰 폭발
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 5 * k * feast, true, sc);
        }
        shakeT = .5;
        if (fxOk('skill_peppy')) spawnFx('skill_peppy', cx, cy - 30 * sc, 190 * sc, .8);
      case 'toby':
        // 파도 가르기: 앞쪽 적 3마리 피해 + 밀쳐내 공격을 늦춤
        final k = c.skPow(id);
        final idx = [for (var i = 0; i < alive.length; i++) i]..sort((a, b) {
            final d = alive[a].x.compareTo(alive[b].x);
            return d != 0 ? d : a.compareTo(b);
          });
        final fr = [for (final i in idx.take(3)) alive[i]];
        for (final m in fr) {
          hitMon(m, t.atk * 3 * k * feast, true, sc);
          m.cd = m.cd + (m.boss ? .6 : 1.2);
          m.kb = .5;
          addFloat(m.x, m.y - 80 * sc, '밀쳐냄!', 0xFF9BE3FF, 13);
        }
        shakeT = .2;
        if (fxOk('skill_toby')) spawnFx('skill_toby', (fr.isNotEmpty ? fr[0].x : cx) - 10 * sc, cy - 30 * sc, 170 * sc, .8);
      case 'kara':
        // 불맛 한 숟갈: 모든 적 피해 + 화상 5초
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 1.5 * k * feast, true, sc);
          m.brn = 5;
          m.brnD = t.atk * .35 * k;
          m.brnT = .5;
        }
        if (fxOk('skill_kara')) spawnFx('skill_kara', cx, cy - 30 * sc, 180 * sc, .9);
      case 'beryl':
        // 약점 감정: 모든 적 6초 취약(받는 피해 +30%, ★3 +39%)
        final k = c.skPow(id);
        for (final m in alive) {
          m.vul = 6;
          m.vulM = 1 + .3 * k;
          hitMon(m, t.atk * k * feast, false, sc);
          addFloat(m.x, m.y - 80 * sc, '약점!', 0xFFD6A8FF, 13);
        }
        if (fxOk('skill_beryl')) spawnFx('skill_beryl', cx, cy - 40 * sc, 160 * sc, .8);
      case 'mora':
        // 싱싱한 한 방: 맨 앞 적 하나에 4배 피해
        final k = c.skPow(id);
        final tg = alive.reduce((a, m) => m.x < a.x ? m : a);
        hitMon(tg, t.atk * 4 * k * feast, true, sc);
        addFloat(tg.x, tg.y - 80 * sc, '싱싱!', 0xFFFFE27A, 13);
        shakeT = .2;
        if (fxOk('skill_mora')) spawnFx('skill_mora', tg.x, tg.y - 40 * sc, 150 * sc, .7);
      case 'melo':
        // 끈적 꿀단지: 맨 앞 적 하나에 2.5배 피해 + 4초 느려짐
        final k = c.skPow(id);
        final tg = alive.reduce((a, m) => m.x < a.x ? m : a);
        hitMon(tg, t.atk * 2.5 * k * feast, true, sc);
        tg.slow = math.max(tg.slow, 4);
        addFloat(tg.x, tg.y - 80 * sc, '끈적!', 0xFFFFD36B, 13);
        if (fxOk('skill_melo')) spawnFx('skill_melo', tg.x, tg.y - 40 * sc, 150 * sc, .8);
      case 'pori':
        // 따끈한 수프 배달: 체력 비율이 가장 낮은 동료 하나 35% 회복 (쓰러졌으면 일으킴)
        final k = c.skPow(id);
        String? tj;
        num tr = 2;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null) continue;
          final r = q.down ? 0 : q.hp / c.stats(j).hp;
          if (r < tr) {
            tr = r;
            tj = j;
          }
        }
        if (tj != null && healOk()) {
          final q = party[tj]!;
          if (q.down) {
            q.down = false;
            q.hp = 0;
          }
          q.hp = math.min(c.stats(tj).hp, q.hp + c.stats(tj).hp * .35 * k);
          spawnFx('heal', pos[tj]!, py[tj]! - 24 * sc, 70 * sc, .6);
          addFloat(pos[tj]!, py[tj]! - 70 * sc, '따끈!', 0xFF9CF08A, 13);
          if (fxOk('skill_pori')) spawnFx('skill_pori', pos[tj]!, py[tj]! - 50 * sc, 150 * sc, .8);
        }
      case 'rollo':
        // 광차 굴리기: 모든 적을 꿰뚫어 2.5배 피해 (앞쪽부터)
        final k = c.skPow(id);
        final idx = [for (var i = 0; i < alive.length; i++) i]..sort((a, b) {
            final d = alive[a].x.compareTo(alive[b].x);
            return d != 0 ? d : a.compareTo(b);
          });
        for (final i in idx) {
          hitMon(alive[i], t.atk * 2.5 * k * feast, true, sc);
        }
        shakeT = .3;
        if (fxOk('skill_rollo')) spawnFx('skill_rollo', cx, cy - 30 * sc, 180 * sc, .8);
      case 'crab':
        // 집게 물기: 가장 강한 적(보스 먼저) 2배 피해 + 6초 느려짐
        final k = c.skPow(id);
        Mon? tg;
        for (final m in alive) {
          if (m.boss) {
            tg = m;
            break;
          }
        }
        if (tg == null) {
          for (final m in alive) {
            if (tg == null || m.hp > tg.hp) tg = m;
          }
        }
        final g = tg!;
        hitMon(g, t.atk * 2 * k * feast, true, sc);
        g.slow = math.max(g.slow, 6);
        addFloat(g.x, g.y - 80 * sc, '꽉!', 0xFFFF9A7A, 13);
        if (fxOk('skill_crab')) spawnFx('skill_crab', g.x, g.y - 40 * sc, 150 * sc, .8);
      case 'birch':
        // 벌통 방패: 체력 비율이 가장 낮은 동료 6초 동안 받는 피해 40% 감소
        final k = c.skPow(id);
        String? tj;
        num tr = 2;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null || q.down) continue;
          final r = q.hp / c.stats(j).hp;
          if (r < tr) {
            tr = r;
            tj = j;
          }
        }
        if (tj != null) {
          party[tj]!.bsh = 6;
          party[tj]!.bshK = k;
          addFloat(pos[tj]!, py[tj]! - 70 * sc, '벌통 방패!', 0xFFFFD36B, 13);
          if (fxOk('skill_birch')) spawnFx('skill_birch', pos[tj]! + 16 * sc, py[tj]! - 40 * sc, 130 * sc, .8);
        }
      case 'gram':
        // 군감자 한 알: 쓰러지지 않은 동료 모두 15% 회복
        final k = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q == null || q.down || !healOk()) continue;
          q.hp = math.min(c.stats(j).hp, q.hp + c.stats(j).hp * .15 * k);
          spawnFx('heal', pos[j]!, py[j]! - 24 * sc, 56 * sc, .6);
        }
        if (fxOk('skill_gram')) {
          final ids = c.members();
          num mx = 0, my = 0;
          for (final j in ids) {
            mx = mx + pos[j]!;
            my = my + py[j]!;
          }
          spawnFx('skill_gram', mx / ids.length, my / ids.length - 50 * sc, 150 * sc, .9);
        }
      case 'andante':
        skx.sym = 6;
        skx.symK = c.skPow(id);
        skx.symTick = 0;
        if (fxOk('skill_andante')) spawnFx('skill_andante', cx, cy - 40 * sc, 170 * sc, .9);
      case 'makrye':
        // 숨비소리: 말순이 촉수로 모든 적 피해 + 기절 (보스 1초)
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 3 * k * feast, true, sc);
          m.bind = math.max(m.bind, m.boss ? 1 : 2);
          m.bindK = 'stun';
          addFloat(m.x, m.y - 80 * sc, '기절!', 0xFFFFE27A, 13);
        }
        shakeT = .35;
        if (fxOk('skill_makrye')) {
          spawnFx('skill_makrye', cx, cy - 30 * sc, 190 * sc, .9);
        } else if (fxOk('skill_nella')) {
          spawnFx('skill_nella', cx, cy - 40 * sc, 170 * sc, .8);
        }
      case 'nella':
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 2 * k * feast, true, sc);
          m.bind = (m.boss ? 2 : 4) * k;
          m.bindK = 'net';
          addFloat(m.x, m.y - 80 * sc, '꽁꽁!', 0xFF9BE3FF, 13);
        }
        if (fxOk('skill_nella')) spawnFx('skill_nella', cx, cy - 40 * sc, 170 * sc, .8);
      case 'salo':
        // 상처에 소금: 맨 앞 적 1배 + 6초 지속 피해
        final k = c.skPow(id), tg = alive.first;
        hitMon(tg, t.atk * k * feast, true, sc);
        tg.psn = 6;
        tg.psnD = t.atk * .15 * k;
        tg.psnT = 0;
        addFloat(tg.x, tg.y - 80 * sc, '따끔!', 0xFFFF9A7A, 13);
        if (fxOk('skill_salo')) spawnFx('skill_salo', tg.x, tg.y - 40 * sc, 150 * sc, .8);
      case 'betty':
        // 등불 밝히기: 8초 동안 원정대 치명타 확률 +20%
        skx.lamp = 8;
        skx.lampK = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '치명타↑', 0xFFFFD36B, 12);
        }
        if (fxOk('skill_betty')) spawnFx('skill_betty', pos[id]!, py[id]! - 50 * sc, 170 * sc, .9);
      case 'naia':
        // 바다의 자장가: 쓰러진 동료 일으켜 40%, 나머지 25% 회복
        final k = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q == null) continue;
          if (q.down) {
            q.down = false;
            q.hp = c.stats(j).hp * math.min(1, .4 * k);
            addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '부활!', 0xFF9BE3FF, 14);
          } else if (healOk()) {
            q.hp = math.min(c.stats(j).hp, q.hp + c.stats(j).hp * .25 * k);
          }
          spawnFx('heal', pos[j]!, py[j]! - 24 * sc, 64 * sc, .6);
        }
        if (fxOk('skill_naia')) _teamFx('skill_naia', sc, pos, py);
      case 'bernard':
        // 칼질 폭풍: 모든 적에게 1.2배를 3번
        final k = c.skPow(id);
        for (var n = 0; n < 3; n++) {
          for (final m in alive) {
            if (m.hp > 0) hitMon(m, t.atk * 1.2 * k * feast, true, sc);
          }
        }
        shakeT = .3;
        if (fxOk('skill_bernard')) spawnFx('skill_bernard', cx, cy - 30 * sc, 190 * sc, .8);
      case 'elm':
        // 생명의 수액: 8초 동안 때릴 때마다 20% 흡혈
        skx.sap = 8;
        skx.sapK = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down) addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '수액!', 0xFF9CF08A, 12);
        }
        if (fxOk('skill_elm')) {
          final ids = c.members();
          num mx = 0, my = 0;
          for (final j in ids) {
            mx = mx + pos[j]!;
            my = my + py[j]!;
          }
          spawnFx('skill_elm', mx / ids.length, my / ids.length - 50 * sc, 170 * sc, .9);
        }
      case 'hagrin':
        // 바위 깨기: 체력 25% 이하 일반 적은 처치, 나머지 3배(보스 4배)
        final k = c.skPow(id);
        for (final m in alive) {
          if (!m.boss && m.hp <= m.max * .25) {
            hitMon(m, m.hp, true, sc);
            m.hp = math.min(m.hp, 0);
            addFloat(m.x, m.y - 80 * sc, '쾅!', 0xFFFFE27A, 14);
          } else {
            hitMon(m, t.atk * (m.boss ? 4 : 3) * k * feast, true, sc);
          }
        }
        shakeT = .4;
        if (fxOk('skill_hagrin')) spawnFx('skill_hagrin', cx, cy - 20 * sc, 190 * sc, .9);
      case 'sophie':
        // 반짝 마카롱: 다른 동료 스킬 게이지 40% 충전 (자기 제외)
        final k = c.skPow(id);
        for (final j in c.members()) {
          final q = party[j], sk = skills[j];
          if (j == id || q == null || q.down || sk == null) continue;
          q.sg = math.min(sk.need, q.sg + sk.need * .4 * k);
          addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '반짝!', 0xFFFF9AD5, 12);
        }
        if (fxOk('skill_sophie')) _teamFx('skill_sophie', sc, pos, py, size: 150, dy: 60, life: .8);
      case 'ttukttak':
        // 금 나와라 뚝딱: 모든 적 3.5배 + 10초 동안 처치 골드 +50%
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 3.5 * k * feast, true, sc);
        }
        skx.dok = 10;
        skx.dokK = k;
        shakeT = .45;
        addFloat(pos[id]!, py[id]! - (heightOf(id) + 8) * sc, '골드↑', 0xFFFFD34A, 13);
        if (fxOk('skill_ttukttak')) spawnFx('skill_ttukttak', cx, cy - 20 * sc, 190 * sc, .9);
      case 'lucian':
        // 불사조의 만찬: 원정대 체력 모두 회복 + 8초(★3·★5에서 늘어남) 동안 쓰러지면 한 번 체력 50%로 부활
        final k = c.skPow(id);
        if (healOk()) {
          skx.phx = 8 * k;
          for (final j in c.members()) {
            final q = party[j];
            if (q == null || q.down) continue;
            q.hp = c.stats(j).hp;
            q.phx = true;
            spawnFx('heal', pos[j]!, py[j]! - 24 * sc, 70 * sc, .6);
          }
        }
        if (fxOk('skill_lucian')) _teamFx('skill_lucian', sc, pos, py, size: 200, dy: 70);
      case 'oscar':
        // 밀랍 방패: 8초 동안 최대 체력 25% 보호막
        final k = c.skPow(id);
        skx.ward = 8;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null || q.down) continue;
          q.ward = c.stats(j).hp * .25 * k;
          addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '보호막!', 0xFFFFD34A, 12);
        }
        if (fxOk('skill_oscar')) _teamFx('skill_oscar', sc, pos, py, size: 170, dy: 30);
      case 'gruk':
        // 오크 고기 스튜: 8초 동안 최대 체력 +20% (늘어난 만큼 체력도 채움)
        final k = c.skPow(id);
        final h0 = <String, num>{for (final j in c.members()) j: c.stats(j).hp};
        skx.stew = 8;
        skx.stewK = k;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null || q.down) continue;
          q.hp = q.hp + (c.stats(j).hp - h0[j]!);
          addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '체력↑', 0xFF9CF08A, 12);
        }
        if (fxOk('skill_gruk')) _teamFx('skill_gruk', sc, pos, py, size: 150, dy: 40);
      case 'mari':
        // 먹물 뿌리기: 모든 적 1배 + 6초 동안 공격력 30% 감소
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * k * feast, false, sc);
          m.weak = 6;
          m.weakK = math.min(.6, .3 * k);
        }
        if (fxOk('skill_mari')) spawnFx('skill_mari', cx, cy - 40 * sc, 170 * sc, .9);
      case 'bruno':
        // 이리 와 봐!: 6초 동안 적이 브루노만 공격, 브루노가 받는 피해 40% 감소
        skx.taunt = 6;
        skx.tauntK = c.skPow(id);
        addFloat(pos[id]!, py[id]! - (heightOf(id) + 8) * sc, '이리 와 봐!', 0xFFFFD36B, 13);
        if (fxOk('skill_bruno')) spawnFx('skill_bruno', pos[id]!, py[id]! - 30 * sc, 150 * sc, .9);
      case 'vander':
        // 유령의 노래: 보스가 아닌 적 중 체력이 가장 많은 적을 홀림. 보스만 남으면 3배 피해
        final k = c.skPow(id);
        Mon? tg;
        for (final m in alive) {
          if (!m.boss && m.hp > 0 && (tg == null || m.hp > tg.hp)) tg = m;
        }
        if (tg != null) {
          tg.charm = 4 * k;
          tg.charmD = t.atk * 1.5 * k;
          addFloat(tg.x, tg.y - 80 * sc, '홀림!', 0xFF9BE3FF, 13);
        } else {
          tg = alive[0];
          hitMon(tg, t.atk * 3 * k * feast, true, sc);
        }
        if (fxOk('skill_vander')) spawnFx('skill_vander', tg.x, tg.y - 40 * sc, 150 * sc, .9);
      case 'pipps':
        // 연쇄 번개: 앞의 적부터 최대 5마리, 튈 때마다 20% 약해짐
        final k = c.skPow(id);
        final idx = [for (var i = 0; i < alive.length; i++) i]..sort((a, b) {
            final d = alive[a].x.compareTo(alive[b].x);
            return d != 0 ? d : a.compareTo(b);
          });
        final chain = [for (final i in idx.take(5)) alive[i]];
        for (var i = 0; i < chain.length; i++) {
          final m = chain[i];
          hitMon(m, t.atk * 2.4 * k * math.pow(.8, i) * feast, true, sc);
          if (fxOk('skill_pipps')) spawnFx('skill_pipps', m.x, m.y - 40 * sc, 110 * sc, .6);
        }
        if (chain.isNotEmpty) addFloat(chain[0].x, chain[0].y - 80 * sc, '찌릿!', 0xFF9BE3FF, 13);
        shakeT = .25;
      case 'goldie':
        // 황금 브레스: 모든 적 4배 + 겁먹어 2.5초 행동 불가 (보스 1초)
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * 4 * k * feast, true, sc);
          m.bind = math.max(m.bind, m.boss ? 1 : 2.5);
          m.bindK = 'stun';
          addFloat(m.x, m.y - 80 * sc, '덜덜!', 0xFFFFD34A, 13);
        }
        shakeT = .4;
        if (fxOk('skill_goldie')) spawnFx('skill_goldie', cx, cy - 30 * sc, 190 * sc, .9);
      case 'bao':
        // 찜통 뚜껑: 10초 동안 원정대 모두 공격 2번(★3 3번 · ★5 4번) 완전히 막음
        final k = c.skPow(id), n = (2 + (k - 1) * 2.5).round();
        skx.blk = 10;
        for (final j in c.members()) {
          final q = party[j];
          if (q == null || q.down) continue;
          q.blk = n;
          addFloat(pos[j]!, py[j]! - (heightOf(j) + 8) * sc, '막기 ×$n', 0xFFFFE7A6, 12);
        }
        if (fxOk('skill_bao')) _teamFx('skill_bao', sc, pos, py, size: 170, dy: 40);
      case 'polly':
        // 따라 해!: 앞의 적 1.5배 쪼기 + 바로 전에 다른 동료가 쓴 스킬을 한 번 더
        final k = c.skPow(id), src = skx.lastSk;
        hitMon(alive[0], t.atk * 1.5 * k * feast, true, sc);
        if (fxOk('skill_polly')) spawnFx('skill_polly', pos[id]!, py[id]! - (heightOf(id) + 20) * sc, 90 * sc, .8);
        if (src.isNotEmpty && party[src] != null && c.members().contains(src)) {
          addFloat(pos[id]!, py[id]! - (heightOf(id) + 8) * sc, '따라 해!', 0xFF9CF08A, 13);
          castSkill(src, cp: true);
        } else {
          addFloat(pos[id]!, py[id]! - (heightOf(id) + 8) * sc, '삐약?', 0xFFFFFFFF, 13);
        }
      case 'gemgem':
        // 수정 표식: 모든 적 0.8배 + 8초 표식, 표식 적이 쓰러지면 다른 적 모두 2배
        final k = c.skPow(id);
        for (final m in alive) {
          hitMon(m, t.atk * .8 * k * feast, false, sc);
          m.gem = 8;
          m.gemD = t.atk * 2 * k;
        }
        if (fxOk('skill_gemgem')) spawnFx('skill_gemgem', cx, cy - 40 * sc, 150 * sc, .8);
      case 'flora':
        // 치유의 꽃밭: 6초 동안 0.5초마다 최대 체력 3% 회복
        skx.bloom = 6;
        skx.bloomK = c.skPow(id);
        skx.bloomTick = 0;
        for (final j in c.members()) {
          final q = party[j];
          if (q != null && !q.down && fxOk('skill_flora')) spawnFx('skill_flora', pos[j]!, py[j]! - 10 * sc, 90 * sc, .9);
        }
      case 'luka':
        final k = c.skPow(id);
        _healAll(.2 * k, 64 * sc, sc, pos, py);
        skx.bake = 8 * k;
        _teamFx('skill_luka', sc, pos, py);
    }
    if (!cp && id != 'polly' && id != 'sophie') skx.lastSk = id;
    return true;
  }

  void _healAll(num ratio, num fxSize, num sc, Map<String, num> pos, Map<String, num> py) {
    for (final j in c.members()) {
      final q = party[j];
      if (q == null) continue;
      if (healOk()) {
        if (q.down) {
          q.down = false;
          q.hp = 0;
        }
        final mx = c.stats(j).hp;
        q.hp = math.min(mx, q.hp + c.stats(j).hp * ratio);
      }
      spawnFx('heal', pos[j]!, py[j]! - 24 * sc, fxSize, .6);
    }
  }

  void _teamFx(String k, num sc, Map<String, num> pos, Map<String, num> py, {num size = 190, num dy = 60, num life = .9}) {
    final ids = c.members();
    num mx = 0, my = 0;
    for (final j in ids) {
      mx = mx + pos[j]!;
    }
    for (final j in ids) {
      my = my + py[j]!;
    }
    spawnFx(k, mx / ids.length, my / ids.length - dy * sc, size * sc, life);
  }

  /// 오스카 「밀랍 방패」: 보호막이 피해를 먼저 받음 → 남은 피해 (웹 wardEat)
  num _wardEat(Member q, num dm) {
    if (!(skx.ward > 0) || !(q.ward > 0)) return dm;
    final a = math.min(q.ward, dm);
    q.ward -= a;
    return dm - a;
  }

  /// 바오 「찜통 뚜껑」: 막기 횟수가 남았으면 공격 한 번을 통째로 막음, 아니면 오스카 보호막 (웹 blkEat)
  num _blkEat(Member q, num dm) {
    if (skx.blk > 0 && q.blk > 0) {
      q.blk--;
      return 0;
    }
    return _wardEat(q, dm);
  }

  void _stepSkills(num dt, BattleLayout l, List<Mon> alive) {
    skx.shield = math.max(0, skx.shield - dt);
    skx.feast = math.max(0, skx.feast - dt);
    if (skx.spice > 0) skx.spice = math.max(0, skx.spice - dt); // 사프란 (2부)
    if (skx.flake > 0) skx.flake = math.max(0, skx.flake - dt); // 소복이 (눈꽃제)
    if (skx.wool > 0) skx.wool = math.max(0, skx.wool - dt); // 몽글이 (신년축제)
    skx.bake = math.max(0, skx.bake - dt);
    skx.mount = math.max(0, skx.mount - dt);
    skx.wall = math.max(0, skx.wall - dt);
    skx.guts = math.max(0, skx.guts - dt);
    skx.lamp = math.max(0, skx.lamp - dt);
    skx.sap = math.max(0, skx.sap - dt);
    skx.ward = math.max(0, skx.ward - dt);
    skx.dok = math.max(0, skx.dok - dt);
    skx.phx = math.max(0, skx.phx - dt);
    skx.taunt = math.max(0, skx.taunt - dt);
    skx.blk = math.max(0, skx.blk - dt);
    if (skx.stew > 0) {
      skx.stew = math.max(0, skx.stew - dt);
      // 스튜가 끝나면 늘었던 체력만큼 다시 줄임
      if (skx.stew <= 0) {
        for (final j in l.ids) {
          final q = party[j];
          if (q != null) q.hp = math.min(q.hp, c.stats(j).hp);
        }
      }
    }
    if (skx.bloom > 0) {
      // 플로라 「치유의 꽃밭」: 0.5초마다 최대 체력 3% 회복
      skx.bloom -= dt;
      skx.bloomTick -= dt;
      if (skx.bloomTick <= 0) {
        skx.bloomTick = .5;
        if (healOk()) {
          for (final j in l.ids) {
            final q = party[j];
            if (q != null && !q.down) q.hp = math.min(c.stats(j).hp, q.hp + c.stats(j).hp * .03 * skx.bloomK);
          }
        }
      }
    }
    skx.ul = math.max(0, skx.ul - dt);
    if (skx.sym > 0) {
      // 안단테 「꿀벌 교향곡」: 0.5초마다 벌떼가 모든 적을 쏨
      skx.sym -= dt;
      skx.symTick -= dt;
      if (skx.symTick <= 0 && party.containsKey('andante')) {
        skx.symTick = .5;
        final a = c.stats('andante').atk * .6 * skx.symK;
        for (final m in alive) {
          if (m.hp > 0) hitMon(m, a, false, l.s);
        }
      }
    }
    if (skx.honey > 0) {
      skx.honey -= dt;
      skx.honeyTick -= dt;
      if (skx.honeyTick <= 0 && party.containsKey('riel')) {
        skx.honeyTick = .5;
        final a = c.stats('riel').atk * .5;
        for (final m in alive) {
          if (m.hp > 0) {
            hitMon(m, a, false, l.s);
            if (rng.next() < .5) spawnFx('bees', m.x, m.y - 36 * l.s, 46 * l.s, .45);
          }
        }
      }
    }
    if (engaged && s.raw['autoSkill'] != false) {
      for (final id in l.ids) {
        if (skFull(id)) {
          castSkill(id);
          break;
        }
      }
    }
  }

  // ───────────── 마물 ─────────────
  void hitMon(Mon m, num d, bool cr, num sc) {
    if (ch != null && c.tl('climb') != 0) d *= 1 + .1 * c.tl('climb'); // 탑 오르기
    d *= _pmNow; // 추억 속 원정대
    if (m.vul > 0) d *= m.vulM;
    if (m.shell) d *= .5;
    if (m.boss && hitBy.isNotEmpty && m.hp > 0) bossDmg[hitBy] = (bossDmg[hitBy] ?? 0) + math.min(d, m.hp); // 전투 B-7 (화면에만)
    m.hp -= d;
    m.hit = .12;
    final fx = m.x + (rng.next() - .5) * 10 * sc;
    spawnFx(cr ? 'crit' : 'hit', fx, m.y - (m.boss ? 50 : 28) * sc, (cr ? 60 : 42) * sc * (m.boss ? 1.3 : 1), cr ? .36 : .24);
    final ax = m.x + (rng.next() - .5) * 12 * sc;
    addFloat(ax, m.barY != null ? m.barY! - 8 * sc : m.y - (m.boss ? 95 : 60) * sc, fmt(d), cr ? 0xFFFFC94A : 0xFFFFFFFF, cr ? 21 : 14);
  }

  void spawn() {
    if (ch != null) return _chSpawn();
    if (s.stage > land && s.wave >= 10) s.wave = 0; // 사냥터(91 연합군 진영): 보스 없이 계속
    final st = c.fightSt();
    // 전투 C-5: 같은 성주에게 두 번 이상 졌으면 강해질 때까지(예상 처치 < 제한 시간) 마지막 웨이브에서 기다림 (웹 bossHold)
    if (s.wave >= 10 && c.bossHold(st, goNow: bossGoNow)) {
      final d = c.partyDps();
      if (holdSince < 0) {
        holdSince = time;
        holdDps = d;
        s.wave = 9;
      } else if (time - holdSince >= holdMax || d > holdDps * 1.000001) {
        holdSince = -1; // 한 번 도전
      } else {
        s.wave = 9;
      }
    }
    if (s.wave >= 10) {
      holdSince = -1;
      bossGoNow = false;
      bossDmg = {};
      bossDown = [];
      final mx = GameCalc.monHp(st, true), dem = GameCalc.isDemon(st), gh = GameCalc.isGhost(st), gd = GameCalc.isGuard(st);
      final lord = GameCalc.isLord(st) && !dem, cm = lord || dem || gh, p2L = lord && GameCalc.region(st).p2 != null;
      mons = [
        Mon(x: w + 70, lane: .55, hp: mx, max: mx, atk: GameCalc.monAtk(st, true), boss: true, lord: lord || dem, cd: .8,
            dem: dem, ghost: gh ? GameCalc.ghostIdx(st) : null, guard: gd)
      ];
      bossT = c.bossLimT(st);
      _stretch();
      warn = Warn(cm, dem ? '⚠ 마왕 출현! ⚠' : gh ? '⚠ 군단장의 잔영! ⚠' : gd ? '⚠ 근위대장 출현! ⚠' : p2L ? '⚠ 마왕군 장수 출현! ⚠' : null);
      events.add(SoundEvent('boss'));
      shakeT = cm ? .6 : .4;
      mons[0].mv = .55;
      if (dem) {
        talk = BossTalk(balTalkStart);
      } else {
        say('q', gh ? '쓰러뜨린 군단장의 잔영이다! 다시 한번 베어라, 주인!' : gd ? '마왕 근위대장이다! 왕도를 되찾자, 주인!' : p2L ? '마왕군 장수다! 이 나라를 해방하자, 주인!' : lord ? '군단장이다! 이번엔 도망치지 마라, 주인!' : '성주다! 정신 차려라, 주인!');
      }
      return;
    }
    final left = 10 - s.wave;
    var n = 1;
    if (left > 1 && rng.next() < .55) n++;
    if (left > 2 && st >= 3 && rng.next() < .35) n++;
    final ri = GameCalc.regionIndex(st);
    final altSheet = monAlt[ri];
    final alt = altSheet != null && rng.next() < .4 ? altSheet : null;
    final tr = alt != null ? traits[alt.trait]! : null;
    if (tr != null && alt!.trait == 'swarm' && left > n) n++;
    final mx = GameCalc.monHp(st, false) * (n > 1 ? .75 : 1) * (tr?.hp ?? 1);
    const lanes = [.45, .82, .12, .65];
    mons = [
      for (var i = 0; i < n; i++)
        Mon(
          x: w + 60 + i * 40, lane: lanes[i], hp: mx, max: mx,
          atk: GameCalc.monAtk(st, false) * (n > 1 ? .8 : 1) * (tr?.atk ?? 1),
          cd: .8 + i * .35, alt: alt != null, mv: tr?.mv ?? 1, cdm: tr?.cd ?? 1,
        )
    ];
    if (st >= 3 && gobT <= 0) {
      gobT = (360 + rng.next() * 360) * (1 - .1 * c.tl('goblin')) * (c.blOn('luck') ? .7 : 1);
      final gh = GameCalc.monHp(st, false) * 5;
      mons.insert(0, Mon(x: w + 30, lane: .3, hp: gh, max: gh, atk: 0, cd: 1e9, gob: true, mv: 1.4, life: 12));
      banner = StageBanner('황금 고블린 출현!', '12초 안에 잡으면 보물을 떨군다');
      events.add(SoundEvent('gob'));
      shakeT = .3;
    }
  }

  /// gobWeek(): 이번 주 황금 고블린 처치 수 (랭킹용)
  static const int week0 = 1792335600000; // Date.parse('2026-10-18T15:00:00Z')
  int curWeek() => ((c.now - week0) / 6048e5).floor() + 1;
  Map<String, dynamic> gobWeek() {
    final cw = curWeek();
    final g = asMap(s.raw['gobW']);
    if (g == null || g['w'] != cw) s.raw['gobW'] = <String, dynamic>{'w': cw, 'n': 0};
    return s.raw['gobW'] as Map<String, dynamic>;
  }

  /// 실제 저장하지 않는 미리보기 전투면 true (고블린 주간 기록을 올리지 않음)
  bool noSave = false;

  void _gobDrop(Mon m, num sc) {
    final g = jsFloor(GameCalc.reward(c.fightSt(), false) * 30 * (c.buff('gold') ? 1.5 : 1) * (c.blOn('gold') ? 1.3 : 1) * c.memMul());
    final gem = 5 + (rng.next() * 6).floor();
    s.gold = s.gold + g;
    c.stat('gob', 1);
    events.add(HapticEvent(const [30, 30, 30]));
    if (!noSave) {
      final gw = gobWeek();
      gw['n'] = asNum(gw['n']) + 1;
    }
    spawnFx('coin', m.x, m.y - 30 * sc, 70 * sc, .8, -70 * sc);
    addFloat(m.x, m.y - 40 * sc, '+${fmt(g)}', 0xFFFFC94A, 20);
    addFloat(m.x, m.y - 66 * sc, '황금 이삭 +$gem', 0xFFFFE27A, 14);
    final it = c.rollItem(rng, math.max(2, c.rollItem(rng).g));
    s.gem = s.gem + gem;
    final gc0 = c.gainCard(rng, 3, 'battle');
    final cg = gc0 == '' ? c.cardGoldLast : 0;
    final gc = (gc0 == null || gc0.isEmpty) ? null : gc0;
    final rare = <(String, String)>[];
    s.raw['bdUnl'] = asMap(s.raw['bdUnl']) ?? <String, dynamic>{};
    s.raw['pfUnl'] = asMap(s.raw['pfUnl']) ?? <String, dynamic>{};
    final bd = s.raw['bdUnl'] as Map<String, dynamic>, pf = s.raw['pfUnl'] as Map<String, dynamic>;
    if (!truthy(bd['goblin']) && rng.next() < gobRareBadge) {
      bd['goblin'] = 1;
      rare.add(('badge', '고블린 사냥꾼'));
    }
    if (!truthy(pf['goblin']) && rng.next() < gobRareFrame) {
      pf['goblin'] = 1;
      rare.add(('frame', '황금 고블린'));
    }
    // 자동 판매가 켜져 있고 착용 중인 것보다 좋지 않으면 바로 판매 (창 없이 알림 한 줄)
    final cur = c.equipped(it.slot);
    final sold = truthy(s.raw['autoSell']) && cur != null && GameCalc.score(it) <= GameCalc.score(cur);
    if (sold) s.gold = s.gold + it.price;
    events.add(GoblinLootEvent(g + cg, gem, it, gc, rare, sold: sold));
  }

  /// events(): 영지를 되찾을 때 이야기 사건·칭호 확인
  void runStoryEvents() {
    for (final e in storyEvents) {
      if (s.stage >= e.at && !truthy(s.done[e.id])) {
        s.done[e.id] = true;
        _eventAct(e.id);
        syncParty();
        events.add(StoryEvent(e.id));
      }
    }
    final ri = c.rankIdx();
    if (ri > asNum(s.raw['rankSeen'])) {
      s.raw['rankSeen'] = ri;
      final gg = ri > orNum(s.raw['gemRank'], 0);
      if (gg) {
        s.raw['gemRank'] = ri;
        s.gem = s.gem + rankGem;
      }
      events.add(RankUpEvent(ri, gg ? rankGem : 0));
    }
  }

  void _eventAct(String id) {
    switch (id) {
      case 'marta':
        s.bld['farm'] = math.max(1, s.bldLv('farm'));
        s.seeds['wheat'] = asNum(s.seeds['wheat']) + 5;
      case 'margo' || 'haral' || 'riel' || 'bron':
        s.joined[id] = true;
      // 2부 이야기 동료 (웹 p2Install EVENTS act)
      case 'solen' || 'saffron' || 'einar':
        s.joined[id] = true;
        if (asNum(s.lv[id]) == 0) s.lv[id] = 1;
    }
  }

  void resetFight(String msg) {
    if (ch != null) return _chLose();
    final dem = mons.any((m) => m.dem);
    // 전투 C: 성주를 놓쳤으면 횟수·비율 기록 → 같은 성주에게 두 번째로 질 때부터 「성주를 놓쳤어요」 창 (웹 bossLossRec)
    Mon? bm;
    for (final m in mons) {
      if (m.boss && m.dead == 0 && m.hp > 0) {
        bm = m;
        break;
      }
    }
    // 광고 다시 도전(+30%)은 그 성주전 한 번만 — 기록 전에 끔
    final rm = c.retryAtk();
    c.adRetry = 0;
    final lost = bm == null ? null : c.bossLossRec(bm.hp, bm.max, bossT, atkMul: rm);
    final first = bossDown.isEmpty ? null : bossDown.first;
    bigW = null;
    sayLn = null;
    skx.shield = skx.honey = skx.feast = skx.guts = skx.sym = skx.lamp = skx.sap = skx.ward = skx.dok = skx.phx = 0;
    skx.stew = skx.taunt = skx.blk = skx.bloom = 0;
    skx.spice = 0;
    skx.flake = 0;
    skx.wool = 0;
    skx.ul = 0;
    for (final id in c.members()) {
      party[id]!.hp = c.stats(id).hp;
      party[id]!.down = false;
    }
    mons = [];
    spawnT = 1;
    s.wave = 0;
    seal = null;
    talk = null;
    holdT = 0;
    // 마왕에게 지면 59(왕궁 회랑) 마지막 웨이브로
    if (dem) {
      s.stage = maxLand - 1;
      s.wave = 9;
    }
    events.add(FightResetEvent(msg));
    toast(msg);
    if (lost != null && lost.show) events.add(BossLossEvent(lost.st, lost.n, lost.left, first));
  }

  /// 「광고 보고 다시 도전」: 체력을 채우고 바로 성주부터, 그 성주전 동안 공격력 +30% (0.0.12, 광고가 있던 때와 같은 보상)
  void retryBoss(int st) {
    if (s.stage != st || ch != null) return;
    c.adRetry = st;
    for (final id in c.members()) {
      party[id]!.hp = c.stats(id).hp;
      party[id]!.down = false;
    }
    mons = [];
    spawnT = .5;
    s.wave = 10;
    bossGoNow = true;
    holdSince = -1;
  }

  // ───────────── 한 프레임 ─────────────
  /// step(dt): 웹 step() 과 같은 순서로 한 프레임 진행
  void step(num dt) {
    for (final (id, l) in c.affTick0(dt)) {
      events.add(AffUpEvent(id, l)); // 원정대의 정: 함께한 시간
    }
    _hudStep(dt);
    if (talk != null) {
      talk!.t -= dt;
      if (talk!.t <= 0) {
        talk!.i++;
        talk!.t = 2.6;
        if (talk!.i >= talk!.lines.length) talk = null;
      }
    }
    if (holdT > 0) {
      holdT -= dt; // 마왕 2단계 전환: 잠깐 멈춤
      return;
    }
    if (seal != null) seal!.t -= dt;
    time += dt;
    flash = math.max(0, flash - dt);
    if (cut != null) {
      cut!.t -= dt;
      if (cut!.t <= 0) cut = null;
    }
    if (warn != null) {
      warn!.t -= dt;
      if (warn!.t <= 0) warn = null;
    }
    if (shakeT > 0) {
      shakeT -= dt;
      final a = shakeT * 14;
      shakeX = (rng.next() - .5) * a;
      shakeY = (rng.next() - .5) * a;
    } else {
      shakeX = shakeY = 0;
    }
    final l = layout(), ids = l.ids, front = l.front, sc = l.s;
    syncParty();
    for (final m in mons) {
      m.y = depthAt(l, m.lane);
    }
    if (banner != null) {
      banner!.t -= dt;
      if (banner!.t <= 0) banner = null;
    }
    if (quip != null) {
      quip!.t -= dt;
      if (quip!.t <= 0) quip = null;
    } else {
      quipT -= dt;
      if (quipT <= 0) {
        quipT = 12 + rng.next() * 10;
        final q = quips[(rng.next() * quips.length).floor()];
        say(q[0], q[1]);
      }
    }
    for (final id in ids) {
      final p = party[id]!;
      p.swing = math.max(0, p.swing - dt);
      p.hit = math.max(0, p.hit - dt);
      if (p.bsh > 0) p.bsh -= dt;
    }
    gobT -= dt;
    for (final m in mons) {
      if (m.slow > 0) m.slow -= dt;
      if (m.bind > 0) m.bind -= dt;
      if (m.vul > 0) m.vul -= dt;
      if (m.kb > 0) m.kb -= dt;
      if (m.weak > 0) m.weak -= dt;
      if (m.charm > 0) m.charm -= dt;
      if (m.gem > 0) m.gem -= dt;
      if (m.brn > 0 && m.hp > 0 && m.dead == 0) {
        m.brn -= dt;
        m.brnT -= dt;
        if (m.brnT <= 0) {
          m.brnT = .5;
          m.hp -= m.brnD;
          addFloat(m.x + (rng.next() - .5) * 14 * sc, m.y - 50 * sc, fmt(m.brnD), 0xFFFF9A4A, 12);
        }
      }
      if (m.psn > 0 && m.hp > 0 && m.dead == 0) {
        m.psn -= dt;
        m.psnT -= dt;
        if (m.psnT <= 0) {
          m.psnT = .5;
          m.hp -= m.psnD;
          addFloat(m.x + (rng.next() - .5) * 14 * sc, m.y - 50 * sc, fmt(m.psnD), 0xFFB7F07A, 12);
        }
      }
      if (m.flee) {
        m.x += dt * 300;
        if (m.x > w + 80) m.gone = true;
      }
      m.hit = math.max(0, m.hit - dt);
      m.sw = math.max(0, m.sw - dt);
      if (m.dead > 0) {
        m.dead -= dt;
        if (m.dead <= 0) m.gone = true;
      }
    }
    mons = mons.where((m) => !m.gone).toList();
    if (ch != null && ch!.mode == 'dun' && _chDunStep(dt)) return;
    if (mons.isEmpty) {
      engaged = false;
      bgX += dt * 90;
      for (final id in ids) {
        final p = party[id]!, mx = c.stats(id).hp;
        if (p.down) {
          p.down = false;
          p.hp = mx * .3;
        }
        p.hp = math.min(mx, p.hp + mx * .04 * dt);
      }
      spawnT -= dt;
      if (spawnT <= 0) {
        spawn();
        spawnT = .6;
      }
    } else {
      final alive = mons.where((m) => m.hp > 0 && m.dead == 0 && !m.flee).toList();
      for (var i = 0; i < alive.length; i++) {
        final m = alive[i];
        m.tx = m.boss ? math.max(front + 60 * sc, w * .66) : math.max(front + 46 * sc, w * (.66 + .1 * (i % 2)) + i * 4);
        if (m.x > m.tx!) {
          m.x = math.max(m.tx!, m.x - dt * 170 * orNum(m.mv, 1));
        } else if (m.gob) {
          m.life = m.life! - dt;
          if (m.life! <= 0) {
            m.flee = true;
            toast('황금 고블린이 보물을 챙겨 도망쳤어요');
            say('q', '쳇, 놓쳤군… 다음엔 더 빨리 베어라.');
          }
        }
      }
      engaged = alive.isNotEmpty && alive[0].x <= alive[0].tx! + 1;
      if (!engaged && alive.isNotEmpty) bgX += dt * 90;
      if (healOk()) {
        for (final id in ids) {
          final p = party[id]!;
          if (!p.down) p.hp = math.min(c.stats(id).hp, p.hp + c.stats(id).hp * .01 * dt);
        }
      }
      if (engaged) {
        _membersAttack(dt, l, alive);
        _stepSkills(dt, l, alive);
        _monstersAttack(dt, l, alive);
      }
      for (final m in mons) {
        // 젬젬 「수정 표식」: 표식 붙은 적이 쓰러지면 수정이 터져 다른 적 모두에게 피해
        if (m.hp <= 0 && m.dead == 0 && m.gem > 0) {
          final gd = m.gemD;
          m.gem = 0;
          for (final o in mons) {
            if (!identical(o, m) && o.hp > 0 && o.dead == 0) hitMon(o, gd, false, sc);
          }
          if (fxOk('skill_gemgem')) spawnFx('skill_gemgem', m.x, m.y - 30 * sc, 120 * sc, .6);
        }
        if (ch != null && m.hp <= 0 && m.dead == 0 && !m.flee) {
          m.dead = m.gob ? .5 : .35;
          _chKill(m, sc);
          continue;
        }
        if (m.hp <= 0 && m.dead == 0 && m.gob && !m.flee) {
          m.dead = .5;
          _gobDrop(m, sc);
          continue;
        }
        if (m.hp <= 0 && m.dead == 0 && !m.gob) {
          m.dead = .35;
          _kill(m, sc);
        }
      }
      if (ids.every((i) => party[i]!.down)) {
        return resetFight('성검의 가호로 모두 다시 일어섰어요. 더 강해져서 돌아가요');
      }
      if (mons.any((m) => m.boss && m.hp > 0 && m.dead == 0) && engaged) {
        _demStep(dt, l);
        if (ch != null && ch!.mode == 'ev') _evBossStep(dt, l);
        bossT -= dt;
        if (bossT <= 0) return resetFight('마족이 버텼어요. 더 강해진 뒤 다시 도전해요');
      }
    }
    for (final f in floats) {
      f.t += dt;
      f.y -= dt * 40;
    }
    floats = floats.where((f) => f.t < .9).toList();
    for (final p in proj) {
      p.t += dt;
    }
    proj = proj.where((p) => p.t < p.d).toList();
    for (final f in fxs) {
      f.t += dt;
    }
    fxs = fxs.where((f) => f.t < f.d).toList();
  }

  void _membersAttack(num dt, BattleLayout l, List<Mon> alive) {
    final ids = l.ids, pos = l.pos, py = l.py, sc = l.s;
    for (final id in ids) {
      final p = party[id]!;
      if (p.down) continue;
      final t = c.stats(id);
      if (p.slow > 0) p.slow -= dt; // 눈사람 대장 「눈덩이 굴리기」: 느려짐
      p.cd -= dt * (p.slow > 0 ? .5 : 1);
      if (p.cd > 0) continue;
      p.cd = 1 / t.aps;
      chargeSkill(id);
      // 반 데르에게 홀린 적은 우리 편이라 때리지 않음 (다른 적이 없으면 그대로)
      Mon? tgt;
      for (final m in alive) {
        if (m.hp > 0 && !(m.charm > 0)) {
          tgt = m;
          break;
        }
      }
      if (tgt == null) {
        for (final m in alive) {
          if (m.hp > 0) {
            tgt = m;
            break;
          }
        }
      }
      final job = jobOf[id];
      if (job == 'cook' && healOk()) {
        String? low;
        num lr = .9;
        for (final j in ids) {
          final q = party[j]!;
          if (q.down) continue;
          final r = q.hp / c.stats(j).hp;
          if (r < lr) {
            lr = r;
            low = j;
          }
        }
        if (low != null) {
          final h = t.atk * 3.2;
          party[low]!.hp = math.min(c.stats(low).hp, party[low]!.hp + h);
          p.swing = .3;
          spawnFx('heal', pos[low]!, py[low]! - 24 * sc, 62 * sc, .55);
          addFloat(pos[low]!, py[low]! - (heightOf(low) + 8) * sc, '+${fmt(h)}', 0xFF7BE08F, 13);
          proj.add(Proj(x: pos[id]! + 10 * sc, y: py[id]! - 50 * sc, tx: pos[low]!, ty: py[low]! - 40 * sc, d: .3, kind: 'soup'));
          continue;
        }
      }
      if (tgt == null) continue;
      hitBy = id;
      final cr = rng.next() < t.crit + (skx.lamp > 0 ? .2 * skx.lampK : 0);
      final d = t.atk * (cr ? c.crX() * (skx.flake > 0 ? 1 + .4 * skx.flakeK : 1) : 1) * (.9 + rng.next() * .2) * (skx.feast > 0 ? 1.2 : 1);
      p.swing = .22;
      if (id == 'daisy') {
        for (final m in alive) {
          if (m.hp > 0) {
            hitMon(m, d * .55, cr, sc);
            if (!(m.psn > 3)) {
              m.psn = 3;
              m.psnD = t.atk * .15;
              m.psnT = 0;
            }
          }
        }
        proj.add(Proj(x: pos[id]! + 10 * sc, y: py[id]! - 46 * sc, tx: tgt.x, ty: tgt.y - 30 * sc, d: .35, kind: 'pollen'));
      } else if (id == 'riel' || id == 'solen') {
        for (final m in alive) {
          if (m.hp > 0) hitMon(m, d * .7, cr, sc);
        }
        proj.add(Proj(x: pos[id]! + 10 * sc, y: py[id]! - 46 * sc, tx: tgt.x, ty: tgt.y - 30 * sc, d: .35, kind: 'bees'));
      } else if (id == 'nella') {
        hitMon(tgt, d, cr, sc);
        tgt.slow = 2;
        proj.add(Proj(x: pos[id]! + 12 * sc, y: py[id]! - 40 * sc, tx: tgt.x, ty: tgt.y - 28 * sc, d: .3, kind: 'net'));
      } else if (id == 'andante') {
        for (final m in alive) {
          if (m.hp > 0) hitMon(m, d * .6, cr, sc);
        }
        proj.add(Proj(x: pos[id]! + 10 * sc, y: py[id]! - 46 * sc, tx: tgt.x, ty: tgt.y - 30 * sc, d: .35, kind: 'bees'));
      } else if (id == 'makrye') {
        hitMon(tgt, d, cr, sc);
        proj.add(Proj(x: pos[id]! + 12 * sc, y: py[id]! - 40 * sc, tx: tgt.x, ty: tgt.y - 28 * sc, d: .22, kind: 'harpoon'));
      } else if (id == 'haral' || id == 'einar') {
        hitMon(tgt, d, cr, sc);
        proj.add(Proj(x: pos[id]! + 12 * sc, y: py[id]! - 40 * sc, tx: tgt.x, ty: tgt.y - 28 * sc, d: .2, kind: 'harpoon'));
      } else if (job == 'cook') {
        hitMon(tgt, d, cr, sc);
        proj.add(Proj(x: pos[id]! + 10 * sc, y: py[id]! - 50 * sc, tx: tgt.x, ty: tgt.y - 30 * sc, d: .3, kind: 'soup'));
      } else {
        hitMon(tgt, d, cr, sc);
      }
      // 엘름 「생명의 수액」: 때린 만큼 20% 회복
      if (skx.sap > 0 && healOk()) p.hp = math.min(t.hp, p.hp + d * .2 * skx.sapK);
    }
  }

  void _monstersAttack(num dt, BattleLayout l, List<Mon> alive) {
    final ids = l.ids, pos = l.pos, py = l.py, sc = l.s;
    for (final m in alive) {
      if (m.hp <= 0 || m.gob) continue;
      if (m.bind > 0) continue;
      m.cd -= dt * (skx.honey > 0 ? .5 : 1) * (m.slow > 0 ? .6 : 1);
      if (m.cd > 0) continue;
      m.cd = 1.2 * orNum(m.cdm, 1);
      m.sw = .4;
      // 반 데르 「유령의 노래」: 홀린 적은 다른 적을 공격
      if (m.charm > 0) {
        Mon? o;
        for (final x in alive) {
          if (!identical(x, m) && x.hp > 0 && !(x.charm > 0)) {
            o = x;
            break;
          }
        }
        if (o != null) hitMon(o, m.charmD, false, sc);
        continue;
      }
      String? tk;
      for (final i in ids) {
        if (jobOf[i] == 'miner') {
          tk = i;
          break;
        }
      }
      // 브루노 도발
      final tb = skx.taunt > 0 && ids.contains('bruno') && party['bruno'] != null && !party['bruno']!.down;
      String? tid;
      if (tb) {
        tid = 'bruno';
      } else if (tk != null && party[tk] != null && !party[tk]!.down) {
        tid = tk;
      } else {
        for (final i in ids) {
          if (!party[i]!.down) {
            tid = i;
            break;
          }
        }
      }
      if (tid == null) continue;
      final q = party[tid]!;
      final dm = m.atk * (skx.shield > 0 ? .5 : 1) * (skx.mount > 0 ? .3 : 1) * (q.bsh > 0 ? 1 - .4 * q.bshK : 1) * (m.weak > 0 ? 1 - m.weakK : 1) * (tb ? 1 - math.min(.6, .4 * skx.tauntK) : 1) / _pmNow;
      if (skx.mount > 0 && party.containsKey('brida')) {
        final rf = m.atk * .7 * .5 * skx.mountK;
        hitMon(m, rf, false, sc);
      }
      if (tid == 'gordon' && (skx.wall > 0 || rng.next() < .25)) {
        hitMon(m, c.stats('gordon').atk * .6 * c.skPow('gordon'), false, sc);
        party['gordon']!.swing = .22;
      }
      final dd = _blkEat(q, dm);
      q.hp -= dd;
      q.hit = .15;
      addFloat(pos[tid]!, py[tid]! - (heightOf(tid) + 8) * sc, dd > 0 ? '-${fmt(dd)}' : '막음!', 0xFFFF6B7D, 13);
      if (q.hp <= 0) {
        if (skx.guts > 0 && q.guts) {
          // 덕배 불굴: 체력 1로 한 번 버팀
          q.guts = false;
          q.hp = 1;
          addFloat(pos[tid]!, py[tid]! - (heightOf(tid) + 24) * sc, '불굴!', 0xFFFFD27A, 14);
        } else if (skx.phx > 0 && q.phx) {
          // 루시안 부활: 체력 50%로 한 번 되살아남
          q.phx = false;
          q.hp = c.stats(tid).hp * .5;
          addFloat(pos[tid]!, py[tid]! - (heightOf(tid) + 24) * sc, '부활!', 0xFFFF9A3C, 14);
          spawnFx('heal', pos[tid]!, py[tid]! - 24 * sc, 70 * sc, .6);
        } else {
          q.hp = 0;
          q.down = true;
        }
      }
    }
  }

  void _kill(Mon m, num sc) {
    spawnFx('coin', m.x, m.y - 26 * sc, 34 * sc, .6, -60 * sc);
    final g = GameCalc.reward(c.fightSt(), m.boss) * (c.buff('gold') ? 1.5 : 1) * (c.blOn('gold') ? 1.3 : 1) * c.memMul() * (m.boss ? c.vpFeast() : 1) * (skx.dok > 0 ? 1 + .5 * skx.dokK : 1) * c.vpHoard() * c.allyGold() * c.evGoldMul();
    s.gold = s.gold + g;
    // 정기 이벤트: 처치 25마리마다 재화 1 (하루 100, 웹 evKill) · 신년축제 윷 (켜 둔 사냥 100마리마다, 하루 2)
    EventDef? fe;
    final sf = c.evKill(1, (e, n) {
      final l = layout();
      addFloat(l.front + 40 * l.s, l.top + 26 * l.s, '🎲 윷 +$n', _evCol(e), 12);
    });
    if (sf > 0 && time - _flakeT >= .4) {
      _flakeT = time;
      for (final e in c.evList()) {
        if (e.bat != null && c.evPhase(e) == 'on') {
          fe = e;
          break;
        }
      }
      final l = layout();
      addFloat(l.front + 40 * l.s, l.top + 10 * l.s, '${fe?.sym ?? '❄'} +1', _evCol(fe), 12);
    }
    final d = c.daily();
    d['kill'] = orNum(d['kill'], 0) + 1;
    onKill?.call();
    addFloat(m.x, m.y - 30 * sc, '+${fmt(g)}', 0xFFFFC94A, 14);
    final nc = m.boss ? (GameCalc.isLord(c.fightSt()) ? 5 : 2) : (rng.next() < .003 ? 1 : 0);
    if (nc != 0) {
      final cid = c.gainCard(rng, nc, 'battle');
      if (cid != null && cid.isNotEmpty) {
        addFloat(m.x, m.y - 74 * sc, '${comps[cid]!.n} 카드 +$nc', 0xFFC9A4FF, 13);
      } else if (cid == '') {
        addFloat(m.x, m.y - 74 * sc, '+${fmt(c.cardGoldLast)}', 0xFFFFC94A, 13);
      }
    }
    if (truthy(s.bld['farm'])) {
      for (final cr in crops.reversed) {
        if (rng.next() < cr.drop * (m.boss ? 5 : 1)) {
          s.seeds[cr.k] = asNum(s.seeds[cr.k]) + 1;
          addFloat(m.x, m.y - 50 * sc, '${cr.n} 씨앗', 0xFF9BE38A, 12);
          break;
        }
      }
    }
    if (m.boss) {
      events.add(HapticEvent(const [40, 30, 60]));
      final cleared = s.stage, bn = GameCalc.bossName(cleared), lord = GameCalc.isLord(cleared), tn = GameCalc.terrName(cleared);
      final dem = GameCalc.isDemon(cleared), gh = GameCalc.isGhost(cleared), ally = GameCalc.allyAt(cleared);
      if (dem) {
        _demonWin();
      } else if (ally != null) {
        _p2Win(ally); // 2부 나라 장수: 해방·동맹 (첫 처치 이삭은 해방 보상 300으로)
      } else {
        final gl = s.raw['gemLord'] is Map ? s.raw['gemLord'] as Map : (s.raw['gemLord'] = <String, dynamic>{});
        if (lord && !truthy(gl['$cleared'])) {
          gl['$cleared'] = 1;
          s.gem = s.gem + lordGem;
          events.add(GemEvent(lordGem, '군단장 첫 처치'));
        }
        if (gh && !truthy(gl['$cleared'])) {
          gl['$cleared'] = 1;
          s.gem = s.gem + ghostGem;
          events.add(GemEvent(ghostGem, '잔영 첫 처치'));
        }
      }
      c.bossLossClear(cleared); // 전투 C-6: 잡으면 진 횟수 0
      s.stage = math.min(land + 1, cleared + 1);
      s.best = math.max(s.best, s.stage);
      onPass?.call('boss');
      onGrow?.call();
      s.wave = 0;
      seal = null;
      events.add(PillEvent('✔ $bn 처치'));
      banner = StageBanner('$tn 탈환!', dem ? '마왕을 몰아냈다' : ally != null ? '${ally.n}을 해방했다' : lord ? '군단장을 쓰러뜨렸다' : gh ? '잔영을 걷어냈다' : '영지를 되찾았다');
      say('k', dem ? '…끝났다. 진짜로.' : ally != null ? '배멀미 참은 보람이 있네.' : lord ? '됐다… 이제 진짜 은퇴해도 되지?' : '여기 흙, 다시 살아나겠네.');
      final chapter = s.stage <= land && (s.stage - 1) % 10 == 0;
      // 왕도 이야기 표시 여부는 웹처럼 여기서 정함 (처음 한 번만 장면, 그 뒤는 알림)
      if (chapter && GameCalc.isCap(s.stage)) {
        events.add(CapStoryEvent(truthy(s.done['capRoad']) ? 'roadAgain' : 'road'));
        s.done['capRoad'] = true;
      }
      for (final (st0, k) in const [(56, 'cap56'), (57, 'cap57')]) {
        if (cleared == st0 && !truthy(s.done[k])) {
          s.done[k] = true;
          events.add(CapStoryEvent(k));
        }
      }
      events.add(StageClearedEvent(cleared, lord, chapter && !GameCalc.isCap(s.stage)));
      runStoryEvents();
    } else {
      s.wave = s.wave + 1;
    }
  }

  /// 마왕 발타사르: 50%에서 1.5초 멈춤 → 정체 공개 → 2단계(공격 ×demAtk2), 2단계는 8초마다 「봉인의 파동」 (웹 demStep)
  void _demStep(num dt, BattleLayout l) {
    Mon? bm;
    for (final m in mons) {
      if (m.dem && m.hp > 0 && m.dead == 0) bm = m;
    }
    if (bm == null) return;
    if (!bm.ph2 && bm.hp <= bm.max * .5) {
      bm.ph2 = true;
      bm.atk = bm.atk * Balance.demAtk2 / Balance.demAtk;
      bm.sealT = sealEvery;
      holdT = 1.5;
      shakeT = .5;
      flash = .25;
      talk = BossTalk(balTalkReveal);
      events.add(HapticEvent(const [60, 40, 60]));
      return;
    }
    if (!bm.ph2) return;
    bm.sealT -= dt;
    if (bm.sealT <= sealWarn && seal == null) {
      seal = SealWarn();
      bigW = BigWarn('봉인의 파동', sealWarn); // 전투 B-4
    }
    if (bm.sealT <= 0) {
      bm.sealT = sealEvery;
      seal = null;
      _sealHit(bm, l);
    }
  }

  /// 봉인의 파동: 원정대 전체에 공격 ×seal. 방어 스킬(브론 버팀목·버치 벌통 방패·덕배 불굴 등)로 버틸 수 있음
  void _sealHit(Mon bm, BattleLayout l) {
    flash = .35;
    shakeT = .6;
    events.add(HapticEvent(const [80]));
    if (l.ids.isNotEmpty) {
      final g = sealGeo(l.ids, l.pos, l.front, l.top, l.bot, l.s), sz = g.rx * 1.7;
      spawnFx('boss_seal', g.cx, sealFxY(g.cy, sz), sz, .8);
    }
    for (final id in l.ids) {
      final q = party[id];
      if (q == null || q.down) continue;
      final dm = bm.atk * Balance.seal * (skx.shield > 0 ? .5 : 1) * (skx.mount > 0 ? .3 : 1) * (q.bsh > 0 ? 1 - .4 * q.bshK : 1) * (bm.weak > 0 ? 1 - bm.weakK : 1) / _pmNow;
      final dd = _blkEat(q, dm);
      q.hp -= dd;
      q.hit = .2;
      addFloat(l.pos[id]!, l.py[id]! - (heightOf(id) + 8) * l.s, dd > 0 ? '-${fmt(dd)}' : '막음!', 0xFFFFD34A, 14);
      if (q.hp <= 0) {
        if (skx.guts > 0 && q.guts) {
          q.guts = false;
          q.hp = 1;
          addFloat(l.pos[id]!, l.py[id]! - (heightOf(id) + 24) * l.s, '불굴!', 0xFFFFD27A, 14);
        } else if (skx.phx > 0 && q.phx) {
          q.phx = false;
          q.hp = c.stats(id).hp * .5;
          addFloat(l.pos[id]!, l.py[id]! - (heightOf(id) + 24) * l.s, '부활!', 0xFFFF9A3C, 14);
          spawnFx('heal', l.pos[id]!, l.py[id]! - 24 * l.s, 70 * l.s, .6);
        } else {
          q.hp = 0;
          q.down = true;
        }
      }
    }
    spawnFx('crit', w * .3, l.bot - 20 * l.s, 140 * l.s, .5);
  }

  /// 마왕 처치 (웹 bossDemonWin): 첫 처치 이삭 300·테두리·배지 / 은퇴 후 다시 처치하면 그 회차 1번 은퇴의 추억 +3
  void _demonWin() {
    final first = orNum(s.raw['capClears'], 0) <= 0;
    s.raw['capClears'] = orNum(s.raw['capClears'], 0) + 1;
    talk = null;
    seal = null;
    final gl = s.raw['gemLord'] is Map ? s.raw['gemLord'] as Map : (s.raw['gemLord'] = <String, dynamic>{});
    if (first && !truthy(gl['$maxLand'])) {
      gl['$maxLand'] = 1;
      s.gem = s.gem + demonGem;
      events.add(GemEvent(demonGem, '마왕 발타사르 첫 처치'));
    }
    var bonus = 0;
    if (!first && !truthy(s.raw['capBonus'])) {
      s.memory = s.memory + capMem;
      bonus = capMem;
    }
    s.raw['capBonus'] = 1;
    c.pfCheck();
    events.add(DemonWinEvent(first, bonus));
  }

  num _flakeT = -1;

  /// 화면 쪽 시간 (웹 hudTick 의 경고·대사 칸·먼저 쓰러진 동료) — 전투 결과에는 쓰지 않음
  void _hudStep(num dt) {
    final w = bigW;
    if (w != null) {
      w.t -= dt;
      if (w.t <= 0) bigW = null;
    }
    final q = sayLn;
    if (q != null) {
      q.t -= dt;
      if (q.t <= 0) sayLn = null;
    }
    if (ch == null && mons.any((m) => m.boss && m.dead == 0 && m.hp > 0)) {
      for (final id in c.members()) {
        if ((party[id]?.down ?? false) && !bossDown.contains(id)) bossDown.add(id);
      }
    }
  }

  /// 이벤트 떠오르는 글자 색 (웹 E.col, 없으면 눈꽃 하늘색)
  static int _evCol(EventDef? e) {
    final h = e?.col;
    if (h == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(h)) return 0xFFCFEFFF;
    return 0xFF000000 | int.parse(h.substring(1), radix: 16);
  }

  /// 눈사람 대장 도전 시작 (확인·기록은 GameActions.evBossBegin, 웹 evBossStart 의 chBegin)
  void evBossStart(String ev, int stg, bool santa, int ref) => _chBegin(ChState.ev(ev, stg, santa, ref));

  void _evBossSpawn() {
    final h = ch!, b = evts[h.ev]!.boss!, hp = EventCalc.evBossHp(b, h.stg, h.ref);
    h.st = 'fight';
    mons = [
      Mon(x: w + 70, lane: .55, hp: hp, max: hp, atk: EventCalc.evBossAtk(b, h.stg, h.ref), boss: true, snow: h.ev, santa: h.santa, ri: b.ri, cd: .8, mv: .55)
    ];
    bossT = h.lim;
    h.skT = b.sk.every;
    h.warned = false;
    final ln = b.sayStart[(rng.next() * b.sayStart.length).floor()];
    banner = StageBanner('${h.santa ? '산타 ' : ''}${b.n}', '「$ln」')..t = 2.2;
    shakeT = .3;
    events.add(SoundEvent('boss'));
  }

  /// 「눈덩이 굴리기」: 앞줄 동료에게 공격의 3배 + 2초 느려짐 (막기·보호막 스킬로 줄일 수 있음, 웹 evBossStep)
  void _evBossStep(num dt, BattleLayout l) {
    Mon? bm;
    for (final m in mons) {
      if (m.snow != null && m.hp > 0 && m.dead == 0) {
        bm = m;
        break;
      }
    }
    final h = ch;
    if (bm == null || h == null || h.mode != 'ev') return;
    final sk = evts[h.ev]!.boss!.sk;
    h.skT -= dt;
    if (h.skT <= sk.warn && !h.warned) {
      h.warned = true;
      warn = Warn(false, '⚠ ${sk.n}! ⚠')..t = 1.2;
      bigW = BigWarn(sk.n, sk.warn); // 전투 B-4
    }
    if (h.skT > 0) return;
    h.skT = sk.every;
    h.warned = false;
    final ids = l.ids, pos = l.pos, py = l.py, sc = l.s;
    final alive = ids.where((i) => party[i] != null && !party[i]!.down).toList();
    if (alive.isEmpty) return;
    final fx = alive.map((i) => pos[i]!).reduce(math.max), front = alive.where((i) => pos[i]! >= fx - 34 * sc).toList();
    shakeT = .5;
    events.add(HapticEvent(const [60]));
    final b = evts[h.ev]!.boss!;
    if (fxOk(b.fx)) fxs.add(Fx(b.fx, bm.x - 30 * sc, bm.y - 30 * sc, 90 * sc, .7, 0)..vx = (fx - bm.x + 30 * sc) / .7);
    for (final id in front) {
      final q = party[id]!;
      final dm = bm.atk * b.sk.dmg * (skx.shield > 0 ? .5 : 1) * (skx.mount > 0 ? .3 : 1) * (q.bsh > 0 ? 1 - .4 * q.bshK : 1) * (bm.weak > 0 ? 1 - bm.weakK : 1) / _pmNow;
      final dd = _blkEat(q, dm);
      q.hp -= dd;
      q.hit = .25;
      q.slow = sk.slow;
      addFloat(pos[id]!, py[id]! - (heightOf(id) + 8) * sc, dd > 0 ? '-${fmt(dd)}' : '막음!', 0xFFBFE8FF, 14);
      if (q.hp <= 0) {
        if (skx.guts > 0 && q.guts) {
          q.guts = false;
          q.hp = 1;
        } else {
          q.hp = 0;
          q.down = true;
        }
      }
    }
  }

  void _evBossWin() {
    final h = ch!, b = evts[h.ev]!.boss!;
    h.st = 'win';
    mons = mons.where((m) => m.dead > 0).toList();
    events.add(HapticEvent(const [40, 30, 60]));
    banner = StageBanner('${h.stg}단계 돌파!', '「${b.sayWin}」');
    say('k', '눈사람은 역시 녹아야 제맛이지.');
    events.add(EvBossEndEvent(h.ev, true, h.stg, h.santa));
  }

  void _evBossLose() {
    final h = ch!;
    h.st = 'lose';
    mons = [];
    _chPartyReset();
    events.add(EvBossEndEvent(h.ev, false, h.stg, h.santa));
  }

  /// 나라 장수 처치 (웹 p2Win): 처음 → 해방(동맹·이삭 300, 장면은 화면 쪽) / 은퇴 뒤 다시 → 회차마다 처음 1번 추억 +2
  void _p2Win(AllyDef a) {
    final ally = s.raw['ally'] is Map ? s.raw['ally'] as Map : (s.raw['ally'] = <String, dynamic>{'elf': 0, 'desert': 0, 'north': 0});
    final clr = s.raw['p2Clr'] is Map ? s.raw['p2Clr'] as Map : (s.raw['p2Clr'] = <String, dynamic>{'elf': 0, 'desert': 0, 'north': 0});
    final first = !truthy(ally[a.k]);
    var bonus = 0;
    if (!first && !truthy(clr[a.k])) {
      s.memory = s.memory + p2Mem;
      bonus = p2Mem;
    }
    clr[a.k] = 1;
    if (first) {
      ally[a.k] = 1;
      s.raw['last'] = c.now; // 웹 p2Win 의 save(): S.last = Date.now() (긴 플레이 비교와 같게)
      final gl = s.raw['gemLord'] is Map ? s.raw['gemLord'] as Map : (s.raw['gemLord'] = <String, dynamic>{});
      if (!truthy(gl['${a.boss}'])) {
        gl['${a.boss}'] = 1;
        s.gem = s.gem + p2Gem;
      }
    }
    c.pfCheck();
    events.add(P2WinEvent(a, first, bonus));
  }

  /// 보스 남은 시간 한도 (성주 30초, 군단장 40초, 마왕 60초)
  num get bossLimit => ch != null ? ch!.lim : c.bossLimT(c.fightSt());
  Mon? get boss {
    for (final m in mons) {
      if (m.boss) return m;
    }
    return null;
  }
}
