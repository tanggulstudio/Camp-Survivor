# Camp Survivor: Defense — Godot 4 (4.7.2)

웹 디펜스판(`/defense/`)을 Godot으로 옮기는 프로젝트예요. 규칙과 숫자는 웹판이 기준이에요. 계획은 `../PORT_PLAN.md`.

- 실행: Godot 4.7.2에서 이 폴더(`godot/game`)를 열고 F5
- 조작: 이동 WASD·방향키·패드 · 스킬 R T C V (패드 X·Y·LB·R3) · F·Space 상점 (패드 A) · X 폭탄 (패드 B) · I 가방 · K 직업 창 · N 밤 부르기 (패드 ↑) · = 밤 2배속 · 아침 강화 1 2 3 · Esc 창 닫기
- 시험 키: F1 시험용 고블린 5마리, F2 언어 바꾸기(한/영/중)
- 데이터: `data/`는 `../data/`의 복사본이에요. 웹판에서 다시 뽑으면 `cp ../data/*.json data/`로 맞춰요
- 직업 그림: `assets/cls/`는 웹판 `defense/img/cls/`의 복사본이에요
- 글꼴: 새 글자를 넣었으면 `python tools/subset_fonts.py <NotoSansKR.ttf> <NotoSansSC.ttf>`로 다시 줄여요
- 점검: `godot --headless --path godot/game -s res://tests/smoke.gd` (맵 노이즈가 웹판과 같은지, 벽 충돌)
- 스크린샷: `godot --path godot/game -- --shot=out.png [--frames=150] [--lang=en] [--class=archer] [--pick] [--panel]`
- 자동 플레이: `godot --path godot/game -- --rounds=3 --shotdir=<폴더> [--class=engineer --tier=3 --lvl=20] [--econ] [--hunt=3] [--core-hp=5] [--s5=10]`
  - `--s5=N`: 첫날 상점 6곳을 돌며 사고, 가방·폭탄을 써 본 뒤 도전의 탑을 N층까지 올라요
