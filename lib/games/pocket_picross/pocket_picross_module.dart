import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'picross_screen.dart';

class PocketPicrossModule extends MiniGameModule {
  const PocketPicrossModule();

  static const _metadata = MiniGameMetadata(
    id: 'pocket_picross',
    title: '몬스터 피크로스',
    englishSubtitle: 'Pocket Monster Picross · 50 Dex',
    tagline: '숫자 힌트로 숨겨진 포켓몬 스타일 컬러 픽셀 몬스터 50종을 포획하는 노노그램',
    genre: GameGenre.puzzle,
    durationLabel: '2~10분',
    oneHandFriendly: true,
    accentColor: Color(0xFFFACC15),
    secondaryColor: Color(0xFFF06449),
    coverAssetPath: 'assets/images/cover_pocket_picross.jpg',
    gateCode: 'GATE J9',
    scoreUnit: '점',
    howToPlay: [
      '가로·세로 숫자 힌트는 그 줄에 연속으로 칠해지는 칸의 개수를 뜻합니다. (예: 2 3 → 2칸 칠하고 최소 1칸 띄운 뒤 3칸)',
      '하단 [칠하기]와 [X 표시] 모드를 전환하며 손가락으로 드래그해 빠르게 칠할 수 있으며, 완성된 줄은 자동으로 X가 채워집니다.',
      '퍼즐을 완성하면 숨겨진 컬러 픽셀 몬스터가 공개되며 상단 [도감]에서 5×5~15×15 총 50종을 자유롭게 도전할 수 있어요!',
    ],
    stamps: [
      StampDefinition(
        id: 'picross_first_catch',
        title: '첫 몬스터 포획',
        description: '피크로스 1종 도감 등록',
        cityCode: 'KIX',
        icon: Icons.catching_pokemon_rounded,
        inkColor: Color(0xFFF06449),
      ),
      StampDefinition(
        id: 'picross_dex_5',
        title: '픽셀 트레이너',
        description: '몬스터 도감 5종 수집',
        cityCode: 'NGO',
        icon: Icons.auto_awesome_rounded,
        inkColor: Color(0xFFFACC15),
      ),
      StampDefinition(
        id: 'picross_dex_15',
        title: '피크로스 도감 마스터',
        description: '몬스터 도감 15종 수집',
        cityCode: 'CTS',
        icon: Icons.emoji_events_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return PocketPicrossScreen(host: host);
  }
}
