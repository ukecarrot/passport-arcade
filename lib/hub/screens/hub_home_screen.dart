import 'package:material_ui/material_ui.dart';

import '../../hub_sdk/hub_sdk.dart';
import '../services/app_l10n.dart';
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

  void _showLanguageSheet() {
    widget.controller.playSfx(GameSfx.tap);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HubTheme.cabinCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return ListenableBuilder(
          listenable: widget.controller,
          builder: (ctx, _) {
            final current = widget.controller.language;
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
                        const Icon(
                          Icons.language_rounded,
                          color: HubTheme.gold,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppL10n.t(
                              '언어 선택',
                              'Select Language',
                              'Pumili ng Wika',
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.cream,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppL10n.t(
                        '오프라인에서도 즉시 반영됩니다',
                        'Switches instantly & works 100% offline',
                        'Agad na magbabago kahit walang internet',
                      ),
                      style: const TextStyle(fontSize: 12, color: HubTheme.mist),
                    ),
                    const SizedBox(height: 14),
                    for (final lang in AppLanguage.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          key: ValueKey('sheet_lang_${lang.code}'),
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            widget.controller.setLanguage(lang);
                            Navigator.of(ctx).pop();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: current == lang
                                  ? HubTheme.gold.withValues(alpha: 0.16)
                                  : HubTheme.cabinSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: current == lang
                                    ? HubTheme.gold
                                    : HubTheme.cabinBorder,
                                width: current == lang ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: current == lang
                                        ? HubTheme.gold
                                        : HubTheme.cabinBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    lang.shortLabel,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: current == lang
                                          ? HubTheme.cabinBg
                                          : HubTheme.mist,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    lang.nativeName,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: current == lang
                                          ? HubTheme.gold
                                          : HubTheme.cream,
                                    ),
                                  ),
                                ),
                                if (current == lang)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: HubTheme.gold,
                                    size: 20,
                                  ),
                              ],
                            ),
                          ),
                        ),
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

  void _showHowToPlaySheet(MiniGameModule module) {
    widget.controller.playSfx(GameSfx.tap);
    final meta = module.metadata;
    final steps = AppL10n.gameHowToPlay(meta);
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
                    Expanded(
                      child: Text(
                        '${AppL10n.gameTitle(meta)} · ${AppL10n.t('플레이 가이드', 'How to Play', 'Paano Maglaro')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.cream,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${meta.gateCode}  •  ${AppL10n.durationLabel(meta)}  •  v${meta.version}',
                  style: const TextStyle(fontSize: 12, color: HubTheme.mist),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < steps.length; i++)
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
                            steps[i],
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
                    label: Text(
                      AppL10n.t('바로 탑승하기', 'Board Now', 'Laro Ngayon'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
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
            final currentLang = widget.controller.language;

            return SafeArea(
              child: SingleChildScrollView(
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
                    Text(
                      AppL10n.t(
                        '기내 설정 & 앱 업데이트',
                        'Cabin Settings & Updates',
                        'Mga Setting at Update',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Language Selector Card (Korean / English / Tagalog)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: HubTheme.cabinSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: HubTheme.cabinBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.language_rounded,
                                color: HubTheme.gold,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppL10n.t(
                                    '언어 (Language / Wika)',
                                    'Language (언어 / Wika)',
                                    'Wika (Language / 언어)',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: HubTheme.cream,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (var i = 0; i < AppLanguage.values.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    key: ValueKey(
                                      'lang_btn_${AppLanguage.values[i].code}',
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => widget.controller
                                        .setLanguage(AppLanguage.values[i]),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 160),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 6,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color:
                                            currentLang == AppLanguage.values[i]
                                                ? HubTheme.gold
                                                : HubTheme.cabinBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: currentLang ==
                                                  AppLanguage.values[i]
                                              ? HubTheme.gold
                                              : HubTheme.cabinBorder,
                                        ),
                                      ),
                                      child: Text(
                                        AppLanguage.values[i].nativeName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: currentLang ==
                                                  AppLanguage.values[i]
                                              ? HubTheme.cabinBg
                                              : HubTheme.cream,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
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
                                          : AppL10n.t(
                                              '네트워크 연결 시 새 게임 업데이트를 자동 감지합니다',
                                              'Auto-checks for new games when online',
                                              'Awtomatikong nagsusuri ng update kapag online',
                                            ),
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
                                    ? AppL10n.t(
                                        '업데이트 확인 중...',
                                        'Checking updates...',
                                        'Sinusuri ang update...',
                                      )
                                    : (hasUpdate
                                        ? AppL10n.t(
                                            '${updater.latestRelease!.tagName} 지금 업데이트',
                                            'Update to ${updater.latestRelease!.tagName}',
                                            'I-update sa ${updater.latestRelease!.tagName}',
                                          )
                                        : AppL10n.t(
                                            '업데이트 확인',
                                            'Check for Updates',
                                            'Suriin ang Update',
                                          )),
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
                      title: Text(
                        AppL10n.t(
                          '오프라인 효과음 (SFX)',
                          'Offline Sound FX',
                          'Tunog (Offline SFX)',
                        ),
                      ),
                      subtitle: Text(
                        AppL10n.t(
                          '내장 사운드 재생',
                          'Built-in arcade audio',
                          'Built-in na mga tunog',
                        ),
                        style: const TextStyle(
                          color: HubTheme.mist,
                          fontSize: 12,
                        ),
                      ),
                      activeThumbColor: HubTheme.gold,
                      value: widget.controller.soundEnabled,
                      onChanged: (_) => widget.controller.toggleSound(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppL10n.t(
                          '진동 햅틱 피드백',
                          'Haptic Vibration',
                          'Haptic na Panginginig',
                        ),
                      ),
                      subtitle: Text(
                        AppL10n.t(
                          '터치 및 스탬프 타격감',
                          'Tactile tap & stamp feedback',
                          'Feedback sa pagpindot at tatak',
                        ),
                        style: const TextStyle(
                          color: HubTheme.mist,
                          fontSize: 12,
                        ),
                      ),
                      activeThumbColor: HubTheme.gold,
                      value: widget.controller.hapticsEnabled,
                      onChanged: (_) => widget.controller.toggleHaptics(),
                    ),
                    const Divider(color: HubTheme.cabinBorder, height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            AppL10n.t(
                              '탑재 라이브러리: ${widget.controller.modules.length}종',
                              'Loaded Games: ${widget.controller.modules.length}',
                              'Mga Laro: ${widget.controller.modules.length}',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: HubTheme.mist,
                              fontWeight: FontWeight.w600,
                            ),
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
                          label: Text(
                            AppL10n.t(
                              '모든 기록 초기화',
                              'Reset Progress',
                              'I-reset Lahat',
                            ),
                          ),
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
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 6),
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PASSPORT ARCADE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.9,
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
                            Expanded(
                              child: Text(
                                AppL10n.t(
                                  '비행기 모드 OK · 100% 오프라인',
                                  'Airplane Mode OK · 100% Offline',
                                  'Airplane Mode OK · 100% Offline',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: HubTheme.mist,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Quick Language Pill (KR / EN / TL)
                  InkWell(
                    key: const ValueKey('hub_lang_btn'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: _showLanguageSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: HubTheme.cabinSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: HubTheme.gold.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.language_rounded,
                            size: 14,
                            color: HubTheme.gold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            c.language.shortLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => c.toggleSound(),
                    tooltip: c.soundEnabled
                        ? AppL10n.t('음소거', 'Mute', 'I-mute')
                        : AppL10n.t('소리 켜기', 'Unmute', 'May Tunog'),
                    icon: Icon(
                      c.soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      color: c.soundEnabled ? HubTheme.gold : HubTheme.mist,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('hub_settings_btn'),
                    visualDensity: VisualDensity.compact,
                    onPressed: _showSettingsSheet,
                    tooltip: AppL10n.t(
                      '설정 및 업데이트',
                      'Settings & Updates',
                      'Settings at Update',
                    ),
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
          NavigationDestination(
            icon: const Icon(Icons.airplanemode_active_rounded),
            selectedIcon: const Icon(
              Icons.airplanemode_active_rounded,
              color: HubTheme.gold,
            ),
            label: AppL10n.t('게임 라이브러리', 'Game Library', 'Mga Laro'),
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
            label: AppL10n.t('내 여권', 'My Passport', 'Pasaporte'),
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
                            AppL10n.t(
                              '새 버전 ${updater.latestRelease!.tagName} 출시!',
                              'New Version ${updater.latestRelease!.tagName} Ready!',
                              'May Bagong ${updater.latestRelease!.tagName}!',
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.gold,
                            ),
                          ),
                          Text(
                            AppL10n.t(
                              '깃허브 이동 없이 앱 안에서 바로 업데이트하세요',
                              'Update right inside the app in one tap',
                              'I-update agad sa loob mismo ng app',
                            ),
                            style: const TextStyle(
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
                      child: Text(
                        AppL10n.t('업데이트', 'Update', 'I-update'),
                        style: const TextStyle(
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
                  '${c.travelerRankTitle}  ·  ${AppL10n.t('스탬프', 'Stamps', 'Tatak')} ${c.unlockedStampCount}/${c.allStamps.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: HubTheme.cream,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
                label: AppL10n.t(
                  '전체 (${c.modules.length})',
                  'All (${c.modules.length})',
                  'Lahat (${c.modules.length})',
                ),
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
                  label: AppL10n.genreLabel(genre),
                  icon: genre.icon,
                  selected: c.selectedGenre == genre,
                  onTap: () => c.setGenreFilter(
                    c.selectedGenre == genre ? null : genre,
                  ),
                ),
              _FilterChip(
                label: AppL10n.t('한손 플레이', 'One-Hand', 'Isang Kamay'),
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
            child: Column(
              children: [
                const Icon(
                  Icons.luggage_rounded,
                  size: 36,
                  color: HubTheme.mist,
                ),
                const SizedBox(height: 10),
                Text(
                  AppL10n.t(
                    '선택한 필터에 맞는 게임이 없습니다.',
                    'No games match this filter.',
                    'Walang larong tumugma sa filter.',
                  ),
                  style: const TextStyle(color: HubTheme.mist),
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
          child: Row(
            children: [
              const Icon(
                Icons.add_box_outlined,
                color: HubTheme.teal,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppL10n.t(
                        '확장 가능한 미니게임 라이브러리',
                        'Expandable Mini-Game Library',
                        'Lumalawak na Koleksyon ng Laro',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppL10n.t(
                        'MiniGameModule SDK 기반으로 새로운 여행 미니게임을 계속 쌓아갈 수 있습니다.',
                        'Powered by MiniGameModule SDK to keep adding offline travel games.',
                        'Pinapagana ng MiniGameModule SDK para sa tuloy-tuloy na offline na laro.',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: HubTheme.mist,
                      ),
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
