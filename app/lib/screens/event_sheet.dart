/// 정기 이벤트 창 (docs/content/EVENT_SNOW.md 4장 · EVENT_NEWYEAR.md 4장) — 웹 evSheet·evAttHtml·evBossHtml·evShopHtml·evMgHtml·
/// evYutHtml·evBokHtml·evOdds·evBtnTap(잠김)·evBossEnd(결과 창)·evGiftSheet(산타 피트 선물)·evTreeHit(트리 선물)·
/// evFirstSheet(새해 첫날)·seolCheck(설날 선물) 의 화면 부분.
/// 규칙·저장은 core/event.dart (EventCalc·EventAct), 흐름(대기열·도전 시작)은 game/controller_event.dart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/attendance.dart';
import '../core/calc.dart';
import '../core/data.dart';
import '../core/event.dart';
import '../core/fmt.dart';
import '../core/js.dart';
import '../core/profile_data.dart';
import '../game/controller.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'social_sheets.dart' show openRanking;

/// 'assets/ui/x.png' (웹 경로) → 'assets/game/ui/x.png' (앱 그림)
String _ga(String p) => p.startsWith('assets/game/') ? p : p.replaceFirst('assets/', 'assets/game/');

/// 남은 날 (웹 Math.max(0, Math.floor(ms / 864e5)))
int _days(num ms) {
  final v = ms / 864e5;
  return v.isFinite ? math.max(0, v.floor()) : 0;
}

String _n(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

/// 이벤트마다 마지막으로 본 탭 (웹 evTab)
final Map<String, String> _evTab = {};

/// 이벤트 창 열기 (웹 evSheet(id, tab)): 기간 중·상점만 열린 동안
Future<void> openEventSheet(GameController g, [String? id, String? tab]) async {
  final e = id != null ? evts[id] : g.calc.evCur();
  if (e == null) return;
  if (!const ['on', 'shop'].contains(g.calc.evPhase(e))) {
    g.toast('${e.n}이(가) 끝났어요');
    return;
  }
  if (tab != null) _evTab[e.id] = tab;
  g.evSheetN++; // 배경음: 이벤트 곡
  g.bgmTick();
  try {
    await g.openSheet<void>((c) => ValueListenableBuilder<int>(valueListenable: g.ui, builder: (_, __, ___) => EventSheet(g, c, id: e.id)));
  } finally {
    g.evSheetN--;
  }
}

/// 이야기 창 다음에 바로 이벤트 창 (웹 sceneQ.unshift(() => evSheet(id, tab)))
void queueEventSheet(GameController g, [String? id, String? tab]) {
  final e = id != null ? evts[id] : g.calc.evCur();
  if (e == null || !const ['on', 'shop'].contains(g.calc.evPhase(e))) return;
  if (tab != null) _evTab[e.id] = tab;
  g.queueFirst((ctx) => showKdSheet<void>(ctx, builder: (c) => ValueListenableBuilder<int>(valueListenable: g.ui, builder: (_, __, ___) => EventSheet(g, c, id: e.id))));
}

/// 영지 10 전: 「영지 10부터 함께해요」 (웹 evBtnTap 잠김)
Future<void> openEventLock(GameController g, EventDef e) {
  final d = g.calc.evDates(e);
  return g.openSheet<void>((c) => KdSheetBody(
        titleWidget: EvBanner(e),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '정기 이벤트 「${e.n}」이(가) 열렸어요!\n'),
                TextSpan(text: '영지 $evOpenLand', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
                TextSpan(text: '에 닿으면 함께할 수 있어요 · ${kstDate(d.start)} ~ ${kstDate(d.end - 1)}'),
              ]),
              textAlign: TextAlign.center,
              style: KdText.body(12, color: KdColors.muted, height: 1.6),
            ),
          ),
        ],
        acts: KdActs(buttons: [KdAct('영지 $evOpenLand부터 함께해요', primary: true, onTap: () => Navigator.of(c).pop())]),
      ));
}

/// 이벤트 배너 (웹 .hdban.evban — 글자는 눈빛 흰색)
class EvBanner extends StatelessWidget {
  const EvBanner(this.e, {super.key, this.text});
  final EventDef e;
  final String? text;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: AspectRatio(
            aspectRatio: 720 / 225,
            child: Stack(fit: StackFit.expand, children: [
              kdImg(_ga(e.art['hd'] ?? 'assets/ui/hd_snow.png')),
              Padding(
                padding: const EdgeInsets.only(top: 3.3),
                child: Center(
                  child: Text(text ?? e.n,
                      // 신년축제는 따뜻한 등불빛 (웹 .hdban.evban.ny)
                      style: e.yut != null
                          ? KdText.display(20, color: const Color(0xFFFFF4D8)).copyWith(letterSpacing: .8, shadows: const [
                              Shadow(color: Color(0xD9500A0A), offset: Offset(0, 2), blurRadius: 3),
                              Shadow(color: Color(0x99FFAA50), blurRadius: 8),
                            ])
                          : KdText.display(20, color: const Color(0xFFF2FBFF)).copyWith(letterSpacing: .8, shadows: const [
                              Shadow(color: Color(0xCC0A1E46), offset: Offset(0, 2), blurRadius: 3),
                              Shadow(color: Color(0x9978B4FF), blurRadius: 8),
                            ])),
                ),
              ),
            ]),
          ),
        ),
      );
}

// ════════════════════ 보상 그림·글 (웹 evRwTxt · evRwIc · attIc) ════════════════════
/// 보상 미리보기 글 (웹 evRwTxt)
String evRwTxt(EventDef? e, Map<String, dynamic> r, {bool short = false}) {
  switch (r['k']) {
    case 'sf':
      return '${(short ? e?.curS : null) ?? e?.curN ?? ''} ${_n(asNum(r['n']))}';
    case 'yut':
      return '윷 ${_n(asNum(r['n']))}';
    case 'bok':
      return '복주머니 ${_n(asNum(r['n']))}';
    case 'gold':
      return '골드 ${_n(asNum(r['h']))}시간';
    case 'gem':
      return '이삭 ${_n(asNum(r['n']))}';
    case 'ore':
      return '광석 ${_n(asNum(r['n']))}';
    case 'tbox':
      return '상자 ${_n(asNum(r['n']))}개';
    case 'card':
      return '동료 카드 ${_n(asNum(r['n']))}';
    case 'lcard':
      return '전설 만능 ${_n(asNum(r['n']))}';
    case 'evcard':
      return '${comps[r['id']]?.n ?? r['id']} 카드 ${_n(asNum(r['n']))}';
    case 'frame':
      return '테두리 「${decoName(pframes, r['id'] as String)}」';
    case 'badge':
      return '배지 「${decoName(badges, r['id'] as String)}」';
  }
  return '';
}

