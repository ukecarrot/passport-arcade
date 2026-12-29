import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'stamp_rush_screen.dart';

class StampRushModule extends MiniGameModule {
  const StampRushModule();

  static const _metadata = MiniGameMetadata(
    id: 'stamp_rush',
    title: '입국심사 스탬프 러시',
    englishSubtitle: 'Stamp Rush · Customs Blitz',
    tagline: '60초 안에 탑승권 규정을 판별해 도장을 찍는 스피드 순발력 게임',
    genre: GameGenre.reflex,
    durationLabel: '1분',
    oneHandFriendly: true,
    accentColor: Color(0xFF2EC4B6),
    secondaryColor: Color(0xFF34D399),
    coverAssetPath: 'assets/images/cover_stamp_rush.jpg',
    gateCode: 'GATE C7',
    scoreUnit: '점',
    howToPlay: [
      '상단 전광판의 입국심사 규정을 확인하고 탑승권을 좌(보류)/우(승인)로 스와이프하거나 도장을 누르세요.',
      '6명마다 심사 규정이 목적지·수하물 무게·VIP 면제로 바뀝니다.',
      '5연속 정답마다 피버 배율(최대 x3)과 +2초 보너스 시간을 얻습니다!',
    ],
    stamps: [
      StampDefinition(
        id: 'stamp_speed_officer',
        title: '스피드 심사관',
        description: '한 판에 15명 정확 심사',
        cityCode: 'BKK',
        icon: Icons.approval_rounded,
        inkColor: Color(0xFF2EC4B6),
      ),
      StampDefinition(
        id: 'stamp_perfect_streak',
        title: '무실수 피버 에이스',
        description: '10연속 정확 심사 달성',
        cityCode: 'FCO',
        icon: Icons.local_fire_department_rounded,
        inkColor: Color(0xFFF06449),
      ),
      StampDefinition(
        id: 'stamp_terminal_chief',
        title: '터미널 총괄 책임자',
        description: '1,500점 돌파',
        cityCode: 'JFK',
        icon: Icons.military_tech_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return StampRushScreen(host: host);
  }
}
