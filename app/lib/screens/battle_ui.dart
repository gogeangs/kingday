/// 전투 화면 개선 A~D (claude/PROTO_BATTLE_UI.md · 0.0.12) — 웹 #readyLn·#bossNum·#bigWarn·#sayLn·#pwrCard·bossLossSheet 의 화면.
/// 숫자만 보여 주고 이긴다·진다 같은 판정 말은 붙이지 않음 (대표님 결정 2026-12-06).
library;

import 'package:flutter/material.dart';

import '../battle/sim.dart';
import '../core/ads_def.dart';
import '../core/boss_ready.dart';
import '../core/calc.dart';
import '../core/data.dart';
import '../core/fmt.dart';
import '../core/js.dart';
import '../game/controller.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _gold = TextStyle(color: Color(0xFFFFD34A), fontWeight: FontWeight.w700);

String _who(String id) => id == 'kael' || id == 'k' ? '카엘' : id == 'q' ? '루미나르' : comps[id]?.n ?? id;

/// 가운데 정렬 알약 줄 (웹 .readyln · .bossnum)
Widget _pill(List<InlineSpan> spans, {Key? key, Color border = const Color(0x59FFC94A)}) => Container(
      key: key,
      constraints: const BoxConstraints(maxWidth: 360),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xC70A0E1A), border: Border.all(color: border), borderRadius: BorderRadius.circular(12)),
      child: Text.rich(TextSpan(children: spans), textAlign: TextAlign.center, style: KdText.figure(12, color: const Color(0xFFF3E6C4), weight: FontWeight.w400).copyWith(height: 1.35)),
    );

/// A-7 성주 준비도 줄 · B-2 성주전 예상 처치 · B-7 이번 성주전 피해 (웹 hudTick)
List<Widget> battleNumLines(GameController g) {
  final sim = g.sim, c = g.calc;
  if (sim.ch != null) return const [];
  Mon? bm;
  var on = false;
  for (final m in sim.mons) {
    if (m.boss && m.dead == 0) {
      on = true;
      if (m.hp > 0) bm ??= m;
    }
  }
  if (bm != null) {
    final r = c.bossReady();
    final out = <Widget>[
      _pill(key: const ValueKey('bossNum'), border: const Color(0x8CFF6B7D), [
        const TextSpan(text: '예상 처치 '),
        TextSpan(text: etaTx(r.dps > 0 ? (bm.hp < 0 ? 0 : bm.hp) / r.dps : double.infinity), style: _gold),
        const TextSpan(text: ' | 남은 시간 '),
        TextSpan(text: mmss(sim.bossT < 0 ? 0 : sim.bossT.ceil()), style: _gold),
      ]),
    ];
    num tot = 0;
    for (final v in sim.bossDmg.values) {
      tot += v;
    }
    if (tot > 0) {
      final ids = [for (final id in c.members()) if ((sim.bossDmg[id] ?? 0) > 0) id]..sort((a, b) => sim.bossDmg[b]!.compareTo(sim.bossDmg[a]!));
      out.add(_pill(key: const ValueKey('bossDmg'), [
        const TextSpan(text: '이번 성주전 피해'),
        for (final id in ids) ...[TextSpan(text: ' · ${_who(id)} '), TextSpan(text: '${(sim.bossDmg[id]! / tot * 100).round()}%', style: _gold)],
      ]));
    }
    return out;
  }
  if (on || !truthy(g.state.raw['started']) || g.state.stage > land) return const [];
  final r = c.bossReady();
  return [
    _pill(key: const ValueKey('readyLn'), [
      const TextSpan(text: '초당 피해 '),
      TextSpan(text: fmt(r.dps), style: _gold),
      const TextSpan(text: ' · 성주 처치 예상 '),
      TextSpan(text: etaTx(r.eta), style: _gold),
      TextSpan(text: ' / 제한 ${mmss(r.lim)}'),
    ]),
  ];
}

/// B-4 성주 큰 공격 2초 전 경고 (웹 bigWarnOn): 공격 이름 · 막을 수 있는 동료 스킬
const defSkills = ['bron', 'brida', 'deokbae', 'bao', 'gordon', 'oscar'];