/// 받은 줄·보상 칸의 그림 (웹 attIc · 상자권 그림 · 전설 꼬리표)
Widget evKindIcon(String kind, double size) {
  final p = switch (kind) {
    'gold' => 'assets/game/ui/ui_gold.png',
    'gem' => 'assets/game/gem/ui_gem.png',
    'ore' => 'assets/game/ui/item_ore.png',
    'seed' => 'assets/game/ui/seed_wheat.png',
    'tbox' => 'assets/game/ui/item_boxticket.png',
    'tbox10' => 'assets/game/ui/item_box10ticket.png',
    'card' || 'ecard' || 'lcard' => 'assets/game/ui/card_back.png',
    _ => 'assets/game/profile/badge_att.png',
  };
  final im = kdImg(p, w: size, h: size);
  if (kind != 'lcard') return im;
  // 전설 만능 카드: 카드 뒷면 + 「전설」 꼬리표 (웹 .lcic)
  return SizedBox(
    width: size,
    height: size,
    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      im,
      Positioned(
        bottom: -2,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(color: const Color(0xFFFFC23A), borderRadius: BorderRadius.circular(5)),
          child: Text('전설', style: KdText.body(math.min(9.0, size * .34), color: const Color(0xFF2A1A00), weight: FontWeight.w700, height: 1.2)),
        ),
      ),
    ]),
  );
}

/// 보상 하나의 그림 (웹 evRwIc)
Widget evRwIcon(EventDef e, Map<String, dynamic> r, double size) {
  final k = r['k'] as String;
  if (k == 'sf') return kdImg(e.curImg, w: size, h: size);
  if (k == 'yut') return kdImg('assets/game/event/yut_front.png', w: size * .54, h: size);
  if (k == 'bok') return kdImg('assets/game/ui/item_bok.png', w: size, h: size);
  if (k == 'evcard') {
    return ClipRRect(borderRadius: BorderRadius.circular(size * .22), child: kdImg('assets/game/portraits/portrait_${r['id']}_idle.png', w: size, h: size, fit: BoxFit.cover));
  }
  if (k == 'frame') return kdImg(frameAsset(r['id'] as String), w: size, h: size);
  if (k == 'badge') return kdImg(badgeAsset(r['id'] as String), w: size, h: size);
  return evKindIcon(k, size);
}

/// 받은 보상 줄 (웹 .attrws .attrw)
class EvRowsView extends StatelessWidget {
  const EvRowsView(this.rows, {super.key});
  final List<EvRow> rows;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(children: [
            rows[i].img != null
                ? (rows[i].kind == 'evcard'
                    ? ClipRRect(borderRadius: BorderRadius.circular(8), child: kdImg(rows[i].img!, w: 24, h: 24, fit: BoxFit.cover))
                    : SizedBox(width: 24, child: Center(child: kdImg(rows[i].img!, w: rows[i].kind == 'yut' ? 14 : 24, h: 24))))
                : evKindIcon(rows[i].kind, 24),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(rows[i].text, style: KdText.body(13, weight: FontWeight.w700)),
                if (rows[i].sub.isNotEmpty) Text(rows[i].sub, style: KdText.body(12, color: KdColors.muted)),
              ]),
            ),
          ]),
        ],
      ]);
}

/// 방금 받은 것 상자 (웹 .evjust)
Widget _justBox(String? title, List<EvRow> rows, {Widget? head}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x1AFFD34A),
        border: Border.all(color: const Color(0x73FFD34A)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (head != null) ...[head, const SizedBox(height: 6)],
        if (title != null) ...[
          Text(title, textAlign: TextAlign.center, style: KdText.body(13.5, color: const Color(0xFFFFD34A), weight: FontWeight.w700)),
          const SizedBox(height: 6),
        ],
        EvRowsView(rows),
      ]),
    );

Widget _small(List<InlineSpan> spans, {double size = 12}) =>
    Text.rich(TextSpan(children: spans), style: KdText.body(size, color: KdColors.muted, height: 1.4));

const _bGold = TextStyle(color: Color(0xFFFFD34A), fontWeight: FontWeight.w700);

// ════════════════════ 이벤트 창 (웹 evSheet) ════════════════════
class EventSheet extends StatefulWidget {
  const EventSheet(this.g, this.sheet, {super.key, required this.id});
  final GameController g;
  final BuildContext sheet;
  final String id;

