import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'packer_screen.dart';

class CarryOnPackerModule extends MiniGameModule {
  const CarryOnPackerModule();

  static const _metadata = MiniGameMetadata(
    id: 'carry_on_packer',
    title: '기내 수하물 패커',
    englishSubtitle: 'Carry-On Packer · 8×8',
    tagline: '여행 짐을 빈틈없이 채워 줄을 비우는 오프라인 공간 퍼즐',
    genre: GameGenre.puzzle,
    durationLabel: '3~10분',
    oneHandFriendly: true,
    accentColor: Color(0xFFF2B84B),
    secondaryColor: Color(0xFF2EC4B6),
    coverAssetPath: 'assets/images/cover_carry_on_packer.jpg',
    gateCode: 'GATE B4',
    scoreUnit: '점',
    howToPlay: [
      '하단의 여권·카메라·목베개 등 여행 짐을 8×8 캐리어에 드래그하거나 탭해 배치하세요.',
      '가로 또는 세로 한 줄이 가득 차면 깔끔하게 정리되며 연속 콤보 점수를 얻습니다.',
      '500점마다 얻는 [짐 재배치] 토큰을 활용하세요. 중간에 앱을 꺼도 자동 저장됩니다!',
    ],
    stamps: [
      StampDefinition(
        id: 'pack_tidy_traveler',
        title: '깔끔한 짐꾼',
        description: '500점 달성',
        cityCode: 'GMP',
        icon: Icons.luggage_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'pack_double_zip',
        title: '더블 지퍼 클리어',
        description: '2줄 동시 정리',
        cityCode: 'SIN',
        icon: Icons.layers_clear_rounded,
        inkColor: Color(0xFF2EC4B6),
      ),
      StampDefinition(
        id: 'pack_master_packer',
        title: '패킹 마스터',
        description: '2,000점 돌파',
        cityCode: 'ZRH',
        icon: Icons.workspace_premium_rounded,
        inkColor: Color(0xFFA78BFA),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return CarryOnPackerScreen(host: host);
  }
}
