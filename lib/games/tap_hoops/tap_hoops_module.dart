import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'tap_hoops_screen.dart';

class TapHoopsModule extends MiniGameModule {
  const TapHoopsModule();

  static const _metadata = MiniGameMetadata(
    id: 'tap_hoops',
    title: '스카이 덩크 탭',
    englishSubtitle: 'Sky Dunk Tap · Arcade Hoops',
    tagline: '한 손 탭으로 농구공을 튀겨 클린샷(SWISH) 불꽃 콤보를 이어가는 아케이드 농구',
    genre: GameGenre.action,
    durationLabel: '1~3분',
    oneHandFriendly: true,
    accentColor: Color(0xFFF97316),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_tap_hoops.jpg',
    gateCode: 'GATE K2',
    scoreUnit: '점',
    howToPlay: [
      '화면 아무 곳이나 탭하면 농구공이 위로 튀어 오르며 좌·우 골대를 향해 포물선을 그립니다.',
      '제한 시간(샷클락)이 끝나기 전에 골대에 넣으면 시간이 초기화되고 반대편에 새 골대가 등장합니다.',
      '림에 닿지 않고 통과하는 클린샷(SWISH)을 연속 성공하면 불꽃 모드(ON FIRE)로 최대 4배 점수를 얻어요!',
    ],
    stamps: [
      StampDefinition(
        id: 'hoops_first_swish',
        title: '첫 클린샷',
        description: '림에 닿지 않는 스위시 성공',
        cityCode: 'LAX',
        icon: Icons.sports_basketball_rounded,
        inkColor: Color(0xFFF97316),
      ),
      StampDefinition(
        id: 'hoops_on_fire',
        title: '불꽃 슈터',
        description: '연속 3회 스위시 달성',
        cityCode: 'CHI',
        icon: Icons.local_fire_department_rounded,
        inkColor: Color(0xFFFACC15),
      ),
      StampDefinition(
        id: 'hoops_mvp_30',
        title: '루프탑 MVP',
        description: '스카이 덩크 탭 30점 돌파',
        cityCode: 'MIA',
        icon: Icons.emoji_events_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return TapHoopsScreen(host: host);
  }
}
