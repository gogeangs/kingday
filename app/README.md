# 왕이 되는 그날까지 — 네이티브 앱 (Flutter + Flame)

「왕이 되는 그날까지」 안드로이드·iOS 앱 — **게임의 원본**입니다.
웹 게임은 2026-12 문을 닫았습니다(마지막 웹 코드는 git 기록 `5c3f50c` 등에만 있음). 처음에는 웹 버전을 옮겨 만들었기 때문에
코드 주석에 「웹 ○○ 와 같은」 같은 말이 남아 있고, 데이터 표 이름도 `w` 로 시작합니다. 지금은 앱 코드가 기준입니다.
그림(`../assets/`), 서버(Supabase), 저장 데이터 구조(`S`)는 웹 때와 같은 모양 그대로 씁니다(옛 웹 저장도 읽힘).
진행 순서는 `docs/HANDOFF_NATIVE.md` 5-C를 따릅니다.

| 항목 | 값 |
|---|---|
| 패키지명 | `kr.co.project30s.kingday` (안드로이드·iOS 공통, 스토어 등록 후 변경 불가) |
| 상태 | 9단계 코드 준비 완료 — 효과음·진동 켜짐, 광고는 시험용 ID, 결제·로그인은 스토어·클라이언트 ID 대기 (`docs/RELEASE_NATIVE.md`) |

## APK 받는 법 (설치 없이)

1. `app/` 이나 `assets/` 를 바꿔 GitHub에 올리면 **GitHub Actions 「app-build」** 가 자동으로 APK를 만듭니다(약 10분).
2. 저장소 → Actions → app-build → 최근 실행 → 맨 아래 **Artifacts 「kingday-apk」** 내려받기 → 압축 풀기.
3. 폰으로 `app-release.apk` 를 옮겨 설치(처음엔 「출처를 알 수 없는 앱 설치 허용」 필요).

> 지금 APK는 시험용 서명입니다. 스토어에 올릴 정식 서명 키는 출시 단계에서 따로 만듭니다.

## 내 PC에서 빌드하기 (Windows 기준)

1. **Flutter SDK**: https://docs.flutter.dev/get-started/install/windows 에서 안내대로 설치(압축 풀고 `flutter\bin` 을 PATH에 추가).
2. **Android Studio** 설치 → 처음 실행 시 Android SDK 자동 설치 → SDK Manager에서 「Android SDK Command-line Tools」 체크.
3. 명령 프롬프트에서 `flutter doctor --android-licenses` (모두 y), `flutter doctor` 로 확인.
4. 저장소 폴더에서:
   ```
   python tools/sync_app_assets.py
   cd app
   flutter pub get
   flutter run            (폰을 USB로 연결하고 개발자 옵션 → USB 디버깅 켜기)
   flutter build apk      (APK 파일만 만들기)
   ```
5. iOS 빌드는 맥(Xcode)이 필요합니다. 맥이 없으면 출시 단계에서 Codemagic 클라우드 빌드를 씁니다.

## 폴더

```
app/
  lib/               앱 코드 (Dart)
    main.dart        시작점
    core/            데이터·공식·저장 구조 (화면과 무관, 데이터 표 원본 game_data.dart)
    battle/          전투 계산(sim.dart, 웹 step 그대로)과 Flame 그리기(battle_game.dart)
    game/            진행 담당(controller.dart): 저장·전투·탭·알림·창 대기열
    ui/              공통 부품: 색·글꼴(theme), 상자·버튼·대사·금테 창(widgets), 그림 효과(fx)
    screens/         화면: 전체 틀(shell), 전투 위 표시(stage_overlay), 탭 화면(pages)
  tool/              보조 도구 (아이콘·시작 화면 그림 · fixture_set.dart 정답 값 고치기)
  assets/game/       ← 그림 복사본 (git 제외, tools/sync_app_assets.py 로 생성)
  android/ ios/      플랫폼 뼈대 (첫 빌드 때 GitHub Actions 가 자동 생성·커밋)
```

## 원본 데이터 · 시험 정답 값 (2026-12 웹 코드 정리)

- `lib/core/game_data.dart` — **데이터 표 원본**(지역·동료·건물·스킬·대사·확률). 직접 고칩니다. (예전 이름 `web_data.g.dart`, 웹에서 자동으로 옮기던 파일)
- `lib/core/calc.dart` — 게임 공식(능력치·밸런스·비용·방치 보상·상자·카드·은퇴). 옮겨 올 때의 웹 함수 이름이 주석에 남아 있습니다.
- `lib/core/state.dart` — 저장 데이터. 웹 `S` 와 **같은 JSON** (옛 웹 기록을 그대로 불러옴).
- `lib/core/save_code.dart` — 「저장 코드」(JSON → base64). 옛 웹이 만든 코드도 붙여 넣을 수 있음 (`test/parity_test.dart` 가 웹이 만든 코드 3개로 확인).
- `lib/core/server.dart` — 서버(Supabase) 연결. SDK 없이 REST 로 직접 부름. **공개용 키만** 들어 있음(비밀 키·DB 비밀번호는 넣지 않음).
- `lib/game/online.dart` — 계정·닉네임·랭킹 제출·고블린 주간·우편·클라우드 저장.
- `test/online_test.dart` — 가짜 서버로 시즌 결과→우편함→닉네임→랭킹→프로필 흐름과 보내는 요청 모양을 확인 (진짜 서버엔 접속 안 함).
- `test/robustness_test.dart` — QA 예외 상황: 깨진 저장·시계 되돌림·오래 꺼 둠·10분 자동 플레이. 결과 보고서는 `docs/QA_NATIVE.md`.
- `qa/screens_test.dart` — QA 화면 캡처(브랜치 이름에 qa 가 있을 때만, 결과는 `qa-shots` 브랜치).
- `test/shell_layout_test.dart` — 화면 틀을 폰 폭 4종(320·360·390·430)에서 새 게임·후반 기록으로 그려 넘침이 없는지 확인.

