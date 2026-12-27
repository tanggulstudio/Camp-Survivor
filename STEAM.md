# 스팀 출시 준비 안내

게임 코드 쪽 준비는 끝나 있어요. 아래는 Steamworks 사이트에서 직접 해야 하는 일이에요.
(엔진을 바꿀 필요는 없어요. 지금 구조(HTML5 캔버스 + Electron)로 스팀 기능을 모두 연결할 수 있어요.)

## 1. 앱 등록과 App ID
1. partner.steamgames.com 에서 Steamworks 가입, Steam Direct 등록비(앱 하나당 100달러) 결제
2. 정식판 앱을 만들면 **App ID**(숫자)가 나와요
3. 앱 관리 화면에서 **체험판(Demo) 앱**을 따로 만들어요(추가 등록비 없음). 체험판도 자기 App ID를 받아요
4. 정식판 상점 주소(`https://store.steampowered.com/app/<App ID>/...`)를 Claude에게 알려 주면
   `js/rounds.js`의 `STORE_URL`(체험판의 "스팀에서 찜하기" 버튼)을 채워요

## 2. 빌드 올리기 (SteamPipe)
- GitHub Actions의 **Build Windows app** 실행 결과에서 받아요
  - 정식판: `CampSurvivor-Steam-build` 폴더 전체
  - 체험판: `CampSurvivor-Steam-demo` 폴더 전체
- Steamworks → SteamPipe → 빌드 업로드(웹 업로드 또는 steamcmd)로 각 앱의 depot에 올려요
- 실행 옵션(Launch Option): `CampSurvivor.exe` (정식판, 체험판 같음)
- 스팀 클라이언트에서 실행하면 App ID가 자동으로 전달돼서 업적·오버레이가 켜져요.
  스팀 밖에서 시험할 때는 exe 옆에 `steam_appid.txt`(App ID 숫자 한 줄)를 두면 돼요

## 3. 스팀 클라우드 (저장 동기화)
게임이 저장할 때마다 `%APPDATA%\Camp Survivor\saves\*.json`에도 파일로 남겨요.
앱 관리 → 클라우드에서:
- 바이트 할당량 10MB, 파일 수 100
- **Auto-Cloud** 루트 경로 추가: 루트 `WinAppDataRoaming`, 하위 폴더 `Camp Survivor/saves`, 패턴 `*.json`
- 체험판과 정식판은 같은 폴더를 써서, 체험판 진행이 정식판으로 이어져요

## 4. 업적
앱 관리 → 통계 및 업적 → 업적에 아래 API 이름 그대로 등록해요. 게임은 `ACH_` + 아이디(대문자)로 달성 신호를 보내요.
아이콘은 업적마다 달성/미달성 64×64 이미지 2장이 필요해요.

