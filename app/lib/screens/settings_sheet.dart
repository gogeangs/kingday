/// 카엘의 수첩 (웹 settingsSheet) — 계정·진동·배경음·효과음·문의·처음부터 다시 하기
/// (2026-10-27 대표님: 앱은 「저장 코드 옮기기」 빼고 계정 연결로만 · 아래 「닫기」 없이 ✕ 로)
library;

import 'package:flutter/material.dart';

import '../game/controller.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'inquiry_sheet.dart';
import 'social_sheets.dart';

/// 웹 .hdban: 금테 머리 그림 위에 글자
class HdBanner extends StatelessWidget {
  const HdBanner(this.img, this.text, {super.key, this.size = 20, this.padTop = .01, this.padBottom = 0});
  final String img, text;

  /// 글자 크기 (웹 --hs), 글자 위 여백 비율 (웹 --hp), 글자 아래 여백 비율 (웹 --hpb — 판이 위쪽에 있는 그림)
  final double size, padTop, padBottom;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: AspectRatio(
            aspectRatio: 720 / 225,
            child: Stack(fit: StackFit.expand, children: [
              kdImg('assets/game/ui/$img.png', fit: BoxFit.contain),
              Padding(
                padding: EdgeInsets.only(top: 330 * padTop, bottom: 330 * padBottom),
                child: Center(
                  child: Text(text,
                    style: KdText.display(size, color: const Color(0xFFFFE7A6))
                        .copyWith(letterSpacing: .8, shadows: const [Shadow(color: Color(0x99000000), offset: Offset(0, 2), blurRadius: 3)])),
                ),
              ),
            ]),
          ),
        ),
      );
}

void openSettings(GameController g) => g.openSheet<void>((c) => _Settings(g, c));

class _Settings extends StatefulWidget {
  const _Settings(this.g, this.sheetCtx);
  final GameController g;
  final BuildContext sheetCtx;

  @override
  State<_Settings> createState() => _SettingsState();
}

class _SettingsState extends State<_Settings> {
  bool _reset = false;

  /// 계정 삭제: 0 버튼 · 1 확인 · 2 지우는 중
  int _del = 0;

  GameController get g => widget.g;

