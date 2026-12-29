import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'yacht_dice_screen.dart';

class YachtDiceModule extends MiniGameModule {
  const YachtDiceModule();

  static const _metadata = MiniGameMetadata(
    id: 'yacht_dice',
    title: '스카이 야추',
    englishSubtitle: 'Sky Yacht · Classic Dice',
    tagline: '정통 12족보 주사위 승부! 솔로 하이스코어 & 기장 AI 1:1 대전',
    genre: GameGenre.strategy,
    durationLabel: '3~7분',
    oneHandFriendly: true,
    accentColor: Color(0xFFA78BFA),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_yacht_dice.jpg',
    gateCode: 'GATE F8',
    scoreUnit: '점',
    howToPlay: [
      '매 턴 주사위 5개를 최대 3번 굴려 원하는 주사위를 탭해 고정(HOLD)하세요.',
      '에이스~식스(상단 63점 이상 시 +35 보너스)와 풀하우스·스트레이트·야추(50점) 12개 족보를 채웁니다.',
      '우측 상단 [모드전환]으로 솔로 챌린지와 기장 AI 대전을 언제든 오프라인으로 즐길 수 있습니다!',
    ],
    stamps: [
      StampDefinition(
        id: 'yacht_full_house',
        title: '럭키 다이스',
        description: '풀하우스/스트레이트 달성',
        cityCode: 'LAS',
        icon: Icons.casino_rounded,
        inkColor: Color(0xFFA78BFA),
      ),
      StampDefinition(
        id: 'yacht_five_of_kind',
        title: '스카이 야추!',
        description: '야추(5개 동일 눈) 성공',
        cityCode: 'MCO',
        icon: Icons.auto_awesome_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'yacht_high_roller',
        title: '퍼스트 하이롤러',
        description: '200점 또는 +35 보너스',
        cityCode: 'SFO',
        icon: Icons.emoji_events_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return YachtDiceScreen(host: host);
  }
}
