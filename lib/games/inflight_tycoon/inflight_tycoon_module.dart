import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import 'inflight_tycoon_screen.dart';

class InFlightTycoonModule extends MiniGameModule {
  const InFlightTycoonModule();

  static const _metadata = MiniGameMetadata(
    id: 'inflight_tycoon',
    title: '기내식 타이쿤',
    englishSubtitle: 'In-Flight Diner · Cabin Galley',
    tagline: '하늘 위 주방에서 비빔밥·스테이크를 서빙하고 기내식을 업그레이드하세요',
    genre: GameGenre.strategy,
    durationLabel: '1분 / 노선',
    oneHandFriendly: true,
    accentColor: Color(0xFFE67E22),
    secondaryColor: Color(0xFFF2B84B),
    coverAssetPath: 'assets/images/cover_inflight_tycoon.jpg',
    gateCode: 'GATE E5',
    scoreUnit: '\$',
    howToPlay: [
      '승객 좌석의 주문을 보고 메인 요리(비빔밥·스테이크·파스타)는 오븐 버튼으로 조리하세요.',
      '오븐이 완료되면 오븐을 탭해 가장 급한 승객에게 즉시 서빙! 커피·주스·크루아상은 원탭 즉시 서빙됩니다.',
      '비행 종료 후 번 수익으로 터보 오븐·슬롯 증설·프리미엄 식재료를 영구 업그레이드하세요!',
    ],
    stamps: [
      StampDefinition(
        id: 'tycoon_first_service',
        title: '첫 기내식 서빙',
        description: '첫 노선 서빙 완주',
        cityCode: 'HND',
        icon: Icons.restaurant_rounded,
        inkColor: Color(0xFFE67E22),
      ),
      StampDefinition(
        id: 'tycoon_vip_chef',
        title: '퍼스트클래스 셰프',
        description: '한 비행 \$500 달성',
        cityCode: 'DXB',
        icon: Icons.workspace_premium_rounded,
        inkColor: Color(0xFFF2B84B),
      ),
      StampDefinition(
        id: 'tycoon_michelin_sky',
        title: '하늘 위 미슐랭',
        description: '주방 업그레이드 4회',
        cityCode: 'CDG',
        icon: Icons.star_rounded,
        inkColor: Color(0xFF34D399),
      ),
    ],
  );

  @override
  MiniGameMetadata get metadata => _metadata;

  @override
  Widget buildGame(BuildContext context, GameHostBridge host) {
    return InFlightTycoonScreen(host: host);
  }
}
