# Passport Arcade (패스포트 아케이드)

여행 중 비행기 모드·지하철·공항 대기 시간에도 **100% 오프라인**으로 즐길 수 있는 모듈형 여행 미니게임 허브 앱입니다.

## 주요 특징

- **100% 오프라인 동작**: 네트워크 권한 없이 비행기 모드에서도 즉시 플레이 가능 (내장 WAV 효과음 + 로컬 기록/스탬프/자동 저장)
- **모듈형 미니게임 라이브러리 아키텍처 (`Hub SDK`)**: `MiniGameModule` 인터페이스로 새로운 게임을 플러그인처럼 계속 추가 가능
- **여권 스탬프(업적) 시스템**: 각 게임이 선언한 여행지 스탬프(ICN, NRT, CDG, SIN, JFK 등)가 자동으로 허브 여권 탭에 연동
- **다국어 즉시 전환 (한국어 · English · Tagalog)**: 오프라인에서도 상단 언어 버튼(`KR`/`EN`/`TL`) 또는 설정 메뉴에서 즉시 언어 변경 및 영구 저장
- **한 손 세로 플레이 최적화**: 다크 캐빈 UI + 안드로이드 햅틱 피드백 지원

## 탑재된 미니게임 라이브러리 (v1.8.0 · 총 14종)

| Gate | 게임명 | 장르 | 핵심 플레이 |
| :--- | :--- | :--- | :--- |
| **GATE A1** | **스카이 글라이더** (*Sky Glider*) | 액션 · 한손 | 한 손 드래그로 먹구름과 열기구를 피하고 아슬아슬 회피로 슬립스트림 콤보 & 제트기류 부스트 발동 |
| **GATE B4** | **기내 수하물 패커** (*Carry-On Packer*) | 퍼즐 · 전략 | 8×8 기내 캐리어에 여권·카메라·목베개 등 여행 짐을 채워 가로/세로 줄을 비우는 공간 퍼즐 (자동저장/이어하기) |
| **GATE C7** | **입국심사 스탬프 러시** (*Stamp Rush*) | 순발력 · 판단 | 60초 동안 탑승권 아래 강조 표시되는 공항 심사 규정에 맞춰 승인/보류 스탬프로 판별하는 스피드 아케이드 |
| **GATE D2** | **메트로 노선 퍼즐** (*Metro Link*) | 퍼즐 · 한손 | 세계 12개 도시(5×5~7×7) 지하철역을 겹치지 않게 선로로 잇는 노선 연결 퍼즐 (100% 개통 보너스 & 힌트) |
| **GATE E5** | **기내식 타이쿤** (*In-Flight Diner*) | 전략 · 경영 | 60초 노선 동안 비빔밥·스테이크·파스타 오븐 조리 & 즉시 음료 서빙, 수익으로 기내 주방 4종 영구 업그레이드 |
| **GATE F8** | **스카이 야추** (*Sky Yacht*) | 전략 · 보드 | 정통 12족보 주사위 야추! 상단 +35 보너스, 솔로 하이스코어 & 기장 AI 1:1 오프라인 대전 (이어하기 지원) |
| **GATE G3** | **네온 런웨이 비트** (*Neon Runway Beat*) | 순발력 · 리듬 | **Google Flow Music 5곡**(Holiday Island, Summer Night, Cloudy Skies 등) + 오리지널 3곡 파형 싱크 4레인 리듬게임 |
| **GATE H4** | **스카이 스도쿠 60** (*Sky Sudoku*) | 퍼즐 · 한손 | 이코노미(쉬움)부터 퍼스트클래스(전문가)까지 유일해 검증된 60스테이지 정통 스도쿠 (연필 메모·되돌리기·힌트·자동저장) |
| **GATE J9** | **몬스터 피크로스** (*Pocket Picross*) | 퍼즐 · 한손 | 5×5~15×15 숫자 힌트로 포켓몬 스타일 컬러 픽셀 몬스터 50종을 포획해 도감에 수집하는 노노그램 (+ 8-bit BGM 2곡) |
| **GATE K2** | **스카이 덩크 탭** (*Sky Dunk Tap*) | 액션 · 한손 | 한 손 탭으로 농구공을 튀겨 클린샷(SWISH) 불꽃 콤보와 최대 4배 배율을 이어가는 샷클락 아케이드 농구 |
| **GATE L6** | **그랑프리 탑 레이서** (*Grand Prix Top Racer*) | 액션 · 레이싱 | 모나코·스즈카·몬자 세계 3개 서킷을 위에서 내려다보며 AI 3대와 드리프트·니트로 경쟁을 펼치는 탑뷰 2D 레이싱 |
| **GATE M3** | **두더지 50 & 챌린지** (*Mole Blitz 50*) | 순발력 · 한손 | 5개 월드 50스테이지 캠페인(3×3~4×4) + 하트 3개 무한 챌린지 모드 (황금·헬멧·시계·폭탄 두더지) |
| **GATE N5** | **악어 이빨 룰렛** (*Croc Dentist*) | 전략 · 파티 | 14개 악어 이빨 중 충치 1개를 피해 누르는 솔로 리스크 챌린지 & 2~6인 여행 파티 복불복 |
| **GATE P8** | **통아저씨 룰렛** (*Pirate Barrel Pop*) | 전략 · 파티 | 나무 통 16개 홈에 칼을 꽂아 해적 발사를 피하는 솔로 보물 챌린지 & 2~6인 파티 복불복 |

