import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'croc_dentist_screen.dart';

class CrocDentistModule extends MiniGameModule {
  const CrocDentistModule();

  static const _metadata = MiniGameMetadata(
    id: 'croc_dentist',
    title: '악어 이빨 룰렛',
    englishSubtitle: 'Croc Dentist · 1~6P',
    tagline: '14개의 악어 이빨 중 충치 1개를 피해 누르는 긴장감 100% 솔로 & 파티 복불복',
    genre: GameGenre.strategy,
    durationLabel: '30초~2분',
    oneHandFriendly: true,
    accentColor: Color(0xFF22C55E),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_croc_dentist.jpg',
    gateCode: 'GATE N5',
    scoreUnit: '점',
    howToPlay: [
      '솔로 챌린지 또는 친구·가족과 함께하는 2~6인 파티 복불복 모드를 선택하세요.',
      '악어의 윗니·아랫니 14개 중 안전한 이빨을 눌러 점수를 쌓거나 턴을 넘기세요.',
      '솔로 모드에서는 언제든 [여기서 멈추기]로 점수를 확정하거나, 13개를 다 뽑아 +150 보너스에 도전할 수 있어요!',
    ],
    stamps: [
      StampDefinition(
        id: 'croc_first_clear',
        title: '용감한 치과의사',
        description: '솔로 라운드 점수 확정 또는 완주',
        cityCode: 'CAI',
        icon: Icons.health_and_safety_rounded,
        inkColor: Color(0xFF22C55E),
      ),
      StampDefinition(
        id: 'croc_streak_10',
        title: '강심장 10연속',
        description: '충치 없이 10개 연속 성공',
        cityCode: 'NBO',
        icon: Icons.bolt_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'croc_party_round',
        title: '여행 파티 호스트',
        description: '파티 복불복 1라운드 완료',
        cityCode: 'CPT',
        icon: Icons.groups_rounded,
        inkColor: Color(0xFFF06449),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return CrocDentistScreen(host: host);
  }
}
