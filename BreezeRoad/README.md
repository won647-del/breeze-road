# 바람길

킥보드를 타고 끝없이 이어지는 길을 달리는 감성 힐링 3D 게임입니다. (Godot 4.4 이상, 4.7 권장)

## 실행

1. 압축을 풉니다.
2. Godot에서 **가져오기**를 누르고 `project.godot`를 고릅니다.
3. 처음 열 때 모델과 소리를 불러오느라 잠깐 기다립니다.
4. **F5**로 실행합니다.

## 조작

| 동작 | PC | 폰 |
|---|---|---|
| 방향 | A · D 또는 ← · → | 화면을 좌우로 끌기 |
| 발 구르기 | Space | 구르기 버튼 또는 화면 톡 |
| 폴짝 (빠를 때는 발판 돌리기) | W 또는 ↑ | 폴짝 버튼 |
| 멈추기 | S 또는 ↓ | 없음 |
| 벨 (고양이에게 인사) | E | 벨 버튼 |
| 시점 바꾸기 | C | 눈 버튼 |
| 사진 | P | 카메라 버튼 |
| 메뉴 | Esc | 메뉴 버튼 |
| 전체 화면 | F11 | 없음 |

## EXE · APK 만들기

**프로젝트 → 내보내기**에 Windows Desktop과 Android 설정이 들어 있습니다.
Windows Desktop을 고르고 **프로젝트 내보내기**를 누르면 `BreezeRoad.exe`가 만들어집니다.
Android는 에디터 설정에 Android SDK 경로가 있어야 합니다.

## 깃으로 배포하기

파일을 올릴 때마다 GitHub이 웹 주소, EXE, APK를 새로 만듭니다.

1. github.com 왼쪽 위 **+ → New repository**. 이름은 `breeze-road`, **Public**, **Add README** 켜기.
2. 저장소의 **Settings → Pages → Source**를 **GitHub Actions**로 바꿉니다.
3. **Code → Add file → Upload files**에 이 폴더 **안의 내용물 전부**를 끌어다 놓고 **Commit changes**를 누릅니다.
4. **Actions** 탭에 초록 체크가 뜨면 `https://내아이디.github.io/breeze-road/`에서 플레이됩니다. EXE와 APK는 **Releases**에 있습니다.

APK는 직접 설치해서 노는 용도입니다. 구글 플레이에 올리려면 본인만 가진 서명 키로 AAB를 따로 만들어야 합니다.

## 폴더

- `models/` 3D 모델(.glb). 같은 메시 이름을 지키면 Blender에서 고쳐 바꿔 넣을 수 있습니다.
- `scripts/` 길 생성(`road`, `chunk_data`, `world`), 주행(`player`), 하늘과 날씨(`sky`), 화면(`ui`), 소리(`sfx`), 저장(`game`)
- `shaders/` 나뭇잎, 바다, 하늘, 캐릭터 재질
- `audio/` 음악과 효과음
- `fonts/` 나눔글꼴 (라이선스: `LICENSE_Nanum.txt`)

## 자주 바꾸는 값

- 풍경 이름, 색, 순서: `scripts/road.gd`의 `REGIONS`
- 풍경 하나의 길이: `scripts/road.gd`의 `REGION_LEN`
- 속도: `scripts/player.gd`의 `CRUISE`, `TOP`
- 하루의 길이: `scripts/sky.gd`의 `HOURS_PER_SEC`
