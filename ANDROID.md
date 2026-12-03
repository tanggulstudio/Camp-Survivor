# 안드로이드 출시 준비 (Godot판)

앱 이름 **캠프 서바이버** · 패키지 이름 **com.tanggulstudio.campsurvivor** · 가로·세로 모두(화면 회전 따라감) ·
최소 API 24(안드로이드 7) · 목표 API 36 · Play 업로드용 **AAB**, 내 폰 시험용 **APK**.
설정은 `godot/game/export_presets.cfg`의 "Android"(AAB)와 "Android APK (test)"(APK) 두 가지예요.

> 목표 API: Google Play는 매년 8월쯤 "새 앱은 API N 이상"을 올려요. 올리기 전에 Play Console 안내
> (정책 → 목표 API 수준)에서 지금 요구 수준을 확인하고, 더 높으면 두 설정의 `gradle_build/target_sdk`를 바꿔 주세요.

## 1. PC에 설치할 것 (차례대로)

1. **JDK 17**
   - https://adoptium.net 에서 "Temurin 17 (LTS)" Windows x64 `.msi`를 받아 설치해요.
   - 설치 중 "Set JAVA_HOME"을 켜 두면 편해요.
   - 확인: 명령창에서 `java -version` → `17.x`가 나오면 돼요.
2. **Android SDK** (가장 쉬운 길: Android Studio)
   - https://developer.android.com/studio 에서 Android Studio를 설치하고 처음 실행 마법사를 끝까지 진행해요.
   - More Actions → SDK Manager에서 다음을 설치해요.
     - **SDK Platforms**: Android 16 (API 36)
     - **SDK Tools**: Android SDK Build-Tools 36, Android SDK Platform-Tools, Android SDK Command-line Tools (latest), CMake, NDK (Side by side)
   - SDK 경로는 보통 `C:\Users\<이름>\AppData\Local\Android\Sdk`예요.
3. **Godot 내보내기 템플릿 4.7.2**
   - Godot 에디터 → 편집기 → 내보내기 템플릿 관리 → "다운로드 및 설치".
4. **Godot 에디터 설정**
   - 편집기 → 에디터 설정 → 내보내기 → Android
     - Java SDK 경로: JDK 17 폴더(예: `C:\Program Files\Eclipse Adoptium\jdk-17...`)
     - Android SDK 경로: 위의 `...\Android\Sdk`
5. **안드로이드 빌드 템플릿 설치** (AAB에 필요)
   - 프로젝트 → 안드로이드 빌드 템플릿 설치. `godot/game/android/` 폴더가 생겨요(.gitignore에 들어 있어 git에는 안 올라가요).

## 2. 서명 키(keystore) 만들기

Play에 올리는 앱은 **업로드 키**로 서명해요. 한 번 만들고 평생 같은 키를 써요. **잃어버리면 업데이트를 못 올리니 꼭 백업하세요.**

```
keytool -genkeypair -v -keystore C:\Keys\campsurvivor-upload.keystore -alias campsurvivor -keyalg RSA -keysize 2048 -validity 10000
```

- `keytool`은 JDK 17에 들어 있어요(`C:\Program Files\Eclipse Adoptium\jdk-17...\bin\keytool.exe`).
- 비밀번호와 이름(CN) 등을 물어보면 입력해요. 비밀번호는 비밀번호 관리자에 적어 두세요.
- **키 파일은 프로젝트 폴더 밖**(예: `C:\Keys\`)에 두세요. 혹시 폴더 안에 두더라도 `.gitignore`가 `*.keystore`, `*.jks`, `export_credentials.cfg`를 막아요.
- Godot: 프로젝트 → 내보내기 → "Android" → Keystore → Release에 키 파일 경로, 사용자(alias) `campsurvivor`, 비밀번호를 넣어요.
  Godot는 이 값을 `.godot/export_credentials.cfg`에 저장하고, `.godot/`는 git에 올라가지 않아요.
- Play Console에서는 "Play 앱 서명"을 쓰세요(기본값). 앱 배포용 키는 Google이 보관하고, 우리는 업로드 키만 가져요.

시험용 APK는 Godot가 자동으로 만드는 **디버그 키**로 서명돼서 따로 키가 필요 없어요.

## 3. 내 폰(갤럭시 Z 폴드8)에 시험 APK 설치

1. 폰: 설정 → 휴대전화 정보 → 소프트웨어 정보 → **빌드번호를 7번** 눌러 개발자 모드를 켜요.
2. 설정 → 개발자 옵션 → **USB 디버깅** 켜기. USB로 PC에 연결하고 폰에 뜨는 "USB 디버깅 허용"을 눌러요.
3. PC에서 시험 APK 만들기 (`godot/game` 폴더에서):
   ```
   godot --headless --path . --export-debug "Android APK (test)" ../build/android/CampSurvivor-test.apk
   ```
   (Godot 에디터에서: 프로젝트 → 내보내기 → "Android APK (test)" → "디버그로 내보내기"도 같아요.)
4. 설치:
   ```
   adb install -r ..\build\android\CampSurvivor-test.apk
   ```
   `adb`는 `...\Android\Sdk\platform-tools\adb.exe`예요. 또는 Godot 에디터 오른쪽 위의 안드로이드 아이콘(원클릭 배포)을 눌러도 돼요.
5. 케이블 없이: APK 파일을 폰으로 옮겨(카카오톡 나에게 보내기, 구글 드라이브 등) 파일을 눌러 설치해요.
   "출처를 알 수 없는 앱 설치"를 그 앱에 한 번 허용해야 해요.

폴드에서 꼭 볼 것: 접은 화면(세로) → 펼친 화면(거의 정사각형) → 가로로 돌리기. 버튼·조이스틱·라운드 칸이 화면 안에 있고 겹치지 않는지 봐 주세요.

## 4. Play에 올릴 AAB 만들기

```
godot --headless --path . --export-release "Android" ../build/android/CampSurvivor.aab
```

- 올릴 때마다 `version/code`(1, 2, 3 …)를 하나씩 올리고, `version/name`도 맞춰 주세요(두 설정 모두).
- Play Console → 앱 만들기 → 내부 테스트 트랙에 AAB 올리기 → 테스터 이메일 추가 순서가 가장 빨라요.

## 5. Play Console에 쓸 것

- 개인정보처리방침 URL: `https://tanggulstudio.github.io/Camp-Survivor/privacy.html` (2-1항이 안드로이드 앱 내용이에요. 실제 주소가 다르면 그 주소로)
- 데이터 보안: 수집하는 데이터 없음 · 공유하는 데이터 없음 · 광고 없음.
- 권한: 없음(인터넷 권한도 껐어요. 함께하기와 Steam은 안드로이드 앱에서 숨겨져요).
- 콘텐츠 등급 설문: 판타지 전투(피 없음), 채팅·사용자 간 소통 없음, 도박 요소 없음(불씨 뽑기는 게임 안 재화로만, 실제 돈 결제 없음).

## 6. 안드로이드에서 숨기는 것

- 함께하기(타이틀·게임 안 버튼), 법률 문서 링크 줄(타이틀 아래), Steam 연동, 게임 종료 버튼, 전체 화면 설정.
- PC 키보드 안내 문구 대신 터치 안내만 보여요(첫날만).