| API 이름 | 한국어 | English | 조건 |
|---|---|---|---|
| ACH_D3 | 첫 고비 | First Hurdle | Reach the morning of day 3 |
| ACH_D7 | 일주일 생존 | One Week Survived | Reach the morning of day 7 |
| ACH_D15 | 버티는 자 | Endurer | Reach the morning of day 15 |
| ACH_D30 | 불을 지키는 자 | Keeper of the Fire | Reach the morning of day 30 |
| ACH_D50 | 꺼지지 않는 화톳불 | Undying Bonfire | Reach the morning of day 50 |
| ACH_K100 | 사냥꾼 | Hunter | Defeat 100 monsters |
| ACH_K500 | 전사 | Warrior | Defeat 500 monsters |
| ACH_K2000 | 학살자 | Slayer | Defeat 2000 monsters |
| ACH_B_CHIEF | 검은 부적 | The Black Charm | Defeat the Goblin Chieftain |
| ACH_B_HYDRA | 늪의 주인 | Master of the Swamp | Defeat the hydra |
| ACH_B_GOLEM | 수정 파괴자 | Crystal Breaker | Defeat the Crystal Golem |
| ACH_B_FLAME | 불을 삼킨 자 | Fire Swallower | Defeat the Flame Lord |
| ACH_B_FROST | 얼음을 녹인 자 | Ice Melter | Defeat the Frost Queen |
| ACH_B_ABYSS | 심연 너머 | Beyond the Abyss | Defeat the hidden Lord of the Abyss |
| ACH_T10 | 탑 오르기 | Climbing the Tower | Clear floor 10 of the Tower of Trials |
| ACH_T25 | 구름 위로 | Above the Clouds | Clear floor 25 of the Tower of Trials |
| ACH_T50 | 정상의 주인 | Master of the Summit | Clear floor 50 of the Tower of Trials |
| ACH_PET1 | 첫 친구 | First Friend | Get your first pet |
| ACH_PETALL | 동물 박사 | Animal Expert | Collect all 6 pets |
| ACH_PET30 | 최고의 동료 | Best Companion | Raise a pet to Lv30 |
| ACH_VILL10 | 작은 마을 | Little Village | Gather 10 villagers |
| ACH_LV5 | 장인의 손 | Master Builder | Upgrade a building to Lv5 |
| ACH_PICKD | 다이아 곡괭이 | Diamond Pickaxe | Craft a diamond pickaxe |
| ACH_PICKM | 미스릴 곡괭이 | Mithril Pickaxe | Craft a mithril pickaxe |
| ACH_RELIC | 유물 수집가 | Relic Collector | Get a boss relic |
| ACH_UNIQ | 종결 장비 | Endgame Gear | Get a unique item |
| ACH_ENH10 | +10 강화 | +10 Enhancement | Enhance a piece of gear to +10 |
| ACH_BEACON4 | 봉화 지기 | Beacon Keeper | Light 4 beacons |
| ACH_BIOME6 | 세상 구경 | Wanderer | Visit all 6 new biomes |
| ACH_CHARM6 | 여섯 계절 | Six Seasons | Craft the Charm of Six Seasons |
| ACH_AWAK1 | 각성한 자 | Awakened | Defeat your first awakened boss |
| ACH_AWAK5 | 끝없는 밤의 주인 | Lord of Endless Night | Defeat 5 awakened bosses |
| ACH_D100 | 백 일의 불꽃 | Hundred-Day Flame | Reach the morning of day 100 |
| ACH_CDX25 | 수집가의 첫걸음 | First Collector | Fill 25% of the codex |
| ACH_CDX50 | 부지런한 기록가 | Diligent Recorder | Fill 50% of the codex |
| ACH_CDX75 | 숲의 백과사전 | Forest Encyclopedia | Fill 75% of the codex |
| ACH_CDX100 | 모든 것을 본 자 | Seen It All | Fill the whole codex |
| ACH_SUN8 | 긴 낮 | Long Day | Offer 8 sunstones at the Altar of the Sun |
## 4-1. 순위표 (오늘의 도전)

- 게임 안 연결부는 `godot/game/scripts/leaderboard.gd`(지금은 비어 있음, 내 기록만 표시).
- 날마다 순위표 이름 `daily_YYYY-MM-DD` (예: `daily_2026-12-04`), 정렬: 높은 점수 순, 표시: 숫자.
- 점수 = 버틴 라운드 × 100000 + 처치 수(최대 99999).
- 연결할 때: Steamworks에서 순위표를 "게임이 만들기"로 두고, `findOrCreateLeaderboard` → `uploadLeaderboardScore`.
  Google Play판은 Play Games Services 순위표 ID가 필요해요(날마다 바뀌는 이름 대신 "오늘의 도전" 하나 + 매일 초기화 설정).

## 5. 스팀 덱
- 컨트롤러 조작과 버튼 안내가 이미 있어요. 출시 전 "Steam Deck 호환성 검토"를 신청해요
- 앱 관리의 Steam 입력 설정에서 게임이 컨트롤러를 직접 지원한다고 표시해 두면 돼요

## 6. 친구와 함께하기 (Steam 로비)
Steam으로 실행하면 '친구와 함께하기'가 Steam 로비로 바뀌어요. 방 코드 대신:
- 방장: **방 만들기** → **👥 Steam 친구 초대** 버튼(Steam 오버레이 초대 창)
- 친구: 초대를 수락하거나, Steam 친구 목록에서 방장 이름 옆 **게임 참가**를 누르면 바로 들어와요
  (게임이 꺼져 있어도 Steam이 게임을 켜면서 그 방으로 들어가요)
- 방은 친구만 들어올 수 있고(FriendsOnly), 최대 4명이에요
- Steamworks 설정은 따로 필요 없어요. 시험하려면 서로 친구인 Steam 계정 2개와 PC 2대가 필요해요
- Steam 밖(웹판 등)에서는 예전처럼 방 코드(PeerJS)로 연결돼요


