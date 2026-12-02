# Camp Survivor: Defense — Godot 4 (4.7.2)

웹 디펜스판(`/defense/`)을 Godot으로 옮기는 프로젝트예요. 규칙과 숫자는 웹판이 기준이에요. 계획은 `../PORT_PLAN.md`.

- 실행: Godot 4.7.2에서 이 폴더(`godot/game`)를 열고 F5
- 조작: 이동 WASD·방향키·패드 · 스킬 R T C V (패드 X·Y·LB·R3) · B 건설 (Q/E 탭, 1–9 건물, 마우스 클릭이나 Enter로 앞 칸, 패드 ↓ 열기·←→ 고르기·A 짓기, 폰은 건설 버튼 후 땅을 탭) · F·Space 상점 (패드 A) · X 폭탄 (패드 B) · I 가방 · K 직업 창 · N 밤 부르기 (패드 ↑) · = 밤 2배속 · 아침 강화 1 2 3 · Esc 창 닫기
- 설정: 오른쪽 '설정' 버튼, 또는 M 소리 · O 고급 그래픽(빛 번짐·색감·비네트) · U 화면 흔들림·히트스톱. `user://settings.cfg`에 저장되고, 설정 창의 "이 기기에 저장된 설정 지우기"(두 번 눌러 확인)로 지워요
- 함께하기(J, PC판만): 이름을 쓰고 동의 체크 → "방 열기", 친구는 호스트 PC 주소를 넣고 "참가" (같은 네트워크, 포트 24680, 최대 4명). 시험: `godot --path godot/game -- --class=warrior --host --name=호스트` 와 `godot --path godot/game -- --class=priest --join=127.0.0.1 --name=친구` 를 창 두 개로
- 관리 탭: 옮기기(건물을 누른 뒤 놓을 칸, 무료) · 수리(잃은 비율 × 반값) · 업그레이드 · 진화(나무 벽→돌 벽→철벽, 모닥불→치유의 화로, 레벨 유지) · 철거. 마우스·탭은 첫 번째에 내용을 보여 주고 두 번째에 실행해요
- 효과음: `python tools/make_sfx.py`가 웹판 `combat.js`의 합성식을 `assets/sfx/*.wav`로 다시 만들어요
- 시험 키: F1 시험용 고블린 5마리, F2 언어 바꾸기(한/영/중)
- 데이터: `data/`는 `../data/`의 복사본이에요. 웹판에서 다시 뽑으면 `cp ../data/*.json data/`로 맞춰요
- 직업 그림: `assets/cls/`는 웹판 `defense/img/cls/`의 복사본이에요
- 글꼴: 새 글자를 넣었으면 `python tools/subset_fonts.py <NotoSansKR.ttf> <NotoSansSC.ttf>`로 다시 줄여요
- 점검: `godot --headless --path godot/game -s res://tests/smoke.gd` (맵 노이즈가 웹판과 같은지, 벽 충돌)
- 스크린샷: `godot --path godot/game -- --shot=out.png [--frames=150] [--lang=en] [--class=archer] [--pick] [--panel]`
- 자동 플레이: `godot --path godot/game -- --rounds=3 --shotdir=<폴더> [--class=engineer --tier=3 --lvl=20] [--econ] [--hunt=3] [--core-hp=5] [--s5=10] [--build] [--fx-test]`
  - `--host` / `--join=<주소>` / `--name=<이름>`: 자동 플레이를 함께하기로. 끝에 `[net]` 줄(참가자·받은 처치·스냅샷 수·강화)을 출력
  - `--fx-test`: 낮·밤이 바뀔 때마다 효과음·흔들림·히트스톱 횟수, 어둠, 켜진 빛 개수를 출력하고 설정 창을 찍어요
  - `--build`: 아침마다 길을 벽으로 막고 가시·모닥불·허수아비·자동 수리기·치유의 화로를 짓고, 진화·두 번 눌러 수리·옮기기도 해 보며 경로 길이와 벽 피해를 출력해요
  - `--s5=N`: 첫날 상점 6곳을 돌며 사고, 가방·폭탄을 써 본 뒤 도전의 탑을 N층까지 올라요
