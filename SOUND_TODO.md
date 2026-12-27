# 음악 목록 (SOUND_TODO)

> **2026-12-27: 여섯 곡이 모두 들어갔어요.** 코드로 작곡한 곡이에요(`godot/game/tools/music/`). 마음에 안 드는 곡이 있으면 아래 방법으로 같은 이름의 파일만 바꿔 넣으면 돼요.

AI 음악 도구로 만들 6곡이에요. 파일을 `godot/game/assets/music/<이름>.ogg`로 넣고 Godot 편집기를 한 번 열면(불러오기)
게임이 알아서 써요. 없는 곡은 조용히 넘어가요. 곡이 바뀔 때는 1초 동안 겹쳐서 부드럽게 바뀌어요(`scripts/music.gd`).
설정에서 음악·효과음 음량을 따로 고를 수 있어요(0~100%, 20%씩).

## 공통

- **게임 분위기:** 숲 한가운데 마지막 모닥불을 지키는 아늑한 판타지. 무섭기보다 따뜻하고, 밤에는 손에 땀을 쥐는 정도.
- **악기 색:** 어쿠스틱 기타, 나무 피리(플루트·오카리나), 현악, 타악기(프레임 드럼·톰), 가끔 합창. 전자음·드럼머신은 쓰지 않아요.
- **형식:** Ogg Vorbis(.ogg), 44.1kHz 스테레오, 품질 q5 정도(곡마다 2MB 안쪽이면 웹판도 빨리 열려요).
- **소리 크기:** 여섯 곡의 평균 크기를 비슷하게(약 −16 LUFS). 효과음(칼소리·처치 소리)이 묻히지 않게 낮은 음역은 가볍게.
- **반복 곡:** 끝과 처음이 끊기지 않게 이어져야 해요. 끝에 페이드아웃·잔향 꼬리·박수 같은 마무리 없이, 마지막 마디가 첫 마디로 바로 돌아가게.
  도구가 끝을 닫아 버리면 같은 조·같은 빠르기로 한 번 더 만들어 이어 붙이거나, 잘라서 박자에 맞춰 이어요.
- **가사:** 없음(허밍·"아~" 합창은 괜찮아요).
- **출처:** 만든 도구 이름·버전과 상업 이용 조건을 `terms.html`·`STEAM.md`에 적어요.

## 곡별

| 파일 | 언제 나오나 | 분위기 | 빠르기 | 조 | 길이 | 반복 |
|---|---|---|---|---|---|---|
| `title.ogg` | 타이틀 화면, 메뉴 | 고요한 밤, 모닥불 앞에 앉은 느낌. 따뜻하지만 살짝 쓸쓸하고, "다시 떠나 볼까" 하는 기대 | 느림, 70~80 BPM | D장조(가끔 b단조로 기댐) | 1분 30초~2분 | 반복 |
| `day.ogg` | 낮(준비 시간): 장사·건설·마을 산책 | 밝고 느긋함. 장터의 활기, 가벼운 발걸음. 너무 들뜨지 않게, 오래 들어도 질리지 않게 | 보통, 96~108 BPM | G장조 | 2분 | 반복 |
| `night.ogg` | 밤(전투), 보스가 없을 때 | 긴장감, 몰려오는 무리를 막아 내는 박진감. 북이 계속 몰아치되 시끄럽지 않게(효과음이 잘 들리게), 중간에 잠깐 숨 고르는 부분 | 빠름, 132~140 BPM | e단조 | 2분 | 반복 |
| `boss.ogg` | 밤에 보스·깨어난 보스가 있을 때, 숲의 군주 가까이 | 무겁고 웅장함. 낮은 금관과 합창, 큰 북. 위협적이지만 "이길 수 있다"는 용기 | 빠름, 140~150 BPM (반박자 느낌의 묵직한 리듬) | c단조 | 1분 30초~2분 | 반복 |
| `victory.ogg` | 100라운드를 깼을 때, 무한 모드를 끝낼 때 | 벅차고 밝음. 지켜 낸 모닥불, 해 뜨는 아침. 큰 화음으로 마무리 | 보통, 100~110 BPM | D장조 | 20~30초 | 한 번(끝에 자연스러운 마무리와 잔향 OK) |
| `defeat.ogg` | 화톳불이 꺼졌을 때(게임 오버) | 느리고 조용함. 꺼진 불의 아쉬움, 그래도 "한 번 더" 하고 싶은 여운. 너무 슬프지 않게 | 느림, 60~70 BPM | a단조 → 마지막 화음은 A장조 | 12~20초 | 한 번(끝에 잔향 OK) |

## AI 도구에 넣을 말 (예시, 영어가 잘 통해요)

- **title:** `cozy fantasy campfire night, acoustic guitar and soft flute, warm and slightly melancholic, 75 bpm, D major, instrumental, seamless loop, no ending`
- **day:** `cheerful fantasy village market, acoustic guitar, ocarina, light hand percussion, relaxed and bright, 100 bpm, G major, instrumental, seamless loop, no ending`
- **night:** `tense fantasy battle at night defending a campfire, driving frame drums and toms, staccato strings, flute melody, 136 bpm, E minor, instrumental, not too loud, seamless loop, no ending`
- **boss:** `epic dark fantasy boss battle, low brass, choir, big taiko drums, heavy half-time groove, heroic, 145 bpm, C minor, instrumental, seamless loop, no ending`
- **victory:** `triumphant fantasy victory fanfare at sunrise, strings and horns, warm full chords, 105 bpm, D major, instrumental, 25 seconds, clear ending`
- **defeat:** `gentle sad fantasy game over, solo acoustic guitar and soft strings, quiet, hopeful last chord, 65 bpm, A minor to A major, instrumental, 15 seconds, clear ending`

## 넣은 뒤 확인

1. `godot/game/assets/music/`에 6개 파일을 넣고 Godot 편집기를 열어 불러오기(.import 파일이 생겨요).
2. 게임에서 타이틀 → 낮 → 밤 → 보스 → 게임 오버 순서로 바뀌는지 듣기(`--music-test`로 어떤 곡이 골라지는지 확인할 수 있어요).
3. 반복 곡은 끝에서 처음으로 넘어갈 때 툭 끊기는지 들어 보기.
4. `terms.html`·`STEAM.md`에 출처 적기 → godot-web 내보내기.
