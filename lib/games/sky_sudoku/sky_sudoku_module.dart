import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'sudoku_screen.dart';

class SkySudokuModule extends MiniGameModule {
  const SkySudokuModule();

  static const _metadata = MiniGameMetadata(
    id: 'sky_sudoku',
    title: '스카이 스도쿠 60',
    englishSubtitle: 'Sky Sudoku · 60 Stages',
    tagline: '이코노미부터 퍼스트클래스까지 유일해 검증된 60스테이지 정통 스도쿠',
    genre: GameGenre.puzzle,
    durationLabel: '3~15분',
    oneHandFriendly: true,
    accentColor: Color(0xFF60A5FA),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_sky_sudoku.jpg',
    gateCode: 'GATE H4',
    scoreUnit: '점',
    howToPlay: [
      '상단 [STAGE 1/60] 버튼을 눌러 이코노미(쉬움)~퍼스트클래스(전문가) 60개 스테이지를 자유롭게 선택하세요.',
      '가로·세로·3×3 박스에 1~9 숫자가 겹치지 않게 채웁니다. [메모] 모드로 후보 숫자를 적어두면 자동 정리됩니다.',
      '실수 3회 전까지 클리어해야 하며, 진행 중인 보드와 클리어 기록은 오프라인에 자동 저장됩니다!',
    ],
    stamps: [
      StampDefinition(
        id: 'sudoku_economy_clear',
        title: '스도쿠 탑승객',
        description: '5스테이지 클리어',
        cityCode: 'ICN',
        icon: Icons.grid_on_rounded,
        inkColor: Color(0xFF60A5FA),
      ),
      StampDefinition(
        id: 'sudoku_no_mistake',
        title: '무결점 논리왕',
        description: '무실수 퍼펙트 클리어',
        cityCode: 'ZRH',
        icon: Icons.verified_rounded,
        inkColor: Color(0xFF34D399),
      ),
      StampDefinition(
        id: 'sudoku_master_30',
        title: '퍼스트 스도쿠 마스터',
        description: '30스테이지 돌파',
        cityCode: 'GVA',
        icon: Icons.workspace_premium_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return SkySudokuScreen(host: host);
  }
}