## Android 폰에 APK 설치 & 앱 내 자동 업데이트

1. 최초 1회 GitHub **Releases** 페이지에서 최신 `passport-arcade-v*-arm64.apk` 파일을 다운로드해 설치합니다.
2. 이후 새 게임이 추가되면 **GitHub에 다시 들어갈 필요 없이**, 앱 상단 **업데이트 배너** 또는 우측 상단 **⚙️ 설정 → 업데이트 확인** 버튼으로 바로 다운로드·설치할 수 있습니다!
3. 설치 후 비행기 모드에서도 오프라인으로 바로 플레이할 수 있습니다!

## 프로젝트 구조

```text
lib/
├── main.dart                     # 앱 진입점 (세로 모드 고정, 오프라인 스토리지 초기화)
├── hub_sdk/                      # 미니게임 플러그인 공용 SDK
│   ├── mini_game_module.dart     # MiniGameModule, MiniGameMetadata, StampDefinition
│   ├── game_host_bridge.dart     # 점수, 스탬프, 오프라인 상태 저장, SFX, 햅틱 브리지
│   └── game_sfx.dart             # 표준 효과음/햅틱 열거형
├── hub/                          # Passport Arcade 허브 UI & 서비스
│   ├── theme/hub_theme.dart      # Midnight Cabin Lounge 테마
│   ├── services/                 # OfflineStorage, SoundManager, HubController
│   ├── widgets/                  # GameBoardingCard, PassportStampBadge, GameShell
│   └── screens/                  # HubHomeScreen, PassportTab, GameHostScreen
└── games/                        # 독립 미니게임 라이브러리 폴더
    ├── game_registry.dart        # 새 게임을 등록하는 중앙 레지스트리 (1줄 추가)
    ├── sky_glider/               # 스카이 글라이더 (엔진 + 60fps CustomPainter + 화면)
    ├── carry_on_packer/          # 기내 수하물 패커 (8x8 엔진 + 드래그/탭 UI + 자동저장)
    └── stamp_rush/               # 입국심사 스탬프 러시 (규정 엔진 + 스와이프/스탬프 UI)
```

새로운 미니게임을 라이브러리에 추가하는 방법은 [ADDING_A_GAME.md](./ADDING_A_GAME.md)를 참고하세요.

## 개발 & 빌드 명령어

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
