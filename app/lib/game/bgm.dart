/// 배경음 (0.0.13 — claude/BGM.md). 6곡, Claude 작곡 · FluidR3_GM(MIT).
///
/// - 곡은 끝나면 처음부터 반복. 곡이 바뀔 때 0.8초 동안 앞 곡은 작아지고 다음 곡은 커짐(두 플레이어를 번갈아 씀).
/// - 같은 곡이 이어지면 처음부터 다시 틀지 않음. 앱이 백그라운드로 가면 멈추고 돌아오면 이어서.
/// - 음량은 효과음보다 작게: 실제 음량 = 설정 음량(0~1) × [mix].
/// - 다른 앱의 음악을 끊지 않음 (아이폰 ambient · 안드로이드 오디오 포커스 요청 안 함).
/// 시험(flutter test)에는 소리 장치가 없으므로 main.dart 에서 [Bgm.live] 를 켤 때만 소리를 냄 (곡 고르기는 시험에서도 돎).
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

class Bgm {
  /// 실제 폰에서만 true (main.dart)
  static bool live = false;

  /// 곡 이름 (app/assets/audio/bgm_<이름>.m4a)
  static const tracks = ['village', 'hunt', 'boss', 'final', 'event', 'story'];

  /// 효과음(1.0)보다 작게
  static const double mix = .55;
  static const fadeMs = 800;

  static bool on = true;
  static double vol = .5;

  /// 지금 틀고 있는(또는 틀려는) 곡
  static String? cur;
  static bool _paused = false;

  static final List<AudioPlayer?> _p = [null, null];
  static final List<String?> _pk = [null, null];
  static int _a = 0; // 지금 곡이 있는 플레이어
  static Timer? _fade;

  static double get _target => on ? vol * mix : 0;

  /// 다른 앱 음악과 섞이게 (한 번만)
  static bool _ctxSet = false;
  static Future<void> _setCtx() async {
    if (_ctxSet) return;
    _ctxSet = true;
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    } catch (_) {}
  }

  static AudioPlayer _pl(int i) => _p[i] ??= AudioPlayer(playerId: 'bgm_$i');

  /// 이 곡으로 (같은 곡이면 그대로)
  static Future<void> play(String k) async {
    if (k == cur) return;
    cur = k;
    if (!live || !on || _paused) return;
    await _switch(k);
  }

  static Future<void> _switch(String k) async {
    try {
      await _setCtx();
      final from = _a, to = 1 - _a;
      final pf = _p[from], pt = _pl(to);
      _a = to;
      _pk[to] = k;
      await pt.setReleaseMode(ReleaseMode.loop);
      await pt.setVolume(0);
      await pt.play(AssetSource('audio/bgm_$k.m4a'), volume: 0);
      _fadeTo(pt, pf);
    } catch (_) {/* 소리가 안 나도 게임은 계속 */}
  }

  /// 0.8초 동안 [up] 은 목표 음량까지, [down] 은 0까지 → 끝나면 [down] 멈춤
  static void _fadeTo(AudioPlayer up, AudioPlayer? down) {
    _fade?.cancel();
    const steps = 16;
    var i = 0;
    final d0 = down?.volume ?? 0;
    _fade = Timer.periodic(const Duration(milliseconds: fadeMs ~/ steps), (t) {
      i++;
      final f = i / steps;
      unawaited(up.setVolume(_target * f));
      if (down != null) unawaited(down.setVolume(d0 * (1 - f)));
      if (i >= steps) {
        t.cancel();
        if (down != null) unawaited(down.stop());
      }
    });
  }

  /// 설정에서 켜기/끄기·음량 바꿈
  static Future<void> setPrefs({required bool onNow, required double volNow}) async {
    final was = on;
    on = onNow;
    vol = volNow.clamp(0, 1).toDouble();
    if (!live) return;
    try {
      if (!on) {
        _fade?.cancel();
        for (final p in _p) {
          await p?.stop();
        }
        _pk[0] = _pk[1] = null;
        return;
      }
      if (!was && cur != null && !_paused) {
        await _switch(cur!);
        return;
      }
      await _p[_a]?.setVolume(_target);
    } catch (_) {}
  }

  /// 앱이 백그라운드로 감 → 멈춤
  static Future<void> pause() async {
    _paused = true;
    if (!live) return;
    _fade?.cancel();
    try {
      for (final p in _p) {
        await p?.pause();
      }
    } catch (_) {}
  }

  /// 돌아옴 → 이어서
  static Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    if (!live || !on || cur == null) return;
    try {
      final p = _p[_a];
      if (p != null && _pk[_a] == cur) {
        await p.setVolume(_target);
        await p.resume();
      } else {
        await _switch(cur!);
      }
    } catch (_) {}
  }
}
