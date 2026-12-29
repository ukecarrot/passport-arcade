import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import '../services/hub_controller.dart';
import '../services/update_service.dart';
import '../theme/hub_theme.dart';
import '../widgets/game_boarding_card.dart';
import '../widgets/update_dialog.dart';
import 'game_host_screen.dart';
import 'passport_tab.dart';

/// Main entry shell of the Passport Arcade offline mini-game Hub.
class HubHomeScreen extends StatefulWidget {
  const HubHomeScreen({super.key, required this.controller});

  final HubController controller;

  @override
  State<HubHomeScreen> createState() => _HubHomeScreenState();
}

class _HubHomeScreenState extends State<HubHomeScreen> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onHubChanged);
    widget.controller.updateService.addListener(_onHubChanged);
    _initUpdater();
  }

  Future<void> _initUpdater() async {
    await widget.controller.updateService.initAppInfo();
    if (widget.controller.autoCheckUpdates) {
      await widget.controller.updateService.checkForUpdates(silent: true);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onHubChanged);
    widget.controller.updateService.removeListener(_onHubChanged);
    super.dispose();
  }

  void _onHubChanged() {
    if (mounted) setState(() {});
  }

  void _launchGame(MiniGameModule module) {
    widget.controller.playSfx(GameSfx.tap);
    widget.controller.triggerHaptic(GameHaptic.medium);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameHostScreen(
          module: module,
          controller: widget.controller,
        ),
      ),
    );
  }

  void _showHowToPlaySheet(MiniGameModule module) {
    widget.controller.playSfx(GameSfx.tap);
    final meta = module.metadata;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HubTheme.cabinCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: HubTheme.cabinBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(meta.genre.icon, color: meta.accentColor, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      '${meta.title} · 플레이 가이드',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.cream,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${meta.gateCode}  •  ${meta.durationLabel}  •  v${meta.version}',
                  style: const TextStyle(fontSize: 12, color: HubTheme.mist),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < meta.howToPlay.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: meta.accentColor.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: meta.accentColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            meta.howToPlay[i],
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: HubTheme.cream,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _launchGame(module);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: meta.accentColor,
                      foregroundColor: HubTheme.cabinBg,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text(
                      '바로 탑승하기',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSettingsSheet() {
    widget.controller.playSfx(GameSfx.tap);
    final updater = widget.controller.updateService;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HubTheme.cabinCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: Listenable.merge([widget.controller, updater]),
          builder: (ctx, _) {
            final isChecking = updater.status == UpdateStatus.checking;
            final hasUpdate = updater.hasUpdateAvailable;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: HubTheme.cabinBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '기내 설정 & 앱 업데이트',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // In-App Update Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: hasUpdate
                            ? HubTheme.gold.withValues(alpha: 0.14)
                            : HubTheme.cabinSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: hasUpdate ? HubTheme.gold : HubTheme.cabinBorder,
                          width: hasUpdate ? 1.5 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                hasUpdate
                                    ? Icons.system_update_rounded
                                    : Icons.verified_rounded,
                                color: hasUpdate ? HubTheme.gold : HubTheme.teal,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Passport Arcade v${updater.currentVersion}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: HubTheme.cream,
                                      ),
                                    ),
                                    Text(
                                      updater.statusMessage.isNotEmpty
                                          ? updater.statusMessage
                                          : '네트워크 연결 시 새 게임 업데이트를 자동 감지합니다',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: hasUpdate
                                            ? HubTheme.gold
                                            : HubTheme.mist,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              key: const ValueKey('settings_update_btn'),
                              onPressed: isChecking
                                  ? null
                                  : () async {
                                      if (hasUpdate) {
                                        Navigator.of(ctx).pop();
                                        UpdateDialog.show(context, updater);
                                      } else {
                                        await updater.checkForUpdates(
                                          silent: false,
                                        );
                                        if (updater.hasUpdateAvailable &&
                                            ctx.mounted) {
                                          Navigator.of(ctx).pop();
                                          if (mounted) {
                                            UpdateDialog.show(context, updater);
                                          }
                                        }
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    hasUpdate ? HubTheme.gold : HubTheme.teal,
                                foregroundColor: HubTheme.cabinBg,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: isChecking
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: HubTheme.cabinBg,
                                      ),
                                    )
                                  : Icon(
                                      hasUpdate
                                          ? Icons.download_for_offline_rounded
                                          : Icons.refresh_rounded,
                                      size: 18,
                                    ),
                              label: Text(
                                isChecking
                                    ? '업데이트 확인 중...'
                                    : (hasUpdate
                                        ? '${updater.latestRelease!.tagName} 지금 업데이트'
                                        : '업데이트 확인'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('오프라인 효과음 (SFX)'),
                      subtitle: const Text(
                        '내장 사운드 재생',
                        style: TextStyle(color: HubTheme.mist, fontSize: 12),
                      ),
                      activeThumbColor: HubTheme.gold,
                      value: widget.controller.soundEnabled,
                      onChanged: (_) => widget.controller.toggleSound(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('진동 햅틱 피드백'),
                      subtitle: const Text(
                        '터치 및 스탬프 타격감',
                        style: TextStyle(color: HubTheme.mist, fontSize: 12),
                      ),
                      activeThumbColor: HubTheme.gold,
                      value: widget.controller.hapticsEnabled,
                      onChanged: (_) => widget.controller.toggleHaptics(),
                    ),
                    const Divider(color: HubTheme.cabinBorder, height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '탑재 라이브러리: ${widget.controller.modules.length}종',
                          style: const TextStyle(
                            fontSize: 12,
                            color: HubTheme.mist,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            await widget.controller.resetProgress();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: HubTheme.danger,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('모든 기록 초기화'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final hasUpdate = c.updateService.hasUpdateAvailable;

    return Scaffold(
      backgroundColor: HubTheme.cabinBg,
      body: SafeArea(
        child: Column(
          children: [
            // Top Brand Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 14, 6),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 40,
                        height: 40,
                        color: HubTheme.cabinCard,
                        child: const Icon(
                          Icons.flight_rounded,
                          color: HubTheme.gold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PASSPORT ARCADE',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                            color: HubTheme.cream,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: HubTheme.emerald,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              '비행기 모드 OK · 100% 오프라인',
                              style: TextStyle(
                                fontSize: 11,
                                color: HubTheme.mist,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => c.toggleSound(),
                    tooltip: c.soundEnabled ? '음소거' : '소리 켜기',
                    icon: Icon(
                      c.soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      color: c.soundEnabled ? HubTheme.gold : HubTheme.mist,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('hub_settings_btn'),
                    onPressed: _showSettingsSheet,
                    tooltip: '설정 및 업데이트',
                    icon: Badge(
                      isLabelVisible: hasUpdate,
                      backgroundColor: HubTheme.coral,
                      smallSize: 9,
                      child: const Icon(
                        Icons.tune_rounded,
                        color: HubTheme.cream,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Body Content
            Expanded(
              child: _tabIndex == 0
                  ? _buildLibraryTab(c)
                  : PassportTab(controller: c),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: HubTheme.cabinSurface,
        indicatorColor: HubTheme.gold.withValues(alpha: 0.2),
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          c.playSfx(GameSfx.tap);
          c.triggerHaptic(GameHaptic.selection);
          setState(() => _tabIndex = idx);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.airplanemode_active_rounded),
            selectedIcon: Icon(
              Icons.airplanemode_active_rounded,
              color: HubTheme.gold,
            ),
            label: '게임 라이브러리',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: c.unlockedStampCount > 0,
              label: Text('${c.unlockedStampCount}'),
              backgroundColor: HubTheme.gold,
              textColor: HubTheme.cabinBg,
              child: const Icon(Icons.menu_book_rounded),
            ),
            selectedIcon: const Icon(
              Icons.menu_book_rounded,
              color: HubTheme.gold,
            ),
            label: '내 여권',
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryTab(HubController c) {
    final filtered = c.filteredModules;
    final unlockedStamps = c.storage.unlockedStamps;
    final updater = c.updateService;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
      children: [
        // Live In-App Update Available Banner (shown automatically when online & newer version exists!)
        if (updater.hasUpdateAvailable && updater.latestRelease != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  HubTheme.gold.withValues(alpha: 0.24),
                  HubTheme.coral.withValues(alpha: 0.16),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: HubTheme.gold, width: 1.4),
            ),
            child: InkWell(
              key: const ValueKey('hub_update_banner'),
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                c.playSfx(GameSfx.tap);
                UpdateDialog.show(context, updater);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.system_update_rounded,
                      color: HubTheme.gold,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '새 버전 ${updater.latestRelease!.tagName} 출시!',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.gold,
                            ),
                          ),
                          const Text(
                            '깃허브 이동 없이 앱 안에서 바로 업데이트하세요',
                            style: TextStyle(
                              fontSize: 11,
                              color: HubTheme.cream,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: HubTheme.gold,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '업데이트',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.cabinBg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // Compact Traveler Status Strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: HubTheme.cabinSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: HubTheme.cabinBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                color: HubTheme.gold,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${c.travelerRankTitle}  ·  스탬프 ${c.unlockedStampCount}/${c.allStamps.length}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: HubTheme.cream,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: HubTheme.gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${c.modules.length} GAMES',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: HubTheme.gold,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Genre Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: '전체 (${c.modules.length})',
                selected: c.selectedGenre == null && !c.onlyOneHand,
                onTap: () {
                  if (c.onlyOneHand) c.toggleOneHandFilter();
                  c.setGenreFilter(null);
                },
              ),
              for (final genre in [
                GameGenre.action,
                GameGenre.puzzle,
                GameGenre.reflex,
                GameGenre.strategy,
              ])
                _FilterChip(
                  label: genre.koreanLabel,
                  icon: genre.icon,
                  selected: c.selectedGenre == genre,
                  onTap: () => c.setGenreFilter(
                    c.selectedGenre == genre ? null : genre,
                  ),
                ),
              _FilterChip(
                label: '한손 플레이',
                icon: Icons.touch_app_rounded,
                selected: c.onlyOneHand,
                onTap: c.toggleOneHandFilter,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Game Cards
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: HubTheme.cabinSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: HubTheme.cabinBorder),
            ),
            child: const Column(
              children: [
                Icon(Icons.luggage_rounded, size: 36, color: HubTheme.mist),
                SizedBox(height: 10),
                Text(
                  '선택한 필터에 맞는 게임이 없습니다.',
                  style: TextStyle(color: HubTheme.mist),
                ),
              ],
            ),
          )
        else
          for (final module in filtered)
            GameBoardingCard(
              module: module,
              bestScore: c.storage.getBestScore(module.metadata.id),
              playCount: c.storage.getPlayCount(module.metadata.id),
              unlockedStamps: unlockedStamps,
              hasSavedSession:
                  c.storage.loadGameState(module.metadata.id) != null,
              onPlay: () => _launchGame(module),
              onShowGuide: () => _showHowToPlaySheet(module),
            ),
        // Extensible Library Footer Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: HubTheme.cabinSurface.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: HubTheme.cabinBorder,
              style: BorderStyle.solid,
            ),
          ),
          child: const Row(
            children: [
              Icon(Icons.add_box_outlined, color: HubTheme.teal, size: 24),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '확장 가능한 미니게임 라이브러리',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.cream,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'MiniGameModule SDK 기반으로 새로운 여행 미니게임을 계속 쌓아갈 수 있습니다.',
                      style: TextStyle(fontSize: 12, color: HubTheme.mist),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? HubTheme.gold
                : HubTheme.cabinSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? HubTheme.gold : HubTheme.cabinBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? HubTheme.cabinBg : HubTheme.mist,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? HubTheme.cabinBg : HubTheme.cream,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
