// 보상형 광고 (0.0.12 다시 넣음 — claude/PLAN_광고_재도입.md)
// 이용자가 버튼을 눌렀을 때만 광고. 끝까지 봐야 보상, 광고가 준비되지 않았으면 보상 없이 안내.
part of 'controller.dart';

extension GameRewardAdsX on GameController {
  /// watchAd(k, give): 오늘 남은 횟수가 있으면 광고를 보고 보상 (횟수는 S.adDay)
  Future<bool> watchAd(String k, void Function() give) async {
    if (calc.adLeft(k) <= 0) {
      toast('오늘은 다 봤어요. 내일 다시 받을 수 있어요');
      return false;
    }
    if (!await playAd()) return false;
    calc.adCount(k);
    give();
    save();
    refresh();
    pump();
    return true;
  }

  /// 광고 한 편 보기 (횟수는 부르는 쪽이 셈 — 이벤트 +1처럼 저장 칸이 따로인 것). 끝까지 봤으면 true
  Future<bool> playAd() async {
    final ctx = navKey.currentContext;
    if (ctx == null || modalOpen) return false;
    modalOpen = true;
    refresh();
    bool? watched;
    try {
      watched = await Ads.show();
      // 시험·개발 환경(실제 폰이 아님)에서만 3초 시험 광고로 대신. 실제 폰에서 광고가 준비되지 않았으면 보상 없음
      if (watched == null && !Ads.live && Ads.fake == null && ctx.mounted) {
        await showGeneralDialog<void>(
          context: ctx,
          barrierDismissible: false,
          barrierColor: const Color(0xE0000000),
          pageBuilder: (c, _, __) => _AdCountdown(onDone: () => Navigator.of(c).pop()),
        );
        watched = true;
      }
    } finally {
      modalOpen = false;
      refresh();
    }
    if (watched == null) {
      toast('광고를 불러오지 못했어요. 인터넷을 확인하고 잠시 뒤 다시 눌러 주세요');
      pump();
      return false;
    }
    if (!watched) {
      toast('광고를 끝까지 보면 받을 수 있어요');
      pump();
      return false;
    }
    return true;
  }

  /// 「성주를 놓쳤어요」 창 안 「광고 보고 다시 도전」: 바로 성주부터, 그 성주전 동안 공격력 +30% (하루 5번)
  Future<void> retryAd(int st) async {
    if (state.stage != st || sim.ch != null) return;
    await watchAd('retry', () {
      if (state.stage != st || sim.ch != null) return;
      sim.retryBoss(st);
      toast('다시 도전! 이번 성주전 동안 공격력 +30%');
    });
  }

  /// 광고 속도 x3 남은 시간(ms)
  int get spdAdLeft => math.max(0, orNum(state.raw['adSpd'], 0).toInt() - DateTime.now().millisecondsSinceEpoch);

  /// 광고 보고 입장권 +1 (하루 1번) → 도전 창 다시
  Future<void> dunAd() async {
    await watchAd('dun', () {
      calc.dunDay()['ad'] = 1;
      toast('던전 입장권 +1');
    });
    openChallenge(this);
  }

  /// 광고 보고 축복 한 번 더 (하루 1번)
  Future<void> blessAd() => watchAd('bless', () {
        calc.blessDay()['ad'] = 1;
        calc.bless['opts'] = <dynamic>[];
        toast('리엘의 축복을 한 번 더 고를 수 있어요');
      });

  /// 광고 보고 자라는 작물 바로 키우기 (하루 2번)
  Future<void> farmAd() => watchAd('farm', () {
        for (final p in state.plots) {
          if (p is Map && calc.plotState(p).st == 'grow') p['at'] = 0;
        }
        toast('리엘의 벌들이 밭을 도왔어요. 모두 다 자랐어요');
      });

  /// 이벤트 광고 +1 (이벤트마다 하루 1번 — 이벤트 저장에 기록): 신년축제 윷 1번 · 눈꽃제 눈사람 대장 도전·선물 배달 → 이벤트 창 다시
  Future<void> evAdWatch(String id, String k) async {
    if (!calc.evAdCan(id, k)) {
      toast('오늘은 다 봤어요. 내일 다시 받을 수 있어요');
      return;
    }
    if (!await playAd()) return;
    calc.evAdGive(id, k);
    toast(k == 'yut' ? '윷 던지기 +1번' : k == 'boss' ? '눈사람 대장 도전 +1' : '선물 배달 +1판');
    save();
    refresh();
    await openEventSheet(this, id, k);
  }
}

/// 시험 광고 화면: 3, 2, 1 뒤 보상 (실제 폰이 아닐 때만 — 시험·화면 캡처용)
class _AdCountdown extends StatefulWidget {
  const _AdCountdown({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_AdCountdown> createState() => _AdCountdownState();
}

class _AdCountdownState extends State<_AdCountdown> {
  int n = 3;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (n <= 1) {
        _t?.cancel();
        widget.onDone();
        return;
      }
      setState(() => n--);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('광고 자리 · 시험 모드', style: KdText.body(12, color: const Color(0xFF97A2C3))),
            const SizedBox(height: 6),
            Text('$n', style: KdText.display(56, color: const Color(0xFFFFC94A))),
            const SizedBox(height: 6),
            Text('초 뒤 보상을 받아요', style: KdText.body(14, color: Colors.white)),
          ]),
        ),
      );
}
