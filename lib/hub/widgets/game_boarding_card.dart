import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import '../services/app_l10n.dart';
import '../theme/hub_theme.dart';

/// Boarding-pass inspired game cartridge card for the Passport Arcade Library.
class GameBoardingCard extends StatelessWidget {
  const GameBoardingCard({
    super.key,
    required this.module,
    required this.bestScore,
    required this.playCount,
    required this.unlockedStamps,
    required this.hasSavedSession,
    required this.onPlay,
    required this.onShowGuide,
  });

  final MiniGameModule module;
  final int bestScore;
  final int playCount;
  final Set<String> unlockedStamps;
  final bool hasSavedSession;
  final VoidCallback onPlay;
  final VoidCallback onShowGuide;

  @override
  Widget build(BuildContext context) {
    final meta = module.metadata;
    final earnedCount =
        meta.stamps.where((s) => unlockedStamps.contains(s.id)).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: HubTheme.cabinCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: HubTheme.cabinBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPlay,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cover illustration with aviation overlay badges
              SizedBox(
                height: 168,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      meta.coverAssetPath,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [meta.accentColor, meta.secondaryColor],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                    // Subtle readability vignette
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            HubTheme.cabinBg.withValues(alpha: 0.15),
                            HubTheme.cabinBg.withValues(alpha: 0.25),
                            HubTheme.cabinCard.withValues(alpha: 0.96),
                          ],
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    // Top left gate code + genre badge
                    Positioned(
                      top: 12,
                      left: 14,
                      child: Row(
                        children: [
                          _TagPill(
                            label: meta.gateCode,
                            bg: HubTheme.cabinBg.withValues(alpha: 0.8),
                            fg: meta.accentColor,
                            bold: true,
                          ),
                          const SizedBox(width: 6),
                          _TagPill(
                            label: AppL10n.genreLabel(meta.genre),
                            bg: HubTheme.cabinBg.withValues(alpha: 0.72),
                            fg: HubTheme.cream,
                          ),
                        ],
                      ),
                    ),
                    // Top right duration + one-hand badge
                    Positioned(
                      top: 12,
                      right: 14,
                      child: Row(
                        children: [
                          if (hasSavedSession) ...[
                            _TagPill(
                              label: AppL10n.t('이어하기 가능', 'Resume', 'Ituloy'),
                              bg: HubTheme.teal,
                              fg: HubTheme.cabinBg,
                              bold: true,
                            ),
                            const SizedBox(width: 6),
                          ],
                          _TagPill(
                            label: AppL10n.durationLabel(meta),
                            bg: HubTheme.cabinBg.withValues(alpha: 0.76),
                            fg: HubTheme.cream,
                          ),
                        ],
                      ),
                    ),
                    // Bottom game title over vignette
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.englishSubtitle.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.8,
                              color: meta.accentColor,
                              shadows: const [
                                Shadow(
                                  color: Colors.black87,
                                  blurRadius: 6,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppL10n.gameTitle(meta),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.cream,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            AppL10n.gameTagline(meta),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: HubTheme.mist,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Perforated boarding-pass tear line
              const _PerforatedDivider(),
              // Bottom boarding stub: score, stamps, info, Play CTA
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 14, 14),
                child: Row(
                  children: [
                    // Best Score
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppL10n.t('최고 기록', 'Best Score', 'Pinakamataas'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: HubTheme.mist,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            bestScore > 0
                                ? '$bestScore${AppL10n.scoreUnit(meta)}'
                                : AppL10n.t('기록 없음', 'No record', 'Wala pa'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: bestScore > 0 ? HubTheme.gold : HubTheme.mist,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Stamps indicator
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${AppL10n.t('스탬프', 'Stamps', 'Tatak')} $earnedCount/${meta.stamps.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: HubTheme.mist,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            for (final stamp in meta.stamps)
                              Container(
                                width: 10,
                                height: 10,
                                margin: const EdgeInsets.only(right: 5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: unlockedStamps.contains(stamp.id)
                                      ? stamp.inkColor
                                      : HubTheme.cabinBorder,
                                  border: Border.all(
                                    color: unlockedStamps.contains(stamp.id)
                                        ? HubTheme.cream.withValues(alpha: 0.7)
                                        : HubTheme.mist.withValues(alpha: 0.35),
                                    width: 1,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    // Info guide icon button
                    IconButton(
                      onPressed: onShowGuide,
                      tooltip: AppL10n.t('플레이 방법', 'How to Play', 'Paano Maglaro'),
                      icon: const Icon(Icons.info_outline_rounded, size: 22),
                      color: HubTheme.mist,
                      style: IconButton.styleFrom(
                        backgroundColor: HubTheme.cabinSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: HubTheme.cabinBorder),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Primary Launch Button
                    FilledButton.icon(
                      key: ValueKey('play_${meta.id}'),
                      onPressed: onPlay,
                      style: FilledButton.styleFrom(
                        backgroundColor: meta.accentColor,
                        foregroundColor: HubTheme.cabinBg,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: Text(
                        hasSavedSession
                            ? AppL10n.t('이어하기', 'Resume', 'Ituloy')
                            : AppL10n.t('플레이', 'Play', 'Laro'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
    required this.label,
    required this.bg,
    required this.fg,
    this.bold = false,
  });

  final String label;
  final Color bg;
  final Color fg;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          color: fg,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _PerforatedDivider extends StatelessWidget {
  const _PerforatedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: CustomPaint(
        painter: _PerforationPainter(),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final notchPaint = Paint()..color = HubTheme.cabinBg;
    canvas.drawCircle(Offset(0, midY), 8, notchPaint);
    canvas.drawCircle(Offset(size.width, midY), 8, notchPaint);

    final dashPaint = Paint()
      ..color = HubTheme.cabinBorder
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    const dashWidth = 6.0;
    const dashSpace = 6.0;
    var x = 16.0;
    while (x < size.width - 16) {
      canvas.drawLine(Offset(x, midY), Offset(x + dashWidth, midY), dashPaint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
