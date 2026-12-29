import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../services/hub_controller.dart';
import '../theme/hub_theme.dart';
import '../widgets/passport_stamp_badge.dart';

/// Travel Passport tab showcasing player rank, offline flight log, and stamps.
class PassportTab extends StatelessWidget {
  const PassportTab({super.key, required this.controller});

  final HubController controller;

  @override
  Widget build(BuildContext context) {
    final unlocked = controller.storage.unlockedStamps;
    final totalStamps = controller.allStamps.length;
    final earnedStamps = controller.unlockedStampCount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
      children: [
        // Leather Passport Cover Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1A2844), Color(0xFF10192D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: HubTheme.gold.withValues(alpha: 0.45),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: HubTheme.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: HubTheme.gold.withValues(alpha: 0.55),
                      ),
                    ),
                    child: const Icon(
                      Icons.public_rounded,
                      color: HubTheme.gold,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TRAVELER PASSPORT',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 2.0,
                            fontWeight: FontWeight.w700,
                            color: HubTheme.gold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          controller.travelerRankTitle,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.cream,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _StatBox(
                    label: AppL10n.t('수집 스탬프', 'Stamps', 'Mga Tatak'),
                    value: '$earnedStamps / $totalStamps',
                    accent: HubTheme.gold,
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    label: AppL10n.t('총 플레이', 'Plays', 'Laro'),
                    value:
                        '${controller.totalPlays}${AppL10n.t('회', '', '')}',
                    accent: HubTheme.teal,
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    label: AppL10n.t('탑재 게임', 'Games', 'Mga Laro'),
                    value:
                        '${controller.modules.length}${AppL10n.t('종', '', '')}',
                    accent: HubTheme.coral,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: totalStamps == 0 ? 0 : earnedStamps / totalStamps,
                  minHeight: 7,
                  backgroundColor: HubTheme.cabinBg,
                  color: HubTheme.gold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        // Stamps grouped by mini-game
        for (final module in controller.modules) ...[
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: module.metadata.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppL10n.gameTitle(module.metadata),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: HubTheme.cream,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${AppL10n.t('최고', 'Best', 'Best')} ${controller.storage.getBestScore(module.metadata.id)}${AppL10n.scoreUnit(module.metadata)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: HubTheme.mist,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: module.metadata.stamps.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemBuilder: (context, index) {
              final stamp = module.metadata.stamps[index];
              return PassportStampBadge(
                stamp: stamp,
                unlocked: unlocked.contains(stamp.id),
                unlockedAt: controller.storage.getStampUnlockedDate(stamp.id),
              );
            },
          ),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: HubTheme.cabinBg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: HubTheme.cabinBorder),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: HubTheme.mist),
            ),
          ],
        ),
      ),
    );
  }
}
