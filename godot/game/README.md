# Camp Survivor: Defense — Godot 4 (4.7.2)

웹 디펜스판(`/defense/`)을 Godot으로 옮기는 프로젝트예요. 규칙과 숫자는 웹판이 기준이에요. 계획은 `../PORT_PLAN.md`.

- 실행: Godot 4.7.2에서 이 폴더(`godot/game`)를 열고 F5
- 시험 키: F1 시험용 고블린 5마리, F2 언어 바꾸기(한/영/중)
- 데이터: `data/`는 `../data/`의 복사본이에요. 웹판에서 다시 뽑으면 `cp ../data/*.json data/`로 맞춰요
- 점검: `godot --headless --path godot/game -s res://tests/smoke.gd` (맵 노이즈가 웹판과 같은지, 벽 충돌)
- 스크린샷: `godot --path godot/game -- --shot=out.png [--frames=150] [--lang=en]`
