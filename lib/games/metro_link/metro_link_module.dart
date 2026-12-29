import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'metro_link_screen.dart';

class MetroLinkModule extends MiniGameModule {
  const MetroLinkModule();

  static const _metadata = MiniGameMetadata(
    id: 'metro_link',
    title: '메트로 노선 퍼즐',
    englishSubtitle: 'Metro Link · Subway Flow',
    tagline: '세계 12개 도시 지하철 역을 겹치지 않게 잇는 한손 노선 퍼즐',
    genre: GameGenre.puzzle,
    durationLabel: '2~10분',
    oneHandFriendly: true,
    accentColor: Color(0xFF38BDF8),
    secondaryColor: Color(0xFF2EC4B6),
    coverAssetPath: 'assets/images/cover_metro_link.jpg',
    gateCode: 'GATE D2',
    scoreUnit: '점',
    howToPlay: [
      '같은 색·번호의 지하철역을 손가락으로 드래그해 선로를 연결하세요.',
      '서로 다른 노선이 교차하지 않도록 빈칸을 활용해 경로를 설계해야 합니다.',
      '모든 칸을 100% 채워 개통하면 ★완벽 개통 보너스를 얻고, 막힐 때는 [노선 힌트]를 쓸 수 있어요!',
    ],
    stamps: [
      StampDefinition(
        id: 'metro_first_line',
        title: '도시 철도 개통',
        description: '3개 도시 노선 완성',
        cityCode: 'SEL',
        icon: Icons.subway_rounded,
        inkColor: Color(0xFF38BDF8),
      ),
      StampDefinition(
        id: 'metro_perfect_grid',
        title: '완벽한 환승망',
        description: '100% 개통 3회 달성',
        cityCode: 'LON',
        icon: Icons.stars_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'metro_world_tour',
        title: '글로벌 메트로 마스터',
        description: '10개 도시 노선 클리어',
        cityCode: 'NYC',
        icon: Icons.public_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return MetroLinkScreen(host: host);
  }
}
