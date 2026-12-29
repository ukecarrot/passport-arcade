import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'top_racer_screen.dart';

class TopRacerModule extends MiniGameModule {
  const TopRacerModule();

  static const _metadata = MiniGameMetadata(
    id: 'top_racer',
    title: '그랑프리 탑 레이서',
    englishSubtitle: 'Grand Prix Top Racer · 3 Circuits',
    tagline: '모나코·스즈카·몬자 서킷을 위에서 내려다보며 AI 3대와 펼치는 탑뷰 2D 레이싱',
    genre: GameGenre.action,
    durationLabel: '2~4분',
    oneHandFriendly: false,
    accentColor: Color(0xFF38BDF8),
    secondaryColor: Color(0xFFEF4444),
    coverAssetPath: 'assets/images/cover_top_racer.jpg',
    gateCode: 'GATE L6',
    scoreUnit: '점',
    howToPlay: [
      '자동 가속으로 달리며 좌회전·우회전 버튼으로 코너를 공략하세요.',
      '코너를 빠르게 돌며 드리프트하면 중앙 NITRO 게이지가 빠르게 충전됩니다.',
      '직선 주로에서 NITRO 터보를 터뜨려 AI 라이벌 3대를 추월하고 3랩 1위 우승에 도전하세요!',
    ],
    stamps: [
      StampDefinition(
        id: 'racer_first_finish',
        title: '체커기 통과',
        description: '그랑프리 3랩 완주',
        cityCode: 'MCO',
        icon: Icons.flag_rounded,
        inkColor: Color(0xFF38BDF8),
      ),
      StampDefinition(
        id: 'racer_podium_win',
        title: '그랑프리 우승',
        description: '1위로 결승선 통과',
        cityCode: 'MXP',
        icon: Icons.emoji_events_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'racer_circuit_master',
        title: '월드 서킷 마스터',
        description: '3개 월드 서킷 모두 완주',
        cityCode: 'FSZ',
        icon: Icons.sports_motorsports_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return TopRacerScreen(host: host);
  }
}
