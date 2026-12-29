# Passport Arcade에 새 미니게임 추가하기

`Passport Arcade`는 **Hub SDK (`lib/hub_sdk/`)** 기반으로 설계되어, 새 미니게임을 독립 폴더에 만들고 레지스트리에 **단 1줄만 등록**하면 허브 라이브러리 카드, 필터, 최고 기록 저장, 여권 스탬프, 사운드/햅틱이 모두 자동 연동됩니다.

## 3단계 확장 가이드

### 1. 게임 폴더 생성
`lib/games/<new_game_id>/` 디렉터리를 만들고 로직과 UI를 분리합니다.

```text
lib/games/metro_link/
├── metro_link_engine.dart   # 순수 Dart 게임 로직 (단위 테스트 가능)
├── metro_link_screen.dart   # Flutter UI (GameHostBridge 주입)
└── metro_link_module.dart   # MiniGameModule 구현체
```

### 2. `MiniGameModule` 구현
```dart
import 'package:material_ui/material_ui.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'metro_link_screen.dart';

class MetroLinkModule extends MiniGameModule {
  const MetroLinkModule();

  @override
  MiniGameMetadata get metadata => const MiniGameMetadata(
    id: 'metro_link',
    title: '메트로 링크',
    englishSubtitle: 'Metro Link · Express',
    tagline: '도시 지하철 노선을 연결하는 한손 경로 퍼즐',
    genre: GameGenre.puzzle,
    durationLabel: '2~5분',
    oneHandFriendly: true,
    accentColor: Color(0xFF38BDF8),
    secondaryColor: Color(0xFF2EC4B6),
    coverAssetPath: 'assets/images/cover_metro_link.jpg',
    gateCode: 'GATE D2',
    scoreUnit: '점',
    howToPlay: ['...'],
    stamps: [
      StampDefinition(
        id: 'metro_first_line',
        title: '첫 노선 개통',
        description: '스테이지 5 클리어',
        cityCode: 'LHR',
        icon: Icons.subway_rounded,
        inkColor: Color(0xFF38BDF8),
      ),
    ],
  );

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return MetroLinkScreen(host: host);
  }
}
```

### 3. `GameRegistry`에 1줄 등록
`lib/games/game_registry.dart`의 `GameRegistry.modules` 리스트에 추가합니다:

```dart
class GameRegistry {
  static const List<MiniGameModule> modules = <MiniGameModule>[
    SkyGliderModule(),
    CarryOnPackerModule(),
    StampRushModule(),
    MetroLinkModule(), // <-- 여기 1줄 추가!
  ];
}
```

### `GameHostBridge`에서 제공하는 허브 API
- `host.submitScore(score)` — 오프라인 최고 기록 자동 갱신
- `host.unlockStamp(stampId)` — 여권 스탬프 해금 + 상단 축하 배너 표시
- `host.saveGameState(json)` / `host.loadGameState()` — 오프라인 중간 저장 및 이어하기
- `host.playSfx(GameSfx.*)` — 내장 오프라인 효과음 재생 (전역 음소거 연동)
- `host.triggerHaptic(GameHaptic.*)` — 안드로이드 햅틱 진동 (전역 설정 연동)
- `host.exitToHub()` — 허브 라이브러리로 복귀
