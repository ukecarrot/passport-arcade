import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../theme/hub_theme.dart';

/// Compact standardized HUD bar used across mini-games.
class GameHudBar extends StatelessWidget {
  const GameHudBar({
    super.key,
    required this.onPause,
    required this.leadingTitle,
    required this.centerWidget,
    this.trailingWidget,
  });

  final VoidCallback onPause;
  final String leadingTitle;
  final Widget centerWidget;
  final Widget? trailingWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Material(
            color: HubTheme.cabinCard.withValues(alpha: 0.86),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: HubTheme.cabinBorder),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onPause,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(
                  Icons.pause_rounded,
                  color: HubTheme.cream,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: centerWidget),
          if (trailingWidget != null) ...[
            const SizedBox(width: 10),
            trailingWidget!,
          ],
        ],
      ),
    );
  }
}

/// Standardized glass-dark Pause Overlay for any mini-game.
class GamePauseOverlay extends StatelessWidget {
  const GamePauseOverlay({
    super.key,
    required this.gameTitle,
    required this.onResume,
    required this.onRestart,
    required this.onExit,
    this.exitLabel,
  });

  final String gameTitle;
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;
  final String? exitLabel;

  @override
  Widget build(BuildContext context) {
    final resolvedExit = exitLabel ??
        AppL10n.t('허브로 돌아가기', 'Back to Hub', 'Balik sa Hub');

    return ColoredBox(
      color: HubTheme.cabinBg.withValues(alpha: 0.84),
      child: Center(
        child: Container(
          width: 300,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: HubTheme.cabinCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: HubTheme.cabinBorder, width: 1.4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.pause_circle_filled_rounded,
                size: 44,
                color: HubTheme.gold,
              ),
              const SizedBox(height: 10),
              Text(
                gameTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: HubTheme.mist,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppL10n.t('일시정지', 'Paused', 'Naka-pause'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: HubTheme.cream,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onResume,
                  style: FilledButton.styleFrom(
                    backgroundColor: HubTheme.gold,
                    foregroundColor: HubTheme.cabinBg,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    AppL10n.t('계속 플레이', 'Resume', 'Ituloy'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onRestart,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HubTheme.cream,
                    side: const BorderSide(color: HubTheme.cabinBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  label: Text(
                    AppL10n.t('처음부터 다시', 'Restart', 'Ulitin'),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: onExit,
                  style: TextButton.styleFrom(
                    foregroundColor: HubTheme.mist,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.home_rounded, size: 19),
                  label: Text(resolvedExit),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Standardized Game Over / Flight Complete summary overlay.
class GameResultOverlay extends StatelessWidget {
  const GameResultOverlay({
    super.key,
    required this.headline,
    required this.scoreValue,
    required this.bestValue,
    required this.isNewBest,
    required this.accentColor,
    required this.stats,
    required this.onRetry,
    required this.onExit,
  });

  final String headline;
  final String scoreValue;
  final String bestValue;
  final bool isNewBest;
  final Color accentColor;
  final List<(String label, String value)> stats;
  final VoidCallback onRetry;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: HubTheme.cabinBg.withValues(alpha: 0.86),
      child: Center(
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: HubTheme.cabinCard,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: isNewBest
                  ? HubTheme.gold.withValues(alpha: 0.8)
                  : HubTheme.cabinBorder,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isNewBest)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: HubTheme.gold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: HubTheme.gold),
                  ),
                  child: const Text(
                    '★ NEW PERSONAL BEST',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: HubTheme.gold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              Text(
                headline,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: HubTheme.cream,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                scoreValue,
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: accentColor,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${AppL10n.t('최고 기록', 'Best', 'Pinakamataas')}: $bestValue',
                style: const TextStyle(
                  fontSize: 13,
                  color: HubTheme.mist,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (stats.isNotEmpty) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final (label, value) in stats)
                        Column(
                          children: [
                            Text(
                              value,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: HubTheme.cream,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: HubTheme.mist,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: HubTheme.cabinBg,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(
                    AppL10n.t('한 판 더 플레이', 'Play Again', 'Maglaro Ulit'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: onExit,
                  style: TextButton.styleFrom(
                    foregroundColor: HubTheme.mist,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.grid_view_rounded, size: 18),
                  label: Text(
                    AppL10n.t('미니게임 허브로', 'Back to Hub', 'Balik sa Hub'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