  @override
  State<EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<EventSheet> {
  GameController get g => widget.g;
  late String id = widget.id;

  /// 방금 받은 것 (출석·상점·윷·복주머니, 웹 just) — head 는 윷가락 결과·복주머니 열리는 그림
  ({String? title, List<EvRow> rows, Widget? head})? _just;

  /// 윷판 말이 지나갈 칸 (웹 yutAnim) — 바뀔 때마다 새로 움직임
  ({String from, List<String> path, int seq})? _yutAnim;
  int _yutSeq = 0;
  bool _rwOpen = false;

  void _tab(String k) => setState(() {
        _evTab[id] = k;
        _just = null;
      });

  void _attClaim() {
    final r = g.act((a) => a.evAttClaim(id));
    if (r.err != null) {
      if (r.err!.isNotEmpty) g.toast(r.err!);
      return;
    }
    g.haptic(const [30, 40, 70]);
    g.sound('gem');
    g.save();
    setState(() => _just = (title: '${r.i + 1}번째 출석!', rows: r.rows, head: null));
  }

  void _buy(String k) {
    final r = g.act((a) => a.evBuy(id, k));
    if (r.err != null) {
      if (r.err!.isNotEmpty) g.toast(r.err!);
      return;
    }
    g.haptic(const [25]);
    g.sound('coin');
    g.save();
    setState(() => _just = (title: null, rows: r.rows, head: null));
  }

  // ── 윷 던지기 (웹 yutGo) ──
  void _yut(bool all) {
    final from = (g.calc.evS(id)['yut'] as Map)['pos'] as String;
    final r = g.act((a) => a.yutGo(id, all));
    if (r.err != null) {
      if (r.err!.isNotEmpty) g.toast(r.err!);
      return;
    }
    g.save();
    final one = r.one;
    if (one != null) {
      g.haptic(one.res.more ? const [30, 40, 70] : const [25]);
      g.sound(one.res.more ? 'gem' : 'coin');
      final say = one.lap > 0
          ? '한 바퀴 완주! 복이 쌓여요'
          : one.res.n == '모'
              ? '모! 메에— 대박이에요!'
              : one.res.n == '윷'
                  ? '윷이다! 한 번 더!'
                  : yutShort.containsKey(one.cell) && one.cell != 'o0'
                      ? '지름길 칸! 다음엔 가운데로 질러가요'
                      : '';
      setState(() {
        _yutAnim = (from: one.from, path: one.path, seq: ++_yutSeq);
        _just = (
          title: one.lap > 0 ? '${one.lap}바퀴 완주!' : null,
          rows: r.rows,
          head: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              YutSticks(one.flat),
              const SizedBox(width: 12),
              // 좁은 화면에서도 한 줄 (넘치면 글자를 줄임)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${one.res.n}${one.res.more ? ' · 한 번 더!' : ''}',
                      key: const ValueKey('yutRes'), maxLines: 1, style: KdText.display(22, color: one.res.more ? const Color(0xFFFF9A5A) : const Color(0xFFFFD34A))),
                ),
              ),
            ]),
            if (say.isNotEmpty) Text(say, textAlign: TextAlign.center, style: KdText.body(12.5, color: const Color(0xFFFFE7A8))),
          ]),
        );
      });
      return;
    }
    g.haptic(const [30, 40, 70]);
    g.sound('gem');
    final rows = [
      if (r.yg > 0) EvRow('yut', '모서리 칸 윷 +${r.yg}', sub: '받은 윷도 이어서 모두 던졌어요', img: 'assets/game/event/yut_front.png'),
      ...r.rows,
    ];
    setState(() {
      _yutAnim = (from: from, path: const [], seq: ++_yutSeq);
      _just = (
        title: null,
        rows: rows,
        head: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${r.n}번 던졌어요${r.laps > 0 ? ' · ${r.laps}바퀴 완주!' : ''}',
              key: const ValueKey('yutAllRes'), textAlign: TextAlign.center, style: KdText.body(13.5, color: const Color(0xFFFFD34A), weight: FontWeight.w700)),
          Text([for (final q in yutRes) if ((r.cnt[q.n] ?? 0) > 0) '${q.n} ${r.cnt[q.n]}'].join(' · '),
              textAlign: TextAlign.center, style: KdText.body(12.5, color: const Color(0xFFFFE7A8))),
        ]),
      );
    });
  }

  // ── 복주머니 (웹 bokGo) ──
  void _bok(String k) {
    final r = g.act((a) => a.bokGo(id, k));
    if (r.err != null) {
      if (r.err!.isNotEmpty) g.toast(r.err!);
      return;
    }
    g.save();
    if (k == 'free') {
      g.haptic(const [25]);
      setState(() => _just = (title: '오늘의 무료 복주머니 +1', rows: const [], head: null));
      return;
    }
    g.haptic(const [30, 40, 70]);
    g.sound('gem');
    setState(() => _just = (
          title: '복주머니 ${r.n}개를 열었어요!',
          rows: r.rows,
          head: kdReduceMotion(g) ? null : const BokOpenFx(key: ValueKey('bokFx')),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final c = g.calc, e = evts[id];
    if (e == null) return const SizedBox.shrink();
    final ph = c.evPhase(e), x = c.evToday(c.evS(id)), xm = c.evXmas(e), d = c.evDates(e), back = c.evBack(x);
    final ny = e.yut != null;
    final tabs = <(String, String)>[
      if (ny) ...[
        ('yut', '윷놀이'),
        if (e.bok.isNotEmpty) ('bok', '복주머니'),
        if (e.att.isNotEmpty) ('att', '출석'),
        if (e.shop.isNotEmpty) ('shop', e.shopN),
      ] else ...[
        if (e.att.isNotEmpty) ('att', '출석'),
        if (e.boss != null) ('boss', e.boss!.n),
        if (e.shop.isNotEmpty) ('shop', e.shopN),
        if (e.mg != null && (xm || c.evMgShow(e))) ('mg', '선물 배달'),
      ],
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();
    final y = x['yut'] as Map, bk = x['bok'] as Map;
    var cur = _evTab[id] ??
        (ph == 'shop'
            ? 'shop'
            : ny
                ? (asNum(y['n']) > 0
                    ? 'yut'
                    : c.bokFreeCan(e, x)
                        ? 'bok'
                        : c.evAttCan(e)
                            ? 'att'
                            : 'yut')
                : c.evAttCan(e)
                    ? 'att'
                    : xm
                        ? 'mg'
                        : 'boss');
    if (!tabs.any((t) => t.$1 == cur)) cur = tabs.first.$1;
    _evTab[id] = cur;
    final left = _days((ph == 'on' ? d.end : d.shop) - c.evNow);
    final others = c.evList().where((o) => o.id != id).toList();
    final shut = ph == 'shop' && (cur == 'att' || cur == 'boss' || cur == 'yut');
    final sf = asNum(x['sf']), day = x['day'] as Map;
    bool tabDot(String k) =>
        (k == 'att' && c.evAttCan(e)) ||
        (k == 'boss' && ph == 'on' && e.boss != null && c.evTriesLeft(e) > 0 && !back) ||
        (k == 'mg' && c.evMgLeft(e) > 0 && !back) ||
        (k == 'yut' && c.yutCan(e) && asNum(y['n']) > 0 && !back) ||
        (k == 'bok' && (c.bokFreeCan(e, x) || (asNum(bk['n']) > 0 && !back)));

    final body = shut
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: '이벤트 기간이 끝났어요. '),
                TextSpan(text: e.shopN, style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
                TextSpan(text: '은(는) ${kstDate(d.shop - 1)}까지 열려 있어요'),
              ]),
              textAlign: TextAlign.center,
              style: KdText.body(12, color: KdColors.muted, height: 1.6),
            ),
          )
        : switch (cur) {
            'att' => _att(e, x, back),
            'boss' => _boss(e, x, back),
            'shop' => _shop(e, x),
            'yut' => _yutTab(e, x, back),
            'bok' => _bokTab(e, x, back),
            _ => _mg(e, x, back),
          };

    return KdSheetBody(
      titleWidget: EvBanner(e),
      children: [
        if (xm)
          Container(
            key: const ValueKey('evXm'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF7A1424), Color(0xFFA52234), Color(0xFF1F6B3A)]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(children: [
              Text('🎄 크리스마스 주간 · ${kstDate(d.xe - 1)}까지', textAlign: TextAlign.center, style: KdText.body(13, color: const Color(0xFFFFF3D6), weight: FontWeight.w700)),
              Text('산타 피트 선물 · 산타 눈사람 2배 · 마을 트리 · 선물 배달',
                  textAlign: TextAlign.center, style: KdText.body(11.5, color: const Color(0xE6FFF3D6), height: 1.3)),
            ]),
          ),
        // 이벤트 두 개가 겹치면 바꾸기 (웹 .evsw)
        if (others.isNotEmpty)
          Row(children: [
            for (final o in [e, ...others]) ...[
              if (o != e) const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    id = o.id;
                    _just = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: o.id == id ? const Color(0xFFBFE6FF) : KdColors.panel2,
                      border: Border.all(color: o.id == id ? const Color(0xFFBFE6FF) : KdColors.line),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('${o.n}${c.evPhase(o) == 'shop' ? ' · 상점' : ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: KdText.body(12.5, color: o.id == id ? const Color(0xFF0E2238) : KdColors.muted)),
                  ),
                ),
              ),
            ],
          ]),
        // 내 재화 · 오늘 전투 재화 · 남은 날 (웹 .evtop)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: ny ? const [Color(0xFF5A1D22), Color(0xFF3F1519)] : const [Color(0xFF23345C), Color(0xFF1B2847)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            border: Border.all(color: ny ? const Color(0xFF8A3A2C) : const Color(0xFF3B5385)),
            borderRadius: BorderRadius.circular(12),
          ),
          // D-n 은 늘 오른쪽 (웹 .evdd margin-left:auto — 줄이 넘쳐도 왼쪽으로 떨어지지 않게, QA 0.0.7)
          child: Row(children: [
            Expanded(
                child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              kdImg(e.curImg, w: 28, h: 28),
              const SizedBox(width: 5),
              Text(fmt(sf), style: KdText.display(19, color: const Color(0xFFE9F7FF))),
              const SizedBox(width: 4),
              // 좁은 화면에서 「소원 등불」이 넘치면 줄임표 (폭 320)
              Flexible(child: Text(e.curN, maxLines: 1, overflow: TextOverflow.ellipsis, style: KdText.body(12.5, color: KdColors.muted))),
            ]),
            if (ph == 'on' && e.bat != null)
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '오늘 전투 ${e.curN} '),
                  TextSpan(text: '${asNum(day['bat']).toInt()}/${_n(asNum(e.bat!['cap']))}', style: const TextStyle(color: Color(0xFFE9F7FF), fontWeight: FontWeight.w700)),
                ]),
                style: KdText.body(12.5, color: KdColors.muted),
              ),
            ])),
            const SizedBox(width: 10),
            Text('${ph == 'shop' ? '상점 ' : ''}${left > 0 ? 'D-$left' : 'D-DAY'}', style: KdText.body(12.5, color: const Color(0xFFFFD34A), weight: FontWeight.w800)),
          ]),
        ),
        if (ph == 'shop' && sf > 0)
          Text('${e.curN}은(는) ${kstDate(d.shop - 1)}이 지나면 사라져요', textAlign: TextAlign.center, style: KdText.body(12, color: const Color(0xFFFFB3BD), height: 1.5)),
        // 탭 (웹 .subtabs.evtabs)
        Row(children: [
          for (var i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                key: ValueKey('evt-${tabs[i].$1}'),
                onTap: () => _tab(tabs[i].$1),
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    height: 36,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: tabs[i].$1 == cur ? KdColors.gold : KdColors.panel2,
                      border: Border.all(color: tabs[i].$1 == cur ? KdColors.gold : KdColors.line),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(tabs[i].$2,
                          maxLines: 1, style: KdText.body(13, weight: FontWeight.w700, color: tabs[i].$1 == cur ? KdColors.goldInk : KdColors.muted).copyWith(letterSpacing: -.26)),
                    ),
                  ),
                  if (tabDot(tabs[i].$1)) const Positioned(top: -3, right: -3, child: KdRedDot()),
                ]),
              ),
            ),
          ],
        ]),
        if (_just != null) _justBox(_just!.title, _just!.rows, head: _just!.head),
        body,
      ],
      acts: KdActs(buttons: [KdAct('닫기', primary: true, onTap: () => Navigator.of(widget.sheet).pop())]),
    );
  }

  // ── 출석 14칸 (웹 evAttHtml) ──
  Widget _att(EventDef e, Map<String, dynamic> x, bool back) {
    final c = g.calc, can = c.evAttCan(e), cnt = asNum((x['att'] as Map)['cnt']).toInt(), d = c.evDates(e), n = e.att.length;
    Widget cell(int i) {
      final r = e.att[i], got = i < cnt, big = r.any((q) => q['k'] == 'evcard' || q['k'] == 'card'), nxt = i == cnt && can;
      final ic = r[r.length > 1 && r[1]['k'] != 'gold' ? 1 : 0];
      return Opacity(
        opacity: got ? .55 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(1, 14, 1, 4),
          decoration: BoxDecoration(
            color: big ? null : KdColors.panel2,
            gradient: big ? const LinearGradient(colors: [Color(0xFF3A2C5C), Color(0xFF29334F)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
            border: Border.all(color: nxt ? const Color(0xFFFFD34A) : big ? const Color(0xFFB07BFF) : KdColors.line, width: nxt ? 2 : 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              evRwIcon(e, ic, 26),
              const SizedBox(height: 2),
              // 낱말 단위로 줄 바꿈 (웹 word-break: keep-all)
              for (final q in r)
                for (final w in evRwTxt(e, q, short: true).split(' '))
                  FittedBox(fit: BoxFit.scaleDown, child: Text(w, maxLines: 1, style: KdText.body(9.5, height: 1.15))),
            ]),
            Positioned(top: -13, left: 3, child: Text('${i + 1}', style: KdText.body(10, color: KdColors.muted, height: 1))),
            if (got)
              Positioned.fill(
                child: Center(
                  child: Text('✔', style: TextStyle(fontSize: 22, color: KdColors.good, height: 1, shadows: const [Shadow(blurRadius: 2, offset: Offset(0, 1))])),
                ),
              ),
          ]),
        ),
      );
    }

    Widget line(int from) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = from; i < from + 7; i++) ...[
              if (i > from) const SizedBox(width: 4),
              Expanded(child: i < n ? cell(i) : const SizedBox()),
            ],
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var r = 0; r < n; r += 7) ...[if (r > 0) const SizedBox(height: 4), line(r)],
      const SizedBox(height: 8),
      _small([
        TextSpan(text: '${e.n} 기간(${kstDate(d.start)}~${kstDate(d.end - 1)}) 중 하루 1칸 · $n칸을 채우면 끝 · '),
        TextSpan(text: '$n칸째 ${comps[e.comp]?.n ?? ''} 카드 10장', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
      ]),
      const SizedBox(height: 8),
      KdBuy(
        key: const ValueKey('evAtt'),
        kind: BuyKind.claim,
        minWidth: 0,
        text: back
            ? '휴대폰 시간을 확인해 주세요'
            : cnt >= n
                ? '$n칸 모두 받았어요'
                : can
                    ? '${cnt + 1}번째 출석 받기'
                    : '오늘은 받았어요 · 내일 또 만나요',
        onTap: can ? _attClaim : null,
      ),
    ]);
  }

  // ── 눈사람 대장 (웹 evBossHtml) ──
  Widget _boss(EventDef e, Map<String, dynamic> x, bool back) {
    final c = g.calc, b = e.boss!, left = c.evTriesLeft(e), xm = c.evXmas(e), bs = x['boss'] as Map, st = asNum(bs['st']).toInt();
    final mile = asMap(bs['mile']) ?? const <String, dynamic>{};
    int? nxtM;
    for (var s = st; s < st + 10; s++) {
      if (b.mile(s) != null && !truthy(mile['$s'])) {
        nxtM = s;
        break;
      }
    }
    final spr = (xm ? b.sprX : b.spr)['id'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2A3C63), Color(0xFF1F2B48)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: const Color(0xFF3B5385)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          // 걷기 시트 첫 칸의 몸통 부분 (웹 .evbossimg: 640×160 으로 줄여 -38,-72)
          SizedBox(
            width: 84,
            height: 84,
            child: ClipRect(
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                Positioned(left: -38, top: -72, width: 640, height: 160, child: kdImg('assets/game/monsters/${spr}_walk.png', fit: BoxFit.fill)),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('${xm ? '🎅 산타 ' : ''}${b.n} · $st단계', style: KdText.body(14, color: const Color(0xFFE9F7FF), weight: FontWeight.w700)),
              _small([
                const TextSpan(text: '오늘 남은 도전 '),
                TextSpan(text: '$left/${c.evTries(e, x)}', style: _bGold),
                const TextSpan(text: ' · 최고 '),
                TextSpan(text: '${asNum(bs['best']).toInt()}단계', style: _bGold),
              ]),
              _small([
                TextSpan(text: '이기면 ${e.curN} '),
                TextSpan(text: _n(b.win(st) * (xm ? b.santaX : 1)), style: _bGold),
                TextSpan(text: '${xm ? ' (산타 2배)' : ''} · 져도 ${b.lose}'),
              ]),
              if (nxtM != null) _small([TextSpan(text: '$nxtM단계 첫 돌파: ${b.mile(nxtM)!.map((r) => evRwTxt(e, r)).join(' · ')}')]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 6),
      KdNote('${_n(b.lim)}초 안에 쓰러뜨리면 다음 단계로 · 기술 「${b.sk.n}」: ${_n(b.sk.every)}초마다 앞줄 동료에게 큰 피해 + ${_n(b.sk.slow)}초 느려짐 (경고가 뜨면 막기·보호막 스킬!) · 배경 하른 설원'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: KdBuy(
            key: const ValueKey('evBoss'),
            minWidth: 0,
            text: back
                ? '휴대폰 시간을 확인해 주세요'
                : left > 0
                    ? '도전하기'
                    : '오늘 도전 끝 · 내일 다시',
            onTap: left > 0 && !back ? () => g.chainSheet(widget.sheet, () => g.evBossGo(id)) : null,
          ),
        ),
        // 광고 보고 도전 +1 (0.0.12, 하루 1번 · 원할 때만)
        if (c.evAdCan(id, 'boss')) ...[
          const SizedBox(width: 6),
          KdBuy(key: const ValueKey('evAdBoss'), kind: BuyKind.ad, minWidth: 0, text: '▶ 광고 보고 +1', onTap: () => g.chainSheet(widget.sheet, () => g.evAdWatch(id, 'boss'))),
        ],
      ]),
    ]);
  }

  // ── 상점 (웹 evShopHtml) ──
  Widget _shop(EventDef e, Map<String, dynamic> x) {
    final c = g.calc, sf = asNum(x['sf']);
    var all = 0;
    for (final it in e.shop) {
      if (!it.day) all += it.p * it.lim; // 하루 한도 상품(윷)은 빼고 (웹 E.shop.filter(x => !x.day))
    }
    Widget row(EvShopItem it) {
      final left = c.evShopLeft(e, it), own = c.evShopOwned(it);
      Map<String, dynamic>? sob;
      for (final r in it.r) {
        if (r['k'] == 'evcard') sob = r;
      }
      final sid = sob?['id'] as String?;
      final lc = it.r.any((r) => r['k'] == 'lcard') && !g.acts.lcardCan();
      final mx = sid != null && c.recStar(sid) >= c.starMax(sid);
      final ok = left > 0 && !own && !lc && !mx && sf >= it.p;
      final nm = sid != null ? '${comps[sid]?.n ?? sid} 카드 ${_n(asNum(sob!['n']))}장' : it.r.map((r) => evRwTxt(e, r)).join(' · ');
      final jl = sid != null ? c.evJoinLeft(sid) : 0;
      final sub = <InlineSpan>[
        if (sid != null && jl > 0) ...[
          const TextSpan(text: '합류까지 '),
          TextSpan(text: '$jl장', style: _bGold),
          TextSpan(text: ' · ${GameCalc.gr(sid).n} ${jobName[jobOf[sid]] ?? ''} · 일반 카드 뽑기에 안 나와요 · '),
        ] else if (sid != null)
          TextSpan(text: mx ? '별을 모두 모았어요 · ' : '합류했어요 · ★ 올리기 카드 · ')
        else if (own)
          const TextSpan(text: '이미 가지고 있어요 · ')
        else if (lc)
          const TextSpan(text: '전설 동료 카드가 나오기 시작하면 살 수 있어요 · '),
        TextSpan(text: '${it.day ? '오늘 ' : ''}남은 ${math.max(0, left)}/${it.lim}'),
      ];
      return Opacity(
        opacity: left <= 0 || own ? .55 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: it.hot ? null : KdColors.panel2,
            gradient: it.hot ? const LinearGradient(colors: [Color(0xFF3D3320), Color(0xFF29334F)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : null,
            border: Border.all(color: it.hot ? const Color(0xFFFFD34A) : KdColors.line, width: it.hot ? 1.5 : 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            evRwIcon(e, it.r.first, 34),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(nm, style: KdText.body(13.5, weight: FontWeight.w700)),
                _small(sub, size: 11.5),
              ]),
            ),
            const SizedBox(width: 6),
            KdBuy(
              key: ValueKey('evbuy-${it.k}'),
              kind: ok ? BuyKind.gold : BuyKind.ghost,
              small: true,
              minWidth: 70,
              costIcon: e.curImg,
              cost: it.p,
              onTap: left > 0 && !own ? () => _buy(it.k) : null,
            ),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < e.shop.length; i++) ...[if (i > 0) const SizedBox(height: 6), row(e.shop[i])],
      const SizedBox(height: 6),
      KdNote('전부 사면 ${fmt(all)}${e.shop.any((it) => it.day) ? ' (윷 빼고)' : ''} · 매일 오면 ${comps[e.comp]?.n ?? ''}·테두리·배지는 확실히 받을 수 있어요. '
          '${e.yut != null ? '내년 새해' : '다음 겨울'}에도 같은 상점이 다시 열려요'),
    ]);
  }

  // ── 윷놀이 (웹 evYutHtml) ──
  Widget _yutTab(EventDef e, Map<String, dynamic> x, bool back) {
    final c = g.calc, yd = e.yut!, y = x['yut'] as Map, n = asNum(y['n']).toInt(), laps = asNum(y['laps']).toInt(), nl = yd.nextLap(laps);
    final can = c.yutCan(e);
    final b = _bGold.copyWith(color: const Color(0xFFFFE7A8));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 6),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: YutBoard(e, pos: y['pos'] as String, anim: _yutAnim, reduce: kdReduceMotion(g)),
        ),
      ),
      const SizedBox(height: 4),
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          kdImg('assets/game/event/yut_front.png', w: 14, h: 26),
          const SizedBox(width: 4),
          _small([const TextSpan(text: '윷 '), TextSpan(text: '$n', style: b), const TextSpan(text: '개')], size: 12.5),
        ]),
        _small([
          TextSpan(text: '$laps바퀴'),
          if (nl != null) ...[
            const TextSpan(text: ' · '),
            TextSpan(text: '$nl바퀴', style: b),
            TextSpan(text: ' ${yd.laps[nl]!.map((r) => evRwTxt(e, r)).join(' · ')}'),
          ] else
            const TextSpan(text: ' · 바퀴 보상 다 받음'),
        ], size: 12.5),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          flex: 3,
          child: KdBuy(
            key: const ValueKey('yutGo'),
            minWidth: 0,
            text: back
                ? '휴대폰 시간을 확인해 주세요'
                : n > 0
                    ? '던지기'
                    : '윷이 없어요',
            onTap: can && n > 0 && !back ? () => _yut(false) : null,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 2,
          child: KdBuy(key: const ValueKey('yutAll'), kind: BuyKind.ghost, minWidth: 0, text: '모두 던지기', onTap: can && n > 1 && !back ? () => _yut(true) : null),
        ),
      ]),
      // 광고 보고 윷 1번 더 (0.0.12, 하루 1번 · 원할 때만)
      if (c.evAdCan(id, 'yut')) ...[
        const SizedBox(height: 6),
        KdBuy(key: const ValueKey('evAdYut'), kind: BuyKind.ad, minWidth: 0, text: '▶ 광고 보고 윷 1번 더', onTap: () => g.chainSheet(widget.sheet, () => g.evAdWatch(id, 'yut'))),
      ],
      const SizedBox(height: 6),
      Text.rich(
        TextSpan(children: [
          TextSpan(
              text: '오늘 윷: 접속 ${y['dl'] == c.evDay() ? '✓' : '·'} · 사냥 ${asNum(y['bat']).toInt()}/${yd.cap} (마물 ${yd.per}마리마다) · 출석 짝수 칸 · 모서리 칸 · ${e.shopN} · '
                  '모서리(★)나 가운데에 딱 멈추면 다음엔 지름길 · 한 바퀴마다 ${e.curN} ${_n(asNum(yd.lap.first['n']))} '),
          WidgetSpan(alignment: PlaceholderAlignment.middle, child: _OddsLink(key: const ValueKey('yutOdds'), onTap: () => _odds(e, 'yut'))),
        ]),
        style: KdText.body(12, color: KdColors.muted, height: 1.45),
      ),
    ]);
  }

  // ── 복주머니 (웹 evBokHtml) ──
  Widget _bokTab(EventDef e, Map<String, dynamic> x, bool back) {
    final c = g.calc, bk = x['bok'] as Map, n = asNum(bk['n']).toInt(), free = c.bokFreeCan(e, x), on = const ['on', 'shop'].contains(c.evPhase(e));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        margin: const EdgeInsets.only(top: 2, bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF5A1D22), Color(0xFF3F1519)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: const Color(0xFF8A3A2C)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          BokWobble(on: n > 0 && !kdReduceMotion(g)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('복주머니 $n개', style: KdText.body(14, weight: FontWeight.w700)),
              Text('무엇이 나올지 모르는 주머니 · 돈으로는 팔지 않아요', style: KdText.body(11.5, color: KdColors.muted, height: 1.35)),
              Text('얻는 곳: 매일 무료 1개 · 윷판 복 칸 · 출석 짝수 칸 · 새해 첫날 선물', style: KdText.body(11.5, color: KdColors.muted, height: 1.35)),
            ]),
          ),
        ]),
      ),
      if (free)
        KdBuy(key: const ValueKey('bokFree'), kind: BuyKind.claim, minWidth: 0, text: '오늘의 무료 복주머니 받기', onTap: () => _bok('free'))
      else if (c.evPhase(e) == 'on')
        Text(back ? '휴대폰 시간을 확인해 주세요' : '오늘 무료 복주머니는 받았어요 · 내일 또 생겨요', textAlign: TextAlign.center, style: KdText.body(12, color: KdColors.muted, height: 1.5)),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          flex: 3,
          child: KdBuy(
              key: const ValueKey('bokOne'), kind: n > 0 && !free ? BuyKind.gold : BuyKind.ghost, minWidth: 0, text: '열기', onTap: on && n > 0 && !back ? () => _bok('one') : null),
        ),
        const SizedBox(width: 6),
        Expanded(flex: 2, child: KdBuy(key: const ValueKey('bokAll'), kind: BuyKind.ghost, minWidth: 0, text: '모두 열기', onTap: on && n > 1 && !back ? () => _bok('all') : null)),
      ]),
      const SizedBox(height: 6),
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${e.bok.map((pr) => '${pr.$2.map((r) => evRwTxt(e, r)).join(' · ')} ${_n(pr.$1)}%').join(' · ')} '),
          WidgetSpan(alignment: PlaceholderAlignment.middle, child: _OddsLink(key: const ValueKey('bokOdds'), onTap: () => _odds(e, 'bok'))),
        ]),
        style: KdText.body(12, color: KdColors.muted, height: 1.45),
      ),
    ]);
  }

  /// 확률 보기 (웹 evOdds) — 닫으면 이벤트 창으로
  void _odds(EventDef e, String k) => g.chainSheet(widget.sheet, () => g.openSheet<void>((c) => evOddsBody(c, e, k, onBack: () => g.chainSheet(c, () => openEventSheet(g, e.id, k)))));

  // ── 선물 배달 (웹 evMgHtml) ──
  Widget _mg(EventDef e, Map<String, dynamic> x, bool back) {
    final c = g.calc, m = mgEvs[e.mg];
    if (m == null) return const SizedBox.shrink();
    final on = c.evMgOn(e), left = c.evMgLeft(e), gm = x['mg'] as Map;
    final settle = evT(m.settle) ?? 0, settled = c.evNow >= settle;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1C2650), Color(0xFF131A38)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: const Color(0xFF3B5385)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          kdImg('assets/game/mini/sled.png', w: 96, h: 64, fit: BoxFit.cover, align: Alignment.topLeft),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('🎁 선물 배달', style: KdText.body(14, weight: FontWeight.w700)),
              _small(on
                  ? [
                      const TextSpan(text: '오늘 남은 판 '),
                      TextSpan(text: '$left/${m.daily}', style: _bGold),
                      const TextSpan(text: ' · 연습판은 무제한'),
                    ]
                  : [TextSpan(text: settled ? '랭킹 정산이 끝났어요 · 보상은 우편함으로' : '크리스마스 주간에 열려요')]),
              _small([const TextSpan(text: '내 최고 '), TextSpan(text: '${fmt(asNum(gm['best']))}점', style: _bGold)]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 6),
      _small([
        const TextSpan(text: '30초 동안 화면을 눌러 굴뚝에 선물을 넣어요. 굴뚝 10점 × 연속 배수(5번마다 +1배, 최대 5배) · 한가운데 +5 · '),
        const TextSpan(text: '황금 굴뚝', style: _bGold),
        TextSpan(text: ' 30점 · 연기 나는 굴뚝은 연속이 끊겨요. 판마다 ${e.curN} 점수÷10 (최대 100)'),
      ]),
      if (on) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            flex: 3,
            child: KdBuy(
              key: const ValueKey('evMgGo'),
              minWidth: 0,
              text: back
                  ? '휴대폰 시간을 확인해 주세요'
                  : left > 0
                      ? '시작'
                      : '오늘 판 끝',
              onTap: left > 0 && !back ? () => g.chainSheet(widget.sheet, () => g.evMgStart(id, false)) : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(flex: 2, child: KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '연습', onTap: () => g.chainSheet(widget.sheet, () => g.evMgStart(id, true)))),
          // 광고 보고 +1판 (0.0.12, 하루 1번 · 원할 때만)
          if (c.evAdCan(id, 'mg')) ...[
            const SizedBox(width: 6),
            Expanded(flex: 3, child: KdBuy(key: const ValueKey('evAdMg'), kind: BuyKind.ad, minWidth: 0, text: '▶ 광고 +1판', onTap: () => g.chainSheet(widget.sheet, () => g.evAdWatch(id, 'mg')))),
          ],
        ]),
      ],
      const SizedBox(height: 8),
      KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '🏆 선물 배달 랭킹', onTap: () => g.chainSheet(widget.sheet, () => openRanking(g, 'mg'))),
      const SizedBox(height: 6),
      // 랭킹 보상 (웹 <details class="evrw">)
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _rwOpen = !_rwOpen),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text('${_rwOpen ? '▾' : '▸'} 랭킹 보상 (${kstDate(settle - 1)} 하루 끝에 정산 → 우편)', style: KdText.body(12.5)),
        ),
      ),
      if (_rwOpen) ...[
        for (final (a, b) in m.rew) Padding(padding: const EdgeInsets.symmetric(vertical: 1), child: KdKv(a, b)),
        const KdNote('크리스마스 주간 동안 보상 판 한 판 최고 점수로 순위를 정해요 (같은 점수면 먼저 낸 사람)'),
      ],
    ]);
  }
}