### 정답 값 (회귀 시험) — `test/fixtures/`

웹이 있던 때 웹 코드를 Node 로 그대로 돌려 뽑은 정답 값입니다. **2026-12 웹을 닫으며 그때 값으로 고정**했고, 이제는
「게임이 예전과 똑같이 도는지」 지키는 회귀 시험으로 씁니다. 뽑던 도구(`tools/parity/*.js`)는 지웠습니다.

| 정답 값 | 시험 | 무엇을 지키나 |
|---|---|---|
| `web_parity.json` | `test/parity_test.dart` | 저장 불러오기·공식(새 게임·중반·후반·옛 저장)·저장 코드 |
| `action_parity.json` | `test/actions_parity_test.dart` | 상자·10연속·단련·레벨업·별·편성·대장간을 같은 난수로 누른 뒤 저장 전체 |
| `battle_parity.json` | `test/battle_parity_test.dart` | 전투(보스·군단장·황금 고블린·스킬·전멸)를 1초마다 |
| `soak_parity.json` | `test/soak_parity_test.dart` | 같은 규칙으로 30~60분 자동 플레이한 저장 전체 |
| `mg_parity.json` | `test/minigame_parity_test.dart` | 선물 배달 점수 |
| `ny_parity.json` | `test/ny_parity_test.dart` | 신년축제 윷·복주머니·첫날·설날 |
| `bui_parity.json` · `pui_parity.json` | `test/bui_parity_test.dart` · `test/pui_parity_test.dart` | 전투 화면 성주 준비도 · 원정대 화면 추천 편성 |
| `challenge.json` | `test/challenge_test.dart` | 시련의 탑·요일 던전 |

**공식·데이터를 바꿀 때**
1. 일부러 바꾼 것이 **아니면** 정답 값을 건드리지 말고 코드를 고칩니다(게임이 예전과 달라졌다는 뜻).
2. 일부러 바꿨다면: `flutter test` 로 어떤 칸이 어떻게 달라졌는지 봅니다(실패 메시지에 「앱 값 ≠ 웹(정답) 값」이 나옴).
   달라진 칸이 **바꾸려던 것만**인지 확인합니다.
3. 그 칸만 정답 값을 고칩니다:
   ```
   cd app
   dart run tool/fixture_set.dart test/fixtures/pui_parity.json cases.mid.power 1234.5
   ```
   (길은 점으로 잇고 목록은 0부터 번호. 값은 JSON. 파일 모양은 그대로 둠)
4. 많은 칸이 한꺼번에 바뀌는 큰 공식 변경이라면, 그 시험을 앱 코드로 정답을 다시 쓰는 방식(예: 시험에 `--dart-define=UPDATE` 옵션)으로 바꾸는 것을 먼저 기획과 정합니다.
5. PR 설명에 「어떤 정답 값을 왜 바꿨는지」 적습니다.

### 확률 안내 페이지 (`../odds.html`)

앱의 「확률 안내」 버튼이 여는 페이지(법으로 정해진 확률 공개)입니다. **앱 데이터로 만들고, 시험이 같은지 확인합니다.**
- 확인: `flutter test test/odds_page_test.dart` (CI 「확률 안내 페이지 = 앱 확률」 단계)
- 성유물 상자 확률(`baseOdds`·`boxF`·`primalP`)·동료 카드 확률(`wCardFix`·`wCardW`·등급)·신년축제 복주머니·윷을 바꾸면 이 시험이 실패합니다 → 다시 만들어 같이 커밋:
  ```
  cd app
  flutter test test/odds_page_test.dart --dart-define=WRITE_ODDS=true
  ```
- 페이지 문구를 바꿀 때는 `test/odds_page_test.dart` 안의 글을 고친 뒤 위 명령으로 다시 만듭니다(odds.html 을 손으로만 고치면 시험이 실패).

## 규칙

- 그림 원본은 맨 위 `assets/` 하나뿐. 앱 쪽에 그림을 따로 넣지 않습니다.
- 앱에서 쓰는 그림 폴더가 늘어나면 `pubspec.yaml` 의 `assets:` 에 추가합니다.
- 밸런스 공식·숫자의 원본은 앱(`lib/core/game_data.dart`·`calc.dart`)입니다. 바꾸면 위 「정답 값」 순서를 따릅니다.
