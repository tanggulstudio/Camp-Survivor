# 배경음악 만들기

`compose.py`가 여섯 곡(제목·낮·밤·보스·승리·패배)을 악보로 적어 두고, MS Basic 사운드폰트로 연주해 `.ogg`로 만들어요. 결과는 `assets/music/`에 넣어요.

- 필요: `MS Basic.sf3`(MuseScore, MIT — `LICENSE_MS_Basic.txt`)를 `msbasic.sf3`으로, [TinySoundFont](https://github.com/schellingb/TinySoundFont)의 `tsf.h`·`stb_vorbis.c`(MIT / 공개), ffmpeg, numpy
- `gcc -O3 r.c -o r -lm && python3 compose.py title`