// ════════════════════ 결과·선물 창 (controller_event 가 띄움) ════════════════════
/// 눈사람 대장 결과 (웹 evBossEnd)
Widget evBossResultBody(GameController g, BuildContext c, {required String id, required bool won, required int stg, required bool santa, required int sf, required List<EvRow> rows}) {
  final e = evts[id]!, b = e.boss!, left = g.calc.evTriesLeft(e), best = asNum((g.calc.evS(id)['boss'] as Map)['best']).toInt();
  return KdSheetBody(
    eyebrow: '${e.n} · ${santa ? '산타 ' : ''}${b.n}',
    title: won ? '$stg단계 돌파!' : '$stg단계 실패',
    children: [
      Text('「${won ? b.sayWin : b.sayLose}」', textAlign: TextAlign.center, style: KdText.body(15, color: const Color(0xFFCFE8FF), weight: FontWeight.w600)),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        kdImg(e.curImg, w: 36, h: 36),
        const SizedBox(width: 6),
        Text('+$sf', style: KdText.display(26, color: const Color(0xFFE9F7FF))),
        const SizedBox(width: 6),
        Flexible(child: Text('${e.curN}${won && santa ? ' (산타 2배)' : won ? '' : ' (져도 받아요)'}', style: KdText.body(12, color: KdColors.muted))),
      ]),
      if (rows.isNotEmpty) ...[
        Text('$stg단계 첫 돌파 보상', textAlign: TextAlign.center, style: KdText.body(12, color: const Color(0xFFFFD34A), height: 1.6)),
        EvRowsView(rows),
      ],
      Text.rich(
        TextSpan(children: [
          TextSpan(text: '${won ? '다음 ${stg + 1}단계' : '원정대를 키워서 다시 와요'} · 오늘 남은 도전 '),
          TextSpan(text: '$left', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
          TextSpan(text: '번 · 최고 $best단계'),
        ]),
        textAlign: TextAlign.center,
        style: KdText.body(12, color: KdColors.muted, height: 1.6),
      ),
    ],
    acts: KdActs(buttons: [
      KdAct('이벤트 창', onTap: () => g.chainSheet(c, () => openEventSheet(g, id, 'boss'))),
      KdAct(left > 0 ? '다시 도전' : '확인', primary: true, onTap: () {
        if (left > 0) {
          g.chainSheet(c, () => g.evBossGo(id));
        } else {
          Navigator.of(c).pop();
        }
      }),
    ]),
  );
}

