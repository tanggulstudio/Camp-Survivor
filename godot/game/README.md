# Camp Survivor: Defense — Godot 4 (4.7.2)

웹 디펜스판(`/defense/`)을 Godot으로 옮기는 프로젝트예요. 규칙과 숫자는 웹판이 기준이에요. 계획은 `../PORT_PLAN.md`.

- 실행: Godot 4.7.2에서 이 폴더(`godot/game`)를 열고 F5
- 조작: 이동 WASD·방향키·패드 · 스킬 R T C V (패드 X·Y·LB·R3) · B 건설 (Q/E 탭, 1–9 건물, 마우스 클릭이나 Enter로 앞 칸, 패드 ↓ 열기·←→ 고르기·A 짓기, 폰은 건설 버튼 후 땅을 탭) · F·Space 상점 (패드 A) · X 폭탄 (패드 B) · I 가방 · K 직업 창 · N 밤 부르기 (패드 ↑) · = 밤 2배속 · 아침 강화 1 2 3 · Esc 창 닫기
- 설정: 오른쪽 '설정' 버튼, 또는 M 소리 · O 고급 그래픽(빛 번짐·색감·비네트) · U 화면 흔들림·히트스톱 · F2 언어(한→영→중) · F11·Alt+Enter 전체 화면(PC). 처음 켤 때 언어는 시스템(웹은 브라우저) 언어로 골라요(한국어·중국어, 나머지는 영어)
- 저장: 모든 파일은 `autoload/store.gd`(Store)가 맡아요. PC `%APPDATA%\CampSurvivorDefense\`: `settings.cfg`(설정), `mp_char.cfg`(함께하기 캐릭터), `meta.cfg`(불씨·증강 도감·시작 증강·불씨 제단·도전 규칙 해금, `autoload/meta.gd`), `run.cfg`(진행 중인 판, 아침마다, `scripts/run_save.gd`). 설정 창 "내 데이터 삭제"(두 번 눌러 확인)가 전부 지워요(Steam 클라우드 사본도)
- 함께하기(J, PC판. 안드로이드도 같은 네트워크에서 열리지만 실기기 미시험): 이름을 쓰고 동의 체크 → "방 열기", 친구는 호스트 주소를 넣고 "참가" (같은 네트워크, 포트 24680, 최대 4명). Steam으로 켜면 "Steam 친구와 방 열기"와 초대 버튼이 생겨요(STEAM.md). 참가자의 캐릭터(직업·전직·레벨·금화·장비·강화 카드…)는 그 기기에 저장돼서(`scripts/hero_save.gd`) 다음에 참가하면 이어져요. 낮에 들어오면 그날 밤부터, 밤에 들어오면 다음 라운드부터 인원수만큼 방향이 늘어요. 숲의 고정 보스는 가장 가까운 사람을 내려찍고 참가자에게도 피해·경고 원이 보여요. 밤에는 모든 플레이어 주변이 밝아요
  - 창 3개 시험: 호스트 `-- --rounds=4 --host --name=Host --class=warrior --wait=2 --hold=45`, 친구 A `-- --rounds=3 --join=127.0.0.1 --name=A --slot=A --class=priest --hunt=2`, 40초 뒤 친구 B `-- --rounds=3 --join=127.0.0.1 --name=B --slot=B --class=archer`. 끝에 `[net]`·`[hero]` 줄로 방향 수·보스 내려찍기·다른 플레이어 빛·저장/복원을 확인
  - `--wait=N` 호스트가 N명이 될 때까지 첫 밤을 미룸 · `--hold=S` 낮을 S초 유지 · `--slot=이름` 한 PC에서 창마다 다른 캐릭터 파일
- 관리 탭: 옮기기(건물을 누른 뒤 놓을 칸, 무료) · 수리(잃은 비율 × 반값) · 업그레이드 · 진화(나무 벽→돌 벽→철벽, 모닥불→치유의 화로, 레벨 유지) · 철거. 마우스·탭은 첫 번째에 내용을 보여 주고 두 번째에 실행해요
- 효과음: `python tools/make_sfx.py`가 웹판 `combat.js`의 합성식을 `assets/sfx/*.wav`로 다시 만들어요
- 타이틀(웹 `#ovStart`와 같음, `scripts/title_screen.gd`): 새로 시작 → 난이도·도전 규칙(`diff_screen.gd`) → 직업 고르기, 이어하기(저장된 판이 있을 때, 그 판의 아침부터), 친구와 함께하기(보통 난이도로 직업을 고른 뒤 함께하기 창), 불씨 제단(`altar_screen.gd`), 증강 도감, 설정, 언어, 게임 종료(PC), 법적 문서 링크 5개(브라우저로 열림)
- 불씨 제단(웹 world.js MUP + gacha.js와 같음): 늘 적용(강인한 몸·날 선 손·빠른 깨달음·날쌘 발·행운의 별·두 번째 숨·긴 하루) / 새 게임 보너스(넉넉한 짐·두둑한 주머니·든든한 화톳불·끈질긴 불꽃·튼튼한 울타리·명사수 탑·폭탄 주머니·든든한 시작·탑의 단골·다시 뽑기·빠른 출발·시작 증강 칸) / 이름표 색·발밑 오라 색. 점검: `--altar-test`
- 목숨: 기본 3(+끈질긴 불꽃). 혼자 할 때 화톳불이 꺼지고 목숨이 남았으면 그날 아침으로 돌아가요(그 뒤 얻은 장비는 그대로). 아침마다 `run.cfg`에 저장, 판이 끝나면 지움
- 도전 규칙(웹 net.js MUTS): 100라운드를 한 번 끝까지 막으면 난이도 화면에서 열림. 유리 대포·몰려오는 밤·단단한 몬스터·짧은 낮, 규칙마다 경험치 +20%, 하나라도 켜면 불씨 ×1.5
  - 시험: `-- --meta-test --shotdir=<폴더>` (타이틀 → 제단 구입 → 잠긴/열린 도전 규칙 → 쉬움+규칙 2개로 새 판 → 새 게임 보너스·능력치 배율 확인 → 아침 저장 → 화톳불 꺼짐 → 목숨 -1로 그날 아침 복귀(새 장비 유지) → 이어하기 → 마지막 목숨에 게임 오버(불씨 ×1.5, 저장 삭제) → 타이틀). 그 PC의 `meta.cfg`·`run.cfg`를 덮어써요
- 불씨·증강 도감(웹 `defense/js/gacha.js`와 같음): 타이틀 "증강 도감" → 뽑기(1회 15·10회 135 불씨, 일반 60%·희귀 32%·전설 8%, 천장 10회/40회와 남은 횟수 표시, 카드가 한 장씩 뒤집힘·전설은 금빛과 소리) / 도감(등급 색 테두리, 안 연 카드는 ?, 레벨·조각·효과) / 시작 증강(희귀·전설, 기본 1칸, 불씨 제단에서 60·150 불씨로 2·3칸). 판 중 강화 3택1에는 해금된 카드만, 카드 효과는 도감 레벨마다 +15%. 불씨: 게임이 끝날 때 막은 라운드 수, 보스 +1·각성 보스 +2·숲의 고정 보스 +2, 처음 달성(첫 전직·첫 3차 전직·첫 히든 직업·장 첫 돌파) +5, 100라운드 +40, 함께하기 참가자는 라운드마다 +1. 게임 오버 화면에 이번 판 불씨와 뽑기 가능 횟수
  - 시험: `-- --gacha-test --shotdir=<폴더>` (불씨 5000으로 100회 뽑기 → 등급 수·천장, 20만 회 확률, 천장 강제, 시작 증강 저장→다시 읽기→새 판 적용, 불사조의 불씨, 게임 오버 줄, 화면 5장). 이 시험은 그 PC의 `meta.cfg`를 덮어써요
- 시험 키: F1 시험용 고블린 5마리
- 설정 시험: `-- --class=warrior --opts-test` (F2 세 번·F11·Alt+Enter를 진짜 키로 누르고 창 제목·창 모드·저장 내용을 출력), `-- --class=warrior --wipe-test --shotdir=<폴더>` (내 데이터 삭제를 두 번 눌러 남은 파일 수를 출력), `-- --class=warrior --steam-test` (Steam 로그인 상태에서 클라우드·업적·로비 확인)
- 내보내기 (`export_presets.cfg`):
  - Windows: `godot --headless --path godot/game --export-release "Windows" ../build/windows/CampSurvivorDefense.exe` → exe 하나(데이터 포함) + Steam DLL 2개. 아이콘·버전 정보는 exe 안에. `godot/build/`는 git에 넣지 않아요
  - 웹: `python tools/export_web.py` — 빌드 번호(`data/build.json`)를 1 올리고 `--export-release "Web" ../../godot-web/index.html`(Steam 폴더 제외)로 내보낸 뒤, `index.js?v=빌드`와 index.pck·index.wasm 주소에 `?v=빌드`를 붙여요(새로고침만 해도 최신판). 타이틀 아래에 `v0.8.0 · build N · 커밋`이 보여요
  - 안드로이드: `--export-debug "Android" ../build/android/CampSurvivorDefense.apk` — 가로 고정(뒤집기 허용), 몰입 모드, arm64, 적응형 아이콘, 패키지 `com.campsurvivor.defense`(임시). JDK 17·Android SDK가 필요해요(아래 "안드로이드 준비")
  - 아이콘: `python tools/make_icon.py` (데스크톱판 `desktop/icon.png`에서 .png·.ico·적응형 아이콘을 만듦)
- 폰 화면 시험: `-- --touch --ui-scale=1.3 --shot=<png>`를 `--resolution 1170x540`(긴 폰), `--resolution 1188x484 --fold=1088x906`(접힌 바깥 화면 → 펼침) 등으로
- 안드로이드 준비: JDK 17은 `%LOCALAPPDATA%\Android\jdk\`, SDK 도구는 `%LOCALAPPDATA%\Android\Sdk\cmdline-tools\latest\`에 받아 두었어요. `sdkmanager --sdk_root=%LOCALAPPDATA%\Android\Sdk --licenses`로 약관에 직접 동의한 뒤 `sdkmanager --sdk_root=... "platform-tools" "build-tools;35.0.1" "platforms;android-35"`, Godot 편집기 설정 → 내보내기 → Android에 Java SDK 경로를 넣어요
- 데이터: `data/`는 `../data/`의 복사본이에요. 웹판에서 다시 뽑으면 `cp ../data/*.json data/`로 맞춰요
- 직업 그림: `assets/cls/`는 웹판 `defense/img/cls/`의 복사본이에요
- 몬스터·영주·보스·도둑·토템(`assets/en/`), 마을 건물·화톳불(`assets/b/`), 상점 아이콘(`assets/i/`)은 웹판 `defense/img/en·b·i`의 복사본. 그리는 규칙과 움직임은 웹 `defense/js/sprites.js`와 같음(`scripts/sprite_art.gd`, `enemy.gd` `_draw_sprite`). 점검: `--zoo --shot=<png>`
- 글꼴: 새 글자를 넣었으면 `python tools/subset_fonts.py <NotoSansKR.ttf> <NotoSansSC.ttf>`로 다시 줄여요
- 점검: `godot --headless --path godot/game -s res://tests/smoke.gd` (맵 노이즈가 웹판과 같은지, 벽 충돌)
- 스크린샷: `godot --path godot/game -- --shot=out.png [--frames=150] [--lang=en] [--class=archer] [--pick] [--panel]`
- 자동 플레이: `godot --path godot/game -- --rounds=3 --shotdir=<폴더> [--class=engineer --tier=3 --lvl=20] [--econ] [--hunt=3] [--core-hp=5] [--s5=10] [--build] [--fx-test]`
  - `--host` / `--join=<주소>` / `--name=<이름>`: 자동 플레이를 함께하기로. 끝에 `[net]` 줄(참가자·받은 처치·스냅샷 수·강화)을 출력
  - `--fx-test`: 낮·밤이 바뀔 때마다 효과음·흔들림·히트스톱 횟수, 어둠, 켜진 빛 개수를 출력하고 설정 창을 찍어요
  - `--build`: 아침마다 길을 벽으로 막고 가시·모닥불·허수아비·자동 수리기·치유의 화로를 짓고, 진화·두 번 눌러 수리·옮기기도 해 보며 경로 길이와 벽 피해를 출력해요
  - `--s5=N`: 첫날 상점 6곳을 돌며 사고, 가방·폭탄을 써 본 뒤 도전의 탑을 N층까지 올라요
