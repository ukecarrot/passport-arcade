import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'mole_blitz_screen.dart';

class MoleBlitzModule extends MiniGameModule {
  const MoleBlitzModule();

  static const _metadata = MiniGameMetadata(
    id: 'mole_blitz',
    title: '두더지 50 & 챌린지',
    englishSubtitle: 'Mole Blitz · 50 Stages',
    tagline: '5개 월드 50스테이지와 하트 3개 무한 챌린지를 즐기는 두더지 잡기 아케이드',
    genre: GameGenre.reflex,
    durationLabel: '30초~2분',
    oneHandFriendly: true,
    accentColor: Color(0xFF34D399),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_mole_blitz.jpg',
    gateCode: 'GATE M3',
    scoreUnit: '점',
    howToPlay: [
      '구멍에서 튀어나오는 두더지를 빠르게 터치하세요! 황금 왕관(+35)과 시계(+3초/하트)는 보너스입니다.',
      '헬멧 두더지는 2번 탭해야 잡히며, 빨간 폭탄 두더지는 절대 누르면 안 됩니다!',
      '50개 스테이지 별 3개 정복과 무한 챌린지 모드 하이스코어에 도전하세요.',
    ],
    stamps: [
      StampDefinition(
        id: 'mole_stage_10',
        title: '초원 헌터',
        description: '스테이지 10개 클리어',
        cityCode: 'SYD',
        icon: Icons.pest_control_rodent_rounded,
        inkColor: Color(0xFF34D399),
      ),
      StampDefinition(
        id: 'mole_stage_50',
        title: '50스테이지 정복자',
        description: '50스테이지 모두 클리어',
        cityCode: 'AKL',
        icon: Icons.emoji_events_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'mole_challenge_500',
        title: '챌린지 마스터',
        description: '챌린지 모드 500점 돌파',
        cityCode: 'BNE',
        icon: Icons.local_fire_department_rounded,
        inkColor: Color(0xFFF06449),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return MoleBlitzScreen(host: host);
  }
}