/// 산타 피트의 선물 (웹 evGiftSheet)
Widget evGiftBody(GameController g, BuildContext c, EventDef e, bool big, List<EvRow> rows) => KdSheetBody(
      children: [
        Row(children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFF2A1A20),
              border: Border.all(color: const Color(0xFFD93A4A), width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(borderRadius: BorderRadius.circular(10), child: kdImg('assets/game/portraits/portrait_pete_santa_${big ? 'laugh' : 'idle'}.png', fit: BoxFit.cover)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('크리스마스 주간 · ${kstDate(g.calc.evNow)}', style: KdText.body(12, color: KdColors.gold).copyWith(letterSpacing: 2.4)),
              Text(big ? '산타 피트의 큰 선물!' : '산타 피트의 선물', style: KdText.display(20)),
            ]),
          ),
        ]),
        if (big) for (final p in e.line('big')) Para(p),
        EvRowsView(rows),
        KdNote('${big ? '메리 크리스마스!' : '크리스마스(25일)에는 큰 선물이 있어요'} · 5일 중 3일 접속하면 배지 「메리 크리스마스」', center: true),
      ],
      acts: KdActs(buttons: [KdAct('받기', primary: true, claim: true, onTap: () => Navigator.of(c).pop())]),
    );

/// 마을 광장 트리 선물 (웹 evTreeHit)
Widget evTreeBody(BuildContext c, List<EvRow> rows) => KdSheetBody(
      eyebrow: '마을 광장',
      title: '🎄 트리 아래 선물',
      children: [
        EvRowsView(rows),
        const KdNote('크리스마스 주간에는 하루 1번 선물이 생겨요', center: true),
      ],
      acts: KdActs(buttons: [KdAct('받기', primary: true, claim: true, onTap: () => Navigator.of(c).pop())]),
    );