  /// 켬/끔 한 줄: 왼쪽 이름·설명, 오른쪽 스위치 + 「켜짐」/「꺼짐」 (대표님 제보 10-27 — 「진동 켜기」가 상태인지 할 일인지 헷갈림)
  Widget _toggle(String k, String name, String sub, bool on, ValueChanged<bool> set) => GestureDetector(
        key: ValueKey('set-$k'),
        behavior: HitTestBehavior.opaque,
        onTap: () => set(!on),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
          decoration: BoxDecoration(color: KdColors.panel2, border: Border.all(color: KdColors.line), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: KdText.body(14, weight: FontWeight.w700)),
                Text(sub, style: KdText.body(11.5, color: KdColors.muted)),
              ]),
            ),
            Text(on ? '켜짐' : '꺼짐', style: KdText.body(12.5, weight: FontWeight.w700, color: on ? const Color(0xFF9BE3A8) : KdColors.muted)),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 46,
              height: 26,
              padding: const EdgeInsets.all(3),
              alignment: on ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: on ? const Color(0xFF2F8F55) : const Color(0xFF3A4256),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Container(width: 20, height: 20, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final vibOff = g.state.raw['vib'] == false;
    return KdSheetBody(
      titleWidget: const HdBanner('hd_settings', '카엘의 수첩'),
      children: [
        const KdSec('계정', small: '클라우드 저장'),
        AccountBox(g),
        const KdSec('소리·진동'),
        _toggle('vib', '진동', '보상·보스 처치 때 (아이폰은 짧은 진동)', !vibOff, (on) {
          g.state.raw['vib'] = on;
          g.save();
          if (on) g.haptic(const [30]);
          setState(() {});
        }),
        // 배경음 (0.0.13): 효과음 바로 위 · 켜면 음량 막대
        _toggle('bgm', '배경음', '마을·사냥·성주전·이벤트·이야기 곡', bgmOnOf(g.state.raw), (on) {
          g.bgmSet(on: on);
          setState(() {});
        }),
        if (bgmOnOf(g.state.raw))
          Padding(
            key: const ValueKey('set-bgmV'),
            padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
            child: Row(children: [
              Text('음량', style: KdText.body(12.5, color: KdColors.muted)),
              Expanded(
                child: Slider(
                  value: bgmVolOf(g.state.raw),
                  divisions: 10,
                  activeColor: KdColors.gold,
                  label: '${(bgmVolOf(g.state.raw) * 100).round()}',
                  onChanged: (v) {
                    g.bgmSet(vol: v);
                    setState(() {});
                  },
                ),
              ),
              SizedBox(width: 34, child: Text('${(bgmVolOf(g.state.raw) * 100).round()}', textAlign: TextAlign.right, style: KdText.figure(12.5, weight: FontWeight.w400))),
            ]),
          ),
        _toggle('snd', '효과음', '버튼·보상·전투 소리', g.state.raw['snd'] != false, (on) {
          g.state.raw['snd'] = on;
          g.save();
          if (on) g.sound('gem');
          setState(() {});
        }),
        // 웹 setFx: 눈 내리기 같은 화면 효과 끄기 (S.lowFx)
        const KdSec('화면'),
        _toggle('fx', '효과 줄이기', '눈 내리기 같은 화면 효과를 끄기', g.state.raw['lowFx'] == true, (on) {
          g.state.raw['lowFx'] = on;
          g.save();
          setState(() {});
        }),
        const KdSec('문의',small: '결제·버그·계정 · 답은 우편함으로'),
        Row(children: [
          Expanded(child: KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '문의하기', onTap: () => g.chainSheet(widget.sheetCtx, () => openInquiry(g)))),
          const SizedBox(width: 8),
          Expanded(child: KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '내 문의', onTap: () => g.chainSheet(widget.sheetCtx, () => openInquiryMine(g)))),
        ]),
        // 계정 삭제 (App Store 5.1.1(v): 계정을 만들 수 있으면 앱 안에서 지울 수도 있어야 함)
        if (g.online.on) ...[
          const KdSec('계정 삭제', small: '서버 기록까지 모두 지우기'),
          if (_del == 1) ...[
            Text('계정을 지우면 서버에 있는 계정, 연결한 구글·애플 로그인, 클라우드 저장, 랭킹·명예의 전당 기록, 우편함, 문의 내역이 모두 지워져요. 이 기기의 게임 진행도 처음부터 다시 시작해요. 되돌릴 수 없어요.',
                style: KdText.body(12.5, color: const Color(0xFFFFB3BD))),
            Row(children: [
              Expanded(child: KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '취소', onTap: () => setState(() => _del = 0))),
              const SizedBox(width: 8),
              Expanded(
                child: KdBuy(
                  kind: BuyKind.danger,
                  minWidth: 0,
                  text: '계정 삭제',
                  onTap: () async {
                    setState(() => _del = 2);
                    final r = await g.online.deleteAccount();
                    if (!mounted) return;
                    if (r != 'ok') {
                      setState(() => _del = 1);
                      g.toast(r == 'auth' ? '인터넷에 연결된 뒤 다시 해 주세요' : '계정을 지우지 못했어요. 잠시 뒤에 다시 해 주세요');
                      return;
                    }
                    Navigator.of(widget.sheetCtx).pop();
                    g.toast('계정을 지웠어요. 처음부터 다시 시작해요');
                    g.resetAll();
                  },
                ),
              ),
            ]),
          ] else if (_del == 2)
            Text('계정을 지우는 중…', style: KdText.body(12.5, color: KdColors.muted))
          else
            Row(children: [Expanded(child: KdBuy(kind: BuyKind.danger, minWidth: 0, text: '계정 삭제', onTap: () => setState(() => _del = 1)))]),
        ],
        const KdSec('처음부터 다시 하기'),
        if (_reset) ...[
          Text('정말 지울까요? 영지, 장비, 동료, 마을, 황금 이삭, 구매 기록이 모두 사라지고 되돌릴 수 없어요.',
              style: KdText.body(12.5, color: const Color(0xFFFFB3BD))),
          Row(children: [
            Expanded(child: KdBuy(kind: BuyKind.ghost, minWidth: 0, text: '취소', onTap: () => setState(() => _reset = false))),
            const SizedBox(width: 8),
            Expanded(
              child: KdBuy(
                kind: BuyKind.danger,
                minWidth: 0,
                text: '모두 지우기',
                onTap: () {
                  Navigator.of(widget.sheetCtx).pop();
                  g.resetAll();
                },
              ),
            ),
          ]),
        ] else
          Row(children: [Expanded(child: KdBuy(kind: BuyKind.danger, minWidth: 0, text: '게임 초기화', onTap: () => setState(() => _reset = true)))]),
      ],
    );
  }
}
