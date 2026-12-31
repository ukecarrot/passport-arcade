import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'barrel_pop_screen.dart';

class BarrelPopModule extends MiniGameModule {
  const BarrelPopModule();

  static const _metadata = MiniGameMetadata(
    id: 'barrel_pop',
    title: '통아저씨 룰렛',
    englishSubtitle: 'Pirate Barrel Pop · 1~6P',
    tagline: '나무 통 16개 홈에 칼을 꽂아 해적 아저씨 발사를 피하는 짜릿한 복불복',
    genre: GameGenre.strategy,
    durationLabel: '30초~2분',
    oneHandFriendly: true,
    accentColor: Color(0xFFF2B84B),
    secondaryColor: Color(0xFFF06449),
    coverAssetPath: 'assets/images/cover_barrel_pop.jpg',
    gateCode: 'GATE P8',
    scoreUnit: '점',
    howToPlay: [
      '솔로 챌린지 또는 친구·가족과 함께하는 2~6인 파티 복불복 모드를 선택하세요.',
      '나무 통의 16개 홈 중 하나를 눌러 단검을 꽂으세요. 비밀 함정 홈을 찌르면 통아저씨가 발사됩니다!',
      '솔로 모드에서는 언제든 [보물 챙기기]로 점수를 확정하거나 15개를 모두 꽂아 +200 JACKPOT에 도전하세요.',
    ],
    stamps: [
      StampDefinition(
        id: 'barrel_safe_8',
        title: '신중한 검객',
        description: '한 라운드에 안전 칼 8개 성공',
        cityCode: 'NAS',
        icon: Icons.hardware_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'barrel_jackpot',
        title: '보물 통 정복',
        description: '15개 안전 홈 완벽 성공',
        cityCode: 'HAV',
        icon: Icons.workspace_premium_rounded,
        inkColor: Color(0xFF34D399),
      ),
      StampDefinition(
        id: 'barrel_party_king',
        title: '선상 파티 캡틴',
        description: '파티 복불복 1라운드 완료',
        cityCode: 'LIS',
        icon: Icons.celebration_rounded,
        inkColor: Color(0xFFF06449),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return BarrelPopScreen(host: host);
  }
}