// ════════════════════ 신년축제 (윷판·윷가락·복주머니·확률·새해 첫날·설날) ════════════════════
/// 움직임 줄이기 (기기 설정, 웹 RM)
bool kdReduceMotion(GameController g) => WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

/// 「확률 보기」 글자 버튼 (웹 .lnk) — 누르기 쉽게 위아래를 넉넉히
class _OddsLink extends StatelessWidget {
  const _OddsLink({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Text('확률 보기', style: KdText.body(12, color: KdColors.gold, weight: FontWeight.w700).copyWith(decoration: TextDecoration.underline, decorationColor: KdColors.gold)),
        ),
      );
}

/// 윷가락 4개 (평평한 면 flat 개, 웹 yutSticks)
class YutSticks extends StatelessWidget {
  const YutSticks(this.flat, {super.key});
  final int flat;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 4; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Transform.rotate(angle: (i - 1.5) * 9 * math.pi / 180, child: kdImg('assets/game/event/yut_${i < flat ? 'front' : 'back'}.png', w: 15, h: 42)),
          ),
      ]);
}

/// 윷판 (웹 .yutbd): 판 그림 위 칸 아이콘 · 말 (칸마다 건너뛰며 움직임, 움직임 줄이기면 바로)
class YutBoard extends StatefulWidget {
  const YutBoard(this.e, {super.key, required this.pos, this.anim, this.reduce = false});
  final EventDef e;
  final String pos;
  final ({String from, List<String> path, int seq})? anim;
  final bool reduce;

