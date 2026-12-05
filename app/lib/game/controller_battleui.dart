// 전투 화면 개선 C·D (claude/PROTO_BATTLE_UI.md · 0.0.12) — 웹 pwrTab·pwrCheck·bossLossSheet 의 흐름 쪽.
// 계산은 core/boss_ready.dart (웹과 같은 bossReady 하나), 창·카드 모양은 screens/battle_ui.dart.
part of 'controller.dart';

/// 화력 알림 카드 (웹 #pwrCard): 큰 글씨 · 성주 예상(앞 숫자에 줄) 또는 「더 필요」 · 이유 한 줄 · 사라질 때(ms)
class PwrCard {
  PwrCard(this.gain, this.eta0, this.eta1, this.more, this.why, this.until);
  final int gain;

  /// 성주 예상 시간 (앞 → 뒤). 사냥터면 null
  final String? eta0, eta1;

  /// 예상 시간이 아직 제한보다 길면: 성주까지 화력 ○% 더 필요
  final int? more;
  final String why;

  /// 사라질 때 (전투 시간 sim.time 기준, 초)
  final num until;
}

final _pwrSnap = Expando<PwrSig>('pwrSnap');
final _pwrWait = Expando<PwrSig>('pwrWait');
final _pwrCard = Expando<PwrCard>('pwrCard');

extension GameBattleUiX on GameController {
  /// 지금 보여 줄 화력 알림 (3초)
  PwrCard? get pwrCardNow {
    final c = _pwrCard[this];
    if (c == null) return null;
    if (sim.time >= c.until) {
      _pwrCard[this] = null;
      return null;
    }
    return c;
  }

  void pwrCardClose() {
    _pwrCard[this] = null;
    refresh();
  }

  /// 탭을 열 때 화력을 찍어 두고, 전투로 돌아오면 비교할 차례로 (웹 pwrTab)
  void _pwrTab(GameTab? from, GameTab? to) {
    if (from == null && to != null) {
      if (_pwrWait[this] == null) _pwrSnap[this] = calc.pwrSig();
    } else if (from != null && to == null && _pwrSnap[this] != null) {
      _pwrWait[this] ??= _pwrSnap[this];
      _pwrSnap[this] = null;
    }
  }

  /// 0.4초마다 (웹 pwrCheck): 전투 화면이고 창·성주전이 없을 때 한 번만 비교 → 3% 이상 오르면 3초 카드
  void _pwrTick() {
    final a = _pwrWait[this];
    if (a == null || tab != null || modalOpen || sim.ch != null || sim.mons.any((m) => m.boss && m.dead == 0)) return;
    _pwrWait[this] = null;
    final b = calc.pwrSig();
    if (!(a.dps > 0)) return; // 그사이 영지가 바뀌었어도 지금 영지의 성주로 앞뒤를 비교
    final g = b.dps / a.dps - 1;
    if (!(g >= .03)) return;
    final st = b.st, k = calc.blS(st)?.k ?? 1, hp = GameCalc.monHp(st, true), lim = calc.bossLimT(st);
    final e0 = hp / (a.dps * k), e1 = hp / (b.dps * k);
    final boss = st <= land;
    _pwrCard[this] = PwrCard(
      (g * 100).round(),
      boss && e1 < lim ? etaTx(e0) : null,
      boss && e1 < lim ? etaTx(e1) : null,
      boss && !(e1 < lim) ? math.max(1, ((e1 / lim - 1) * 100).ceil()) : null,
      calc.pwrReason(a, b),
      sim.time + 3,
    );
  }

  /// 같은 성주에게 두 번째로 졌을 때 (웹 bossLossSheet)
  void _bossLoss(BossLossEvent e) => queue((ctx) => showKdSheet<void>(ctx, builder: (c) => bossLossBody(this, c, e)));

  /// 「바로 다시 도전」: 기다림 없이 바로 성주 (웹 mAlt)
  void bossRetryNow() {
    sim.bossGoNow = true;
    state.wave = 10;
    sim.mons = sim.mons.where((m) => m.dead != 0).toList();
    sim.spawnT = .2;
    refresh();
  }
}
