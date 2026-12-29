import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'neon_rhythm_screen.dart';

class NeonRhythmModule extends MiniGameModule {
  const NeonRhythmModule();

  static const _metadata = MiniGameMetadata(
    id: 'neon_rhythm',
    title: '네온 런웨이 비트',
    englishSubtitle: 'Neon Runway Beat · 4-Lane',
    tagline: '서울·도쿄·파리 오리지널 오프라인 음악에 맞춰 4레인을 두드리는 리듬게임',
    genre: GameGenre.reflex,
    durationLabel: '1분 / 곡',
    oneHandFriendly: false,
    accentColor: Color(0xFF2EC4B6),
    secondaryColor: Color(0xFFA78BFA),
    coverAssetPath: 'assets/images/cover_neon_rhythm.jpg',
    gateCode: 'GATE G3',
    scoreUnit: '점',
    howToPlay: [
      '서울 로파이(104 BPM), 도쿄 시티팝(124 BPM), 파리 신스웨이브(142 BPM) 중 원하는 트랙을 고르세요.',
      '네온 노트가 하단 판정선에 닿는 순간 해당 레인을 탭하세요. 노란 테두리 노트는 두 손가락 동시 터치(코드)입니다!',
      '10콤보마다 피버 배율(최대 x4)이 올라가며, 무음/비행기 모드에서도 비트 그리드로 완벽히 즐길 수 있어요.',
    ],
    stamps: [
      StampDefinition(
        id: 'rhythm_first_gig',
        title: '런웨이 첫 라이브',
        description: '트랙 완주 (랭크 B+)',
        cityCode: 'SEL',
        icon: Icons.music_note_rounded,
        inkColor: Color(0xFF34D399),
      ),
      StampDefinition(
        id: 'rhythm_combo_50',
        title: '그루브 파일럿',
        description: '50콤보 연속 달성',
        cityCode: 'TYO',
        icon: Icons.graphic_eq_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'rhythm_rank_s',
        title: '퍼펙트 DJ',
        description: 'S 랭크 또는 풀콤보',
        cityCode: 'PAR',
        icon: Icons.auto_awesome_rounded,
        inkColor: Color(0xFFA78BFA),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return NeonRhythmScreen(host: host);
  }
}