  @override
  State<YutBoard> createState() => _YutBoardState();
}

class _YutBoardState extends State<YutBoard> {
  late String _at = widget.pos;
  int _seq = 0, _hop = 0;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didUpdateWidget(YutBoard old) {
    super.didUpdateWidget(old);
    _play();
  }

  void _play() {
    final a = widget.anim;
    if (a == null || a.seq == _seq) {
      if (a == null) _at = widget.pos;
      return;
    }
    _seq = a.seq;
    if (widget.reduce || a.path.isEmpty) {
      _at = widget.pos;
      return;
    }
    _at = a.from;
    for (var i = 0; i < a.path.length; i++) {
      final k = a.path[i], seq = a.seq;
      Future<void>.delayed(Duration(milliseconds: 140 + i * 190), () {
        if (!mounted || _seq != seq) return;
        setState(() {
          _at = k == 'END' ? 'o0' : k;
          _hop++;
        });
      });
    }
  }

  /// 칸 아이콘 (웹 evYutHtml 의 ic): 모서리(윷 포함) ★ · 등불 · 복주머니 · 카드 · 그 밖은 보상 그림
  Widget? _ic(List<Map<String, dynamic>>? r, double sz) {
    if (r == null || r.isEmpty) return null;
    final k = r.last['k'] == 'yut'
        ? 'star'
        : r.first['k'] == 'sf'
            ? 'lantern'
            : r.first['k'] == 'bok'
                ? 'bok'
                : r.first['k'] == 'card'
                    ? 'card'
                    : '';
    return k.isNotEmpty ? kdImg('assets/game/event/tile_$k.png', w: sz, h: sz) : evRwIcon(widget.e, r.first, sz);
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(builder: (_, bc) {
          final w = bc.maxWidth;
          Offset at(String k) {
            final cell = yutCells[k] ?? yutCells['o0']!;
            return Offset(cell.x / 1024 * w, cell.y / 1024 * w);
          }

          final pc = at(_at), pw = w * .105;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: kdImg('assets/game/event/yut_board.png', fit: BoxFit.contain)),
            for (final cell in yutCells.values)
              () {
                final big = cell.corner || cell.mid || cell.k == 'o0', sz = w * (big ? .10 : .08), o = at(cell.k);
                return Positioned(
                  left: o.dx - sz / 2,
                  top: o.dy - sz / 2,
                  width: sz,
                  height: sz,
                  child: Center(
                    child: cell.k == 'o0'
                        ? FittedBox(child: Text('출발', style: KdText.body(10, color: const Color(0xFF6B1018), weight: FontWeight.w800).copyWith(letterSpacing: -.4)))
                        : (_ic(cell.r, sz * .8) ?? const SizedBox()),
                  ),
                );
              }(),
            AnimatedPositioned(
              key: const ValueKey('yutPc'),
              duration: widget.reduce ? Duration.zero : const Duration(milliseconds: 170),
              curve: Curves.easeOut,
              left: pc.dx - pw / 2,
              top: pc.dy - pw * .66 * 1.0,
              width: pw,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_hop),
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: widget.reduce || _hop == 0 ? 0 : 190),
                builder: (_, t, child) => Transform.translate(offset: Offset(0, -math.sin(t * math.pi) * pw * .22), child: child),
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x8C000000), blurRadius: 3, offset: Offset(0, 3))], shape: BoxShape.circle),
                  child: kdImg('assets/game/event/yut_piece.png', w: pw),
                ),
              ),
            ),
          ]);
        }),
      );
}