## AI 생성 콘텐츠 기록 (스팀 공개용)
- 디펜스판 직업 캐릭터 그림 17종×3단계(`defense/img/cls/`): ChatGPT 이미지 생성(OpenAI)으로 만들고, 잘라서 게임에 넣음 (2026-12-02). 그림자 추적자·금화 수집가 1~3차는 2026-12-03에 Google Gemini 이미지 생성으로 다시 만들어 바꿈(흰 배경을 지우고 잘라 넣음). Godot판도 같은 파일을 `godot/game/assets/cls/`로 복사해 씀.
- 디펜스판 몬스터·영주·보스, 마을 건물·화톳불, 아이템 아이콘, 효과 그림(`defense/img/en/`, `img/b/`, `img/i/`, `img/fx/`): ChatGPT 이미지 생성(OpenAI)으로 만들고, 잘라서 게임에 넣음 (2026-12-03).


## Godot판 (캠프 서바이버: 디펜스, `godot/game/`)
위 1–6은 Electron판 이야기예요. Godot판은 GodotSteam 4.24(Steamworks SDK 1.65, `godot/game/addons/godotsteam/`)로 같은 일을 해요. 구조는 다 만들어져 있고, 아래만 채우면 돼요.

### 앱 ID 바꾸기
- 지금은 Valve 공용 시험 앱 **480(Spacewar)** 으로 되어 있어요. App ID가 나오면 `godot/game/autoload/steam_link.gd`의 `const APP_ID := 480`을 바꿔요
- Steam 밖에서 시험할 때는 exe 옆에 `steam_appid.txt`(App ID 숫자 한 줄)를 두면 돼요. 출시 빌드에는 넣지 않아요
- Steam 없이 켜거나(`--no-steam`) Steam이 꺼져 있으면 업적·클라우드·로비 없이 그대로 돌아가요

### 빌드 올리기
- Godot에서 **Windows** 내보내기 → `godot/build/windows/`에 3개 파일이 생겨요. 이 폴더 통째로 depot에 올려요
  - `CampSurvivorDefense.exe` (게임 데이터가 안에 들어 있는 실행 파일 하나)
  - `libgodotsteam.windows.template_release.x86_64.dll`, `steam_api64.dll` (Steam 연동, exe 옆에 있어야 해요)
- 실행 옵션: `CampSurvivorDefense.exe`
- 명령줄로 내보내기: `godot --headless --path godot/game --export-release "Windows" ../build/windows/CampSurvivorDefense.exe`

### 클라우드
- 저장 칸 3개: 칸마다 `save/slot<번호>/meta.cfg`(불씨·도감·불씨 제단)와 `run.cfg`(이어하기). `settings.cfg`(어느 칸을 쓰는지 포함)와 `mp_char.cfg`는 칸과 상관없이 하나
- 게임이 Steam Remote Storage API로 직접 올리고 받아요(Auto-Cloud 설정 불필요). 클라우드 이름은 경로의 `/`를 `_`로 바꾼 것: `settings.cfg`, `mp_char.cfg`, `save_slot1_meta.cfg`, `save_slot1_run.cfg` … `save_slot3_run.cfg` (8개, `autoload/store.gd` `cloud_name`)
- 앱 관리 → 클라우드: 바이트 할당량 1MB, 파일 수 20이면 충분해요
- (연결만 준비, 아직 끄지 않음) API 대신 Auto-Cloud로 바꾸려면: 루트 `WinAppDataRoaming`, 하위 폴더 `CampSurvivorDefense`, 패턴 `*.cfg`, 하위 폴더 포함. 그때는 `store.gd`의 `cloud_write`·`cloud_read` 호출을 빼면 돼요
- 칸이 생기기 전 클라우드 사본(`meta.cfg`, `run.cfg`)은 새 PC에서 칸 1로 받아 와요
- 새 PC에 파일이 없으면 시작할 때 클라우드에서 받아 와요. "설정 → 내 데이터 삭제"는 클라우드 사본도 지워요

### 업적 (Godot판)
앱 관리 → 통계 및 업적 → 업적에 아래 API 이름 그대로 등록해요. 게임은 이 이름으로 달성 신호를 보내요(`godot/game/scripts/achievements.gd`).

