// 배경음 고르기 (0.0.13 — claude/BGM.md 「화면별 곡」)
part of 'controller.dart';

/// 지금 화면에 맞는 곡. null = 위에 없는 화면 → 지금 곡을 그대로 이어서
String? bgmPick({
  required bool title,
  required bool story,
  required bool event,
  required GameTab? tab,
  required String? chMode,
  required int stage,
  required bool boss,
}) {
  if (story) return 'story'; // 이야기 대화·엔딩
  if (event) return 'event'; // 이벤트 창·미니게임(선물 배달)
  if (chMode == 'ev') return 'event'; // 눈사람 대장 도전
  if (title) return 'village';
  if (tab == GameTab.vl) return 'village';
  if (tab != null) return null; // 장비·원정대·단련·지도 탭: 이어서
  if (chMode != null) return boss ? 'boss' : 'hunt'; // 시련의 탑·요일 던전
  if (GameCalc.isCap(stage)) return 'final'; // 왕도·발타사르
  return boss ? 'boss' : 'hunt';
}

/// 배경음 설정 (새 저장 칸 S.bgm · S.bgmV — 없으면 켬 · 0.5)
bool bgmOnOf(Map<String, dynamic> raw) => raw['bgm'] != false;
double bgmVolOf(Map<String, dynamic> raw) {
  final v = raw['bgmV'];
  return v is num && v.isFinite ? v.clamp(0, 1).toDouble() : .5;
}

extension GameBgmX on GameController {
  /// 이야기 창에 인물 대사가 있으면 이야기 곡 (안내만 있는 작은 창은 곡을 바꾸지 않음)
  static bool storyParas(List<String> paras) => paras.any((p) => !p.startsWith('sys:'));

  /// 0.4초마다: 화면에 맞는 곡으로
  void bgmTick() {
    final k = bgmPick(
      title: titleOpen,
      story: sceneOn && sceneStory,
      event: evSheetN > 0 || _mgOn != null,
      tab: tab,
      chMode: sim.ch?.mode,
      stage: state.stage,
      boss: sim.mons.any((m) => m.boss && m.dead == 0),
    );
    if (k != null) unawaited(Bgm.play(k));
  }

  /// 설정 화면에서 켜기/끄기·음량
  void bgmSet({bool? on, double? vol}) {
    if (on != null) state.raw['bgm'] = on;
    if (vol != null) state.raw['bgmV'] = (vol * 100).round() / 100;
    save();
    unawaited(Bgm.setPrefs(onNow: bgmOnOf(state.raw), volNow: bgmVolOf(state.raw)));
  }
}