/// 복주머니 흔들림 (웹 .bokimg.wob)
class BokWobble extends StatefulWidget {
  const BokWobble({super.key, required this.on});
  final bool on;
  @override
  State<BokWobble> createState() => _BokWobbleState();
}

class _BokWobbleState extends State<BokWobble> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.on) _a.repeat();
  }

  @override
  void didUpdateWidget(BokWobble old) {
    super.didUpdateWidget(old);
    if (widget.on && !_a.isAnimating) _a.repeat();
    if (!widget.on && _a.isAnimating) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  /// 0~70% 가만히 → 78% −9° → 86% 8° → 93% −4° → 100% 0
  static double _deg(double t) {
    const k = [(0.70, 0.0), (0.78, -9.0), (0.86, 8.0), (0.93, -4.0), (1.0, 0.0)];
    var p = (0.0, 0.0);
    for (final q in k) {
      if (t <= q.$1) return t <= p.$1 || q.$1 == p.$1 ? p.$2 : p.$2 + (q.$2 - p.$2) * (t - p.$1) / (q.$1 - p.$1);
      p = q;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, child) => Transform.rotate(angle: _deg(_a.value) * math.pi / 180, alignment: const Alignment(0, .7), child: child),
        child: kdImg('assets/game/ui/item_bok.png', w: 56, h: 56),
      );
}

/// 복주머니 「펑」 열리는 그림 4프레임 (웹 .bokfx: 0.7초, fx_bok.png 가로 4칸)
class BokOpenFx extends StatelessWidget {
  const BokOpenFx({super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          builder: (_, t, __) {
            final f = math.min(3, (t * 4).floor());
            return SizedBox(
              width: 96,
              height: 96,
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: 384,
                  alignment: Alignment((f / 3) * 2 - 1, 0),
                  child: kdImg('assets/game/fx/fx_bok.png', w: 384, h: 96, fit: BoxFit.fill),
                ),
              ),
            );
          },
        ),
      );
}

/// 확률 보기 창 (웹 evOdds: 윷 던지기 · 복주머니)
Widget evOddsBody(BuildContext c, EventDef e, String k, {required VoidCallback onBack}) {
  final rows = k == 'yut'
      ? [for (final r in [...yutRes.skip(1), yutRes.first]) ('${r.n}${r.more ? ' (한 번 더)' : ''}', '${r.m}칸', '${_n(r.p)}%')]
      : [for (final (p, r) in e.bok) (r.map((q) => evRwTxt(e, q)).join(' · '), '', '${_n(p)}%')];
  return KdSheetBody(
    eyebrow: e.n,
    title: k == 'yut' ? '윷 던지기 확률' : '복주머니 확률',
    children: [
      Container(
        decoration: BoxDecoration(border: Border.all(color: KdColors.line), borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              key: ValueKey('odds-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: KdColors.line)) : null),
              child: Row(children: [
                Expanded(child: Text(rows[i].$1, style: KdText.body(13))),
                if (rows[i].$2.isNotEmpty) SizedBox(width: 44, child: Text(rows[i].$2, textAlign: TextAlign.right, style: KdText.body(13, color: KdColors.muted))),
                SizedBox(width: 60, child: Text(rows[i].$3, textAlign: TextAlign.right, style: KdText.body(13, weight: FontWeight.w700, color: KdColors.gold))),
              ]),
            ),
        ]),
      ),
      KdNote(k == 'yut'
          ? '윷가락 4개를 던져 평평한 면이 1개면 도, 2개 개, 3개 걸, 4개 윷, 0개 모예요 (실제 윷과 같은 확률). 빽도는 없어요. 윷·모가 나오면 윷을 쓰지 않고 한 번 더 던져요'
          : '복주머니 하나를 열 때마다 위 확률로 하나가 나와요. 돈으로는 팔지 않아요'),
    ],
    acts: KdActs(buttons: [KdAct('돌아가기', primary: true, onTap: onBack)]),
  );
}

/// 새해 첫날 선물 (웹 evFirstSheet)
Widget evFirstBody(BuildContext c, EventDef e, List<EvRow> rows) => KdSheetBody(
      titleWidget: EvBanner(e, text: '새해 첫날'),
      children: [
        Text('${asNum(e.first?['year'])}년 새해 복 많이 받으세요! 오늘만 받는 큰 선물이에요', textAlign: TextAlign.center, style: KdText.body(12, color: KdColors.muted, height: 1.6)),
        EvRowsView(rows),
      ],
      acts: KdActs(buttons: [KdAct('받기', primary: true, claim: true, onTap: () => Navigator.of(c).pop())]),
    );

/// 설날 선물 (웹 seolCheck 의 창)
Widget evSeolBody(BuildContext c, GameController g, bool first, List<EvRow> rows) => KdSheetBody(
      eyebrow: '설날 · ${kstDate(g.calc.evNow)}',
      title: '🧧 설날 선물',
      children: [
        if (first) for (final p in seolDef.lines) Para(p),
        EvRowsView(rows),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: '설날 사흘 동안 매일 선물 · 마르타의 떡국으로 '),
            TextSpan(text: '골드 +${(seolDef.gold * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: KdColors.fg)),
            TextSpan(text: ' (${kstDate(g.calc.seolDates().end - 1)}까지)'),
          ]),
          textAlign: TextAlign.center,
          style: KdText.body(12, color: KdColors.muted, height: 1.6),
        ),
      ],
      acts: KdActs(buttons: [KdAct('받기', primary: true, claim: true, onTap: () => Navigator.of(c).pop())]),
    );