| API 이름 | 한국어 | English | 中文 | 조건 |
|---|---|---|---|---|
| ACH_D3 | 첫 고비 | First Hurdle | 第一道坎 | 라운드 3 아침까지 버티기 |
| ACH_D7 | 일주일 생존 | One Week Survived | 生存一周 | 라운드 7 아침 |
| ACH_D15 | 버티는 자 | Endurer | 坚守者 | 라운드 15 아침 |
| ACH_D30 | 불을 지키는 자 | Keeper of the Fire | 守火人 | 라운드 30 아침 |
| ACH_D50 | 꺼지지 않는 화톳불 | Undying Bonfire | 不灭篝火 | 라운드 50 아침 |
| ACH_D100 | 백 일의 불꽃 | Hundred-Day Flame | 百日之焰 | 라운드 100 아침 |
| ACH_K100 | 사냥꾼 | Hunter | 猎人 | 몬스터 100마리 처치 |
| ACH_K500 | 전사 | Warrior | 战士 | 몬스터 500마리 처치 |
| ACH_K2000 | 학살자 | Slayer | 屠戮者 | 몬스터 2000마리 처치 |
| ACH_B_CHIEF | 검은 부적 | The Black Charm | 黑色护符 | 고블린 족장 처치 |
| ACH_LORD | 숲의 주인을 꺾다 | Lord Toppler | 击败森林之主 | 숲의 고정 보스 처치 |
| ACH_LORDALL | 숲의 평정 | Forest Pacified | 平定森林 | 고정 보스 4종 모두 처치 |
| ACH_T10 | 탑 오르기 | Climbing the Tower | 登塔 | 도전의 탑 10층 |
| ACH_T25 | 구름 위로 | Above the Clouds | 云端之上 | 도전의 탑 25층 |
| ACH_T50 | 정상의 주인 | Master of the Summit | 登顶之主 | 도전의 탑 50층 |
| ACH_PROMO2 | 첫 전직 | First Promotion | 首次转职 | 2차 전직 |
| ACH_PROMO3 | 마지막 전직 | Final Promotion | 最终转职 | 3차 전직 |
| ACH_COOP | 함께 지킨 밤 | Night Held Together | 共守之夜 | 함께하기로 라운드 1번 막기 |
| ACH_K5000 | 전설의 사냥꾼 | Legendary Hunter | 传奇猎人 | 몬스터 5000마리 처치 · 보상: 검은 이름표 |
| ACH_AWAK1 | 각성한 자 | Awakened | 觉醒者 | 각성한 보스 1마리 처치 |
| ACH_AWAK5 | 끝없는 밤의 주인 | Lord of Endless Night | 无尽之夜之主 | 각성한 보스 5마리 · 보상: 심연빛 오라(업적 전용) |
| ACH_HIDDEN | 숨은 길 | The Hidden Path | 隐秘之路 | 히든 직업으로 플레이 · 보상: 벚꽃빛 이름표 |
| ACH_RELIC1 | 유물 발견 | Relic Finder | 遗物发现者 | 유물 1개 |
| ACH_RELIC6 | 유물 수집가 | Relic Collector | 遗物收藏家 | 한 판에 유물 6개 · 보상: 불꽃빛 이름표(업적 전용) |
| ACH_MATES6 | 든든한 동료들 | Trusty Band | 可靠的伙伴 | 동료 6명 |
| ACH_TOWN5 | 캠프 대장 | Camp Chief | 营地首领 | 캠프 레벨 5 · 보상: 금빛 이름표 |
| ACH_RISKY | 위험을 즐기는 자 | Thrill Seeker | 冒险者 | 위험한 밤 버티기 · 보상: 노을빛 오라 |
| ACH_DUEL | 검객을 이긴 자 | Duelist | 决斗者 | 떠돌이 검객과의 결투 승리 |
| ACH_EVENT5 | 떠돌이의 친구 | Friend of Wanderers | 流浪者之友 | 한 판에 낮 이벤트 5번 |
| ACH_DAILY | 오늘의 도전자 | Daily Challenger | 每日挑战者 | 오늘의 도전 1번 |
| ACH_DAILY7 | 꾸준한 도전자 | Steady Challenger | 坚持的挑战者 | 오늘의 도전 7번 · 보상: 바다빛 이름표 |

모든 업적은 같은 이름의 **칭호**가 돼요(불씨 제단 → 업적과 칭호에서 골라 이름표 위에 표시). 색 보상: ACH_D30 붉은 이름표,
ACH_D50 눈꽃빛 오라, ACH_D100 태양빛 오라, ACH_LORDALL 은빛 이름표, ACH_T50 밤하늘빛 오라, ACH_PROMO3 별꽃빛 오라.
모두 31개.

아이콘은 업적마다 달성/미달성 64×64 2장이 필요해요.

