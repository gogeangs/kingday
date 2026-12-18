// 배경음 플레이어 (0.0.13 리뷰 P2): 곡 전환 중에 멈춤·설정 끄기가 오면 소리가 다시 나지 않아야 함
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kingday/game/bgm.dart';

/// 가짜 플레이어: start 는 시험이 끝을 정할 수 있게 Completer 로 기다림
class FakeOut implements BgmOut {
  FakeOut(this.i);
  final int i;
  String? asset;
  bool playing = false, paused = false;
  @override
  double volume = 0;
  Completer<void>? gate;

  /// 지금 소리가 나는지
  bool get audible => playing && !paused && volume > 0;

  @override
  Future<void> start(String a) async {
    asset = a;
    volume = 0;
    final g = gate;
    if (g != null) await g.future;
    playing = true;
    paused = false;
  }

  @override
  Future<void> setVolume(double v) async => volume = v;
  @override
  Future<void> stop() async {
    playing = false;
    paused = false;
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = false;
}

void main() {
  late List<FakeOut> outs;
  Completer<void>? nextGate;

  setUp(() {
    Bgm.resetForTest();
    Bgm.live = true;
    outs = [];
    nextGate = null;
    Bgm.setCtx = () async {};
    Bgm.makeOut = (i) {
      final o = FakeOut(i)..gate = nextGate;
      outs.add(o);
      return o;
    };
  });
  tearDown(() {
    Bgm.resetForTest();
    Bgm.live = false;
  });

  /// 페이드(0.8초)가 끝날 때까지
  Future<void> fade() => Future<void>.delayed(const Duration(milliseconds: Bgm.fadeMs + 200));
  bool anyAudible() => outs.any((o) => o.audible || (o.playing && !o.paused));

  test('전환 중 pause → 소리 안 남', () async {
    nextGate = Completer<void>();
    final f = Bgm.play('hunt');
    await Future<void>.delayed(Duration.zero);
    await Bgm.pause(); // 전환이 start 를 기다리는 사이에 앱이 백그라운드로
    nextGate!.complete();
    await f;
    await fade();
    expect(anyAudible(), isFalse, reason: '전환이 끝까지 가서 다시 울리면 안 됨');
  });

  test('전환 중 설정 끄기 → 소리 안 남', () async {
    nextGate = Completer<void>();
    final f = Bgm.play('boss');
    await Future<void>.delayed(Duration.zero);
    await Bgm.setPrefs(onNow: false, volNow: .5);
    nextGate!.complete();
    await f;
    await fade();
    expect(anyAudible(), isFalse);
  });

  test('pause 뒤 resume → 지금 곡 재생', () async {
    await Bgm.play('village');
    await fade();
    expect(outs.where((o) => o.audible).map((o) => o.asset), ['audio/bgm_village.m4a']);
    await Bgm.pause();
    expect(anyAudible(), isFalse);
    await Bgm.play('hunt'); // 백그라운드에서 화면이 바뀜 → 곡만 정해 둠
    expect(anyAudible(), isFalse);
    await Bgm.resume();
    await fade();
    expect(outs.where((o) => o.audible).map((o) => o.asset), ['audio/bgm_hunt.m4a'], reason: '돌아오면 지금 곡(cur)');
  });

  test('전환 중 pause 뒤 resume → 지금 곡 하나만 재생', () async {
    nextGate = Completer<void>();
    final f = Bgm.play('event');
    await Future<void>.delayed(Duration.zero);
    await Bgm.pause();
    nextGate!.complete();
    await f;
    nextGate = null;
    for (final o in outs) {
      o.gate = null;
    }
    await Bgm.resume();
    await fade();
    expect(outs.where((o) => o.playing && !o.paused).map((o) => o.asset), ['audio/bgm_event.m4a']);
  });

  test('빠르게 두 번 바뀌면 나중 곡만 남음', () async {
    nextGate = Completer<void>();
    final f1 = Bgm.play('hunt');
    await Future<void>.delayed(Duration.zero);
    nextGate = null;
    final f2 = Bgm.play('boss');
    await f2;
    outs.first.gate!.complete();
    await f1;
    await fade();
    expect(outs.where((o) => o.playing && !o.paused).map((o) => o.asset), ['audio/bgm_boss.m4a']);
  });

  test('설정 끄기 뒤 다시 켜기 → 지금 곡', () async {
    await Bgm.play('story');
    await fade();
    await Bgm.setPrefs(onNow: false, volNow: .5);
    expect(anyAudible(), isFalse);
    await Bgm.setPrefs(onNow: true, volNow: .5);
    await fade();
    expect(outs.where((o) => o.audible).map((o) => o.asset), ['audio/bgm_story.m4a']);
  });
}
