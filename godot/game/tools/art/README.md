# 그림 만드는 스크립트

게임 실행에는 필요 없고, 그림을 다시 만들 때만 써요. 내보낸 게임에는 들어가지 않아요.

- 준비: `pip install numpy opencv-python scipy cairocffi pillow ncnn`. 작업 폴더는 `tools/art/work/`(git 제외, `ART_WORK`로 바꿀 수 있음). `work/fonts/`에 로고 글꼴(Black Han Sans·Lilita One·ZCOOL QingKe HuangYou, 모두 SIL OFL), `work/esr/models/`에 Real-ESRGAN `realesrgan-x4plus-anime` ncnn 모델(BSD-3)을 받아 둬요.
- 모두 `work/` 안에서 실행해요: `cd tools/art/work && python3 ../bake.py`
- 원본 그림(키우기 전)은 git 가지 `backup/before-cataclysm-2026-12-27`에 있어요.

| 파일 | 하는 일 |
| --- | --- |
| `cut.py` → `up.py`·`upall.py` | 원본 시트를 다시 잘라 `raw/`에 → 크고 또렷하게 키워 `hi/`에 |
| `rigs.py` | 관절 자리표: 캐릭터마다 어깨·목·허리·무기 팔·다른 팔 위치 |
| `bake.py` → `install.py` | 그림을 몸통·무기 팔·다른 팔로 나누고 빈 곳을 메워 `assets/rig/*.png`와 `data/rigs.bin`을 만듦 |
| `props.py` | 나무·돌·건물·화톳불·상인 그림 정리 |
| `ground.py` | 바닥(풀·늪·사막·용암·눈·심연·흙길·돌길) |
| `flora.py` | 풀·꽃·돌멩이 |
| `icons.py`·`faces.py`·`logo.py` | 스킬·메뉴 아이콘, 얼굴 그림, 제목 로고 |
| `fxtex.py` | 빛·연기·베기 효과 그림 |

새 캐릭터를 넣을 때: `rigs.py`에 관절 자리를 적고 `bake.py <이름>` → `install.py`. 움직임 확인은 `tests/puppets.gd`.
