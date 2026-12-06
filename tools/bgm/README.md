# 배경음 원본 (Claude 직접 작곡, 2026-12-06 대표님 확정)

각 `*.py`가 악보(MIDI)를 만들고, FluidR3_GM 사운드폰트(MIT)로 소리를 냅니다. 저작권 문제 없음.

```
pip install mido
python3 hunt.py                      # hunt.mid
fluidsynth -ni -g 0.7 -r 44100 -F hunt.wav FluidR3_GM.sf2 hunt.mid
ffmpeg -i hunt.wav -t <반복 길이> -af loudnorm=I=-18:TP=-1.5 -c:a aac -b:a 128k bgm_hunt.m4a
```

| 파일 | 쓰는 곳 | 길이(반복 길이) | 음량 |
|---|---|---|---|
| bgm_village | 마을 | 71.4초 (끝맺음 화음 포함) | -18 LUFS |
| bgm_hunt | 평소 사냥 | 55.652초 | -18 |
| bgm_boss | 성주전 | 50.526초 | -17 |
| bgm_final | 왕도·발타사르 | 66.207초 | -17 |
| bgm_event | 눈꽃제·신년축제 | 64.000초 | -18 |
| bgm_story | 이야기·엔딩 (마을 멜로디를 느리게) | 80.000초 | -19 |

`assets/bgm/`에 `.m4a`(AAC 128k, 아이폰·웹 모두 재생)와 `.ogg`(Vorbis)가 함께 있습니다.
