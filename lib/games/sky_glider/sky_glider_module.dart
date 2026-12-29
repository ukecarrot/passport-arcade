import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'sky_glider_screen.dart';

class SkyGliderModule extends MiniGameModule {
  const SkyGliderModule();

  static const _metadata = MiniGameMetadata(
    id: 'sky_glider',
    title: '스카이 글라이더',
    englishSubtitle: 'Sky Glider · Cloud Drift',
    tagline: '한 손으로 구름 사이를 누비는 슬립스트림 비행 아케이드',
    genre: GameGenre.action,
    durationLabel: '1~3분',
    oneHandFriendly: true,
    accentColor: Color(0xFFF06449),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_sky_glider.jpg',
    gateCode: 'GATE A1',
    scoreUnit: 'm',
    howToPlay: [
      '화면 아무 곳이나 좌우로 드래그해 글라이더를 조종하세요.',
      '먹구름과 열기구 옆을 아슬아슬 스쳐 지나가면 슬립스트림 콤보가 쌓입니다.',
      '황금 마일리지와 쉴드·자석·제트기류 부스트 아이템으로 성층권에 도전하세요!',
    ],
    stamps: [
      StampDefinition(
        id: 'sky_first_flight',
        title: '첫 이륙 성공',
        description: '고도 500m 돌파',
        cityCode: 'ICN',
        icon: Icons.flight_takeoff_rounded,
        inkColor: Color(0xFFF06449),
      ),
      StampDefinition(
        id: 'sky_slipstream_ace',
        title: '바람의 에이스',
        description: '슬립스트림 5콤보',
        cityCode: 'NRT',
        icon: Icons.air_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'sky_stratosphere',
        title: '성층권 돌파',
        description: '고도 2,000m 도달',
        cityCode: 'CDG',
        icon: Icons.auto_awesome_rounded,
        inkColor: Color(0xFF2EC4B6),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return SkyGliderScreen(host: host);
  }
}