### 친구와 함께하기 (Steam 로비)
- Steam으로 실행하면 함께하기(J) 창에 **Steam 친구와 방 열기**가 생겨요. 방을 열면 Steam 초대 창이 뜨고, 방 안에서는 **Steam 친구 초대** 버튼으로 다시 열 수 있어요
- 친구는 초대를 수락하거나 친구 목록의 **게임 참가**를 누르면 돼요. 게임이 꺼져 있으면 Steam이 `+connect_lobby`로 켜고, 직업을 고른 뒤 바로 그 방으로 들어가요
- 연결은 Steam 중계(SteamMultiplayerPeer)로 해서 IP를 주고받지 않아요. 같은 네트워크용 주소 방(ENet)도 그대로 있어요
- 아직 실제 Steam 계정 두 개로는 시험하지 못했어요(App ID·로그인 필요). 시험: Steam에 로그인한 PC에서 `godot --path godot/game -- --class=warrior --steam-test`(클라우드 왕복·업적 조회·로비 열기를 출력), 그다음 친구 계정 PC에서 초대 수락
- 디펜스판 밤 규칙 아이콘 7개(`defense/img/aff/`): Google Gemini 이미지 생성으로 만들고, 흰 배경을 지우고 잘라 넣음 (2026-12-04).
- 디펜스판 동료 그림 9장(`defense/img/mate/`, 전사·궁수·힐러 3단계): Google Gemini 이미지 생성으로 만들고, 흰 배경을 지우고 잘라 넣음 (2026-12-04).
- 디펜스판 강화 카드·HUD 아이콘 30개(`defense/img/aug/`)와 화톳불 5단계(`defense/img/core/`): Google Gemini 이미지 생성으로 만들고, 흰 배경을 지우고 잘라 넣음 (2026-12-04).
- Godot판 유물 아이콘 20개(`godot/game/assets/relic/`), 떠돌이 상인(`assets/npc/merchant.png`), 유성 돌(`assets/fx/meteor_rock.png`): Google Gemini 이미지 생성으로 만들고, 흰 배경을 지우고 잘라 넣음 (2026-12-04).
- Godot판 공격 효과 16개(`godot/game/assets/fx/attack/`: 베기 궤적·던지는 무기·투사체·타격 불꽃): Google Gemini 이미지 생성으로 만들고, 흰 배경을 지우고 잘라 넣음 (2026-12-04).
- Godot판 게임패드 버튼 그림 16개(`godot/game/assets/ui/pad/`: A·B·X·Y·LB·RB·LT·RT·스틱·D-패드·View·Menu): 직접 만든 스크립트 `godot/game/tools/make_pad_glyphs.py`(Pillow로 도형과 글자를 그림)로 만듦, 외부 그림 없음 (2026-12-04).
- Godot판 지역 그림 15장(`godot/game/assets/region/<지역>/ground·tree·rock.png`, 숲·늪·협곡·화산·설원·심연): Google Gemini 이미지 생성으로 만들고, 바닥은 가장자리를 잘라 이음새 없는 타일로 다듬고, 나무·돌은 흰 배경을 지워 넣음 (2026-12-04).
- Godot판 그림 키우기(직업·몬스터·동료 9장·마을 건물·화톳불·떠돌이 상인·지역 나무와 돌): 위의 원본 그림을 Real-ESRGAN(`realesrgan-x4plus-anime`, BSD-3)으로 크게 키우고 다듬음. 움직이도록 몸통·무기 팔·다른 팔로 나누고 빈 곳을 메운 그림이 `godot/game/assets/rig/`·`data/rigs.bin` (2026-12-27, `godot/game/tools/art/`).
- Godot판 바닥 무늬(`assets/ground/`), 풀·꽃·돌멩이(`assets/region/<지역>/f1–f4.png`), 스킬·메뉴 아이콘(`assets/ui/skill/`·`assets/ui/ic/`), 얼굴 그림(`assets/ui/face/`, 직업 그림에서 자름), 제목 로고(`assets/ui/logo_*.png`), 빛 효과(`assets/fx/light/`): 직접 만든 Python 스크립트(`godot/game/tools/art/`)로 그림, 외부 그림 없음. 로고 글꼴은 Black Han Sans·Lilita One·ZCOOL QingKe HuangYou(SIL OFL) (2026-12-27).
- Godot판 배경음악 6곡(`godot/game/assets/music/`): Claude가 쓴 코드(`godot/game/tools/music/compose.py`)로 작곡, 악기 소리는 MS Basic 사운드폰트(MuseScore, MIT — `tools/music/LICENSE_MS_Basic.txt`). AI 음악 생성 도구는 쓰지 않음 (2026-12-27).
