/// 보상형 광고 규칙 (0.0.12 다시 넣음 — claude/PLAN_광고_재도입.md · 대표님 2026-12-06)
///
/// - 이용자가 버튼을 눌렀을 때만 광고가 나옴. 화면 전환 광고·배너 없음. 결제 없음.
/// - 하루 횟수·보상은 광고가 있던 때(태그 ads-last, 2026-11-16) 값 그대로.
/// - 광고 없앨 때 올린 보상(방치 ×1.5, 출석·탑 이삭)은 그대로 두고, 광고 보상은 그 위에 더 줌.
/// - 웹 게임은 닫혀서 앱에만 있음 (웹과 비교하는 대조 시험 대상이 아님).
library;

import 'dart:math' as math;

import 'calc.dart';
import 'js.dart';

class AdDef {
  const AdDef(this.k, this.n, this.t);
  final String k, t;

  /// 하루 횟수
  final int n;
}

/// 광고 자리 (상점·원정 일지 자리는 기능이 없어져서 뺌)
const Map<String, AdDef> adDefs = {
  'retry': AdDef('retry', 5, '성주 다시 도전 · 공격력 +30%'),
  'spd': AdDef('spd', 4, '전투 속도 x3 · 30분'),
  'farm': AdDef('farm', 2, '자라는 작물 바로 키우기'),
  'offline': AdDef('offline', 2, '방치 보상 ×1.5'),
  'att': AdDef('att', 2, '출석 보상 2배'),
  'dun': AdDef('dun', 1, '던전 입장권 +1'),
  'bless': AdDef('bless', 1, '축복 한 번 더'),
};

/// 광고 보고 다시 도전: 그 성주전 동안 원정대 공격력 배수
const num retryAtkMul = 1.3;

/// 광고 보고 방치 보상: ×1.5 (기획 12-08 — 방치 ×1.5가 이미 들어간 값이라 2배는 너무 큼. 이삭 20으로 2배는 그대로)
const num adOfflineMul = 1.5;

/// 광고 보고 전투 속도 x3: 30분
const int adSpdMs = 30 * 60 * 1000;

extension AdCalc on GameCalc {
  /// 오늘 본 광고 횟수 (새 저장 칸 S.adDay = {d, 자리: 횟수}, 날짜가 바뀌면 새로)
  Map<String, dynamic> adDay() {
    final d = asMap(s.raw['adDay']);
    if (d == null || d['d'] != today()) {
      return s.raw['adDay'] = <String, dynamic>{'d': today()};
    }
    return d;
  }

  int adLeft(String k) => math.max(0, adDefs[k]!.n - orNum(adDay()[k], 0).toInt());

  void adCount(String k) {
    final d = adDay();
    d[k] = orNum(d[k], 0) + 1;
  }
}