Widget? bigWarnView(GameController g) {
  final w = g.sim.bigW;
  if (w == null) return null;
  final ok = [for (final id in g.calc.members()) if (defSkills.contains(id) && !(g.sim.party[id]?.down ?? true)) id];
  return Container(
    key: const ValueKey('bigWarn'),
    constraints: const BoxConstraints(maxWidth: 340),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xE03C1400),
      border: Border.all(color: const Color(0xFFFF9A3A), width: 2),
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [BoxShadow(color: Color(0x8CFF8C28), blurRadius: 14)],
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('⚠ ${w.n} · ${w.t.ceil()}초 뒤', textAlign: TextAlign.center, style: KdText.body(13, color: const Color(0xFFFFF3E0), weight: FontWeight.w700)),
      Text(
        ok.isNotEmpty ? '막기: ${ok.map((id) => '${comps[id]!.n} 「${skills[id]!.n}」').join(' · ')}' : '막을 수 있는 스킬: 브론·브리다·덕배·바오·고든·오스카',
        textAlign: TextAlign.center,
        style: KdText.body(12, color: const Color(0xFFFFD9B0), height: 1.3),
      ),
    ]),
  );
}

/// 지금 그 동료 스킬을 쓰라는 표시 (B-5 「지금!」)
bool skillNow(GameController g, String id) => g.sim.bigW != null && defSkills.contains(id) && !(g.sim.party[id]?.down ?? true);

/// B-6 성주전 대사 칸 (스킬 줄 위)
Widget? sayLineView(GameController g) {
  final q = g.sim.sayLn;
  if (q == null) return null;
  return Container(
    key: const ValueKey('sayLn'),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: const Color(0xE00A0E1A), border: Border.all(color: const Color(0x40FFFFFF)), borderRadius: BorderRadius.circular(10)),
    child: Text.rich(
      TextSpan(children: [TextSpan(text: '${_who(q.who)}  ', style: _gold), TextSpan(text: q.txt)]),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: KdText.body(12.5, color: Colors.white, height: 1.35),
    ),
  );
}

/// D. 강화 직후 화력 알림 카드 (웹 #pwrCard) — 누르면 바로 닫힘
class PwrCardView extends StatelessWidget {
  const PwrCardView(this.g, this.c, {super.key});
  final GameController g;
  final PwrCard c;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget card = GestureDetector(
      onTap: g.pwrCardClose,
      child: Container(
        constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).width * .62).clamp(160, 250)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xF23C2C0A), Color(0xF21E1606)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: const Color(0xFFFFC94A), width: 1.5),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 16, offset: Offset(0, 6))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('화력 +${c.gain}%', style: KdText.display(18, color: const Color(0xFFFFD34A))),
          if (c.eta1 != null)
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: '성주 예상 '),
                TextSpan(text: c.eta0, style: const TextStyle(decoration: TextDecoration.lineThrough, color: Color(0x99FFF3D6))),
                const TextSpan(text: ' → '),
                TextSpan(text: c.eta1, style: _gold),
              ]),
              style: KdText.body(12, color: const Color(0xFFFFF3D6), height: 1.4),
            ),
          if (c.more != null) Text('성주까지 화력 ${c.more}% 더 필요', style: KdText.body(12, color: const Color(0xFFFFF3D6), height: 1.4)),
          if (c.why.isNotEmpty) Text(c.why, style: KdText.body(12, color: const Color(0xFFE8D9B0), height: 1.4)),
        ]),
      ),
    );
    if (!reduce) {
      card = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 250),
        builder: (_, t, ch) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, -6 * (1 - t)), child: ch)),
        child: card,
      );
    }
    return Semantics(button: true, label: '화력 알림 닫기', child: KeyedSubtree(key: const ValueKey('pwrCard'), child: card));
  }
}

/// C. 「성주를 놓쳤어요」 창 (웹 bossLossSheet) — 같은 성주에게 두 번째로 질 때부터
Widget bossLossBody(GameController g, BuildContext c, BossLossEvent e) {
  final r = g.calc.bossReady(e.st), ups = g.calc.bossUps(), gold = g.state.gold;
  void go(BossUp u) {
    Navigator.of(c).pop();
    if (u.tab == 'pt') {
      if (u.comp != null) g.ptSel = u.comp!;
      g.setTab(GameTab.pt);
    } else {
      g.setTab(GameTab.up);
    }
  }

  return StatefulBuilder(builder: (c2, set) {
    final auto = g.state.raw['bossAuto'] != false;
    return KdSheetBody(
      eyebrow: '${GameCalc.bossName(e.st)} · ${e.n}번째',
      title: '성주를 놓쳤어요',
      children: [
        Text.rich(
          TextSpan(children: [const TextSpan(text: '성주 남은 체력 '), TextSpan(text: '${(e.left * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg))]),
          textAlign: TextAlign.center,
          style: KdText.body(12.5, color: KdColors.muted),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(
            height: 14,
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Color(0x1FFFFFFF)),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: e.left.clamp(0, 1).toDouble(),
                child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFF8A98), Color(0xFFE0344C)], begin: Alignment.topCenter, end: Alignment.bottomCenter))),
              ),
            ]),
          ),
        ),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: '예상 처치 '),
            TextSpan(text: etaTx(r.eta), style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
            TextSpan(text: ' / 제한 ${mmss(r.lim)}'),
            if (r.need > 1) ...[
              const TextSpan(text: ' · 필요한 화력 '),
              TextSpan(text: '지금의 ×${((r.need * 10).ceil() / 10).toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
            ],
          ]),
          textAlign: TextAlign.center,
          style: KdText.body(12.5, color: KdColors.muted, height: 1.5),
        ),
        for (var i = 0; i < ups.length; i++)
          Container(
            key: ValueKey('blup-$i'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(color: KdColors.panel2, border: Border.all(color: KdColors.line), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(ups[i].n, style: KdText.body(13, weight: FontWeight.w700)),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '비용 ${fmt(ups[i].cost)} 골드 (가진 골드 ${fmt(gold)}) · 예상 피해 '),
                      TextSpan(text: '+${(ups[i].g * 100).round() < 1 ? 1 : (ups[i].g * 100).round()}%', style: _gold),
                    ]),
                    style: KdText.body(11.5, color: KdColors.muted, height: 1.35),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              KdBuy(kind: ups[i].cost <= gold ? BuyKind.gold : BuyKind.ghost, small: true, minWidth: 56, text: '가기', onTap: () => go(ups[i])),
            ]),
          ),
        if (e.first != null)
          Text.rich(
            TextSpan(children: [const TextSpan(text: '먼저 쓰러진 동료: '), TextSpan(text: _who(e.first!), style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg))]),
            textAlign: TextAlign.center,
            style: KdText.body(12, color: KdColors.muted),
          ),
        // 광고 보고 다시 도전 (0.0.12 — 졌을 때 창 하나로 합침, 그 성주전 동안 공격력 +30%, 하루 5번)
        if (g.calc.adLeft('retry') > 0 && e.st <= land)
          KdBuy(
            key: const ValueKey('blAd'),
            kind: BuyKind.ad,
            minWidth: 0,
            label: '원할 때만 · 오늘 ${g.calc.adLeft('retry')} / ${adDefs['retry']!.n}회',
            text: '▶ 광고 보고 다시 도전 · 공격력 +30%',
            onTap: () => g.chainSheet(c, () => g.retryAd(e.st)),
          ),
        GestureDetector(
          key: const ValueKey('blAuto'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            g.state.raw['bossAuto'] = !auto;
            g.save();
            set(() {});
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(auto ? Icons.check_box : Icons.check_box_outline_blank, size: 22, color: auto ? KdColors.gold : KdColors.muted),
              const SizedBox(width: 6),
              Text('강해지면 자동으로 다시 도전', style: KdText.body(12.5)),
            ]),
          ),
        ),
      ],
      acts: KdActs(buttons: [
        KdAct('바로 다시 도전', onTap: () {
          Navigator.of(c).pop();
          g.bossRetryNow();
        }),
        KdAct('이전 웨이브에서 골드 모으기', primary: true, claim: true, onTap: () => Navigator.of(c).pop()),
      ]),
    );
  });
}
