import 'package:material_ui/material_ui.dart';

import '../services/app_l10n.dart';
import '../services/update_service.dart';
import '../theme/hub_theme.dart';

/// In-app update dialog displaying version diff, release notes, live download
/// progress bar, Android unknown-source permission guide, and 1-tap install CTA.
class UpdateDialog extends StatelessWidget {
  const UpdateDialog({super.key, required this.service});

  final UpdateService service;

  static Future<void> show(BuildContext context, UpdateService service) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => UpdateDialog(service: service),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([service, AppL10n.instance]),
      builder: (context, _) {
        final rel = service.latestRelease;
        final isDownloading = service.status == UpdateStatus.downloading;
        final needsPerm = service.status == UpdateStatus.needsInstallPermission;
        final isError = service.status == UpdateStatus.error;

        return Dialog(
          backgroundColor: HubTheme.cabinCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(
              color: HubTheme.gold.withValues(alpha: 0.6),
              width: 1.4,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: HubTheme.gold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.system_update_rounded,
                        color: HubTheme.gold,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppL10n.t(
                              '새 업데이트 출시!',
                              'New Update Available!',
                              'May Bagong Update!',
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                            ),
                          ),
                          if (rel != null)
                            Text(
                              'v${service.currentVersion}  →  ${rel.tagName}  (${rel.formattedSize})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: HubTheme.gold,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (rel != null && rel.releaseNotes.isNotEmpty)
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 170),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: HubTheme.cabinSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: HubTheme.cabinBorder),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        rel.releaseNotes,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: HubTheme.mist,
                        ),
                      ),
                    ),
                  ),
                if (isDownloading) ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          AppL10n.t(
                            '다운로드 중... ${(service.downloadProgress * 100).round()}%',
                            'Downloading... ${(service.downloadProgress * 100).round()}%',
                            'Nagda-download... ${(service.downloadProgress * 100).round()}%',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.gold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(service.downloadedBytes / (1024 * 1024)).toStringAsFixed(1)} / ${(service.totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                        style: const TextStyle(
                          fontSize: 11,
                          color: HubTheme.mist,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: service.downloadProgress,
                      minHeight: 8,
                      backgroundColor: HubTheme.cabinBg,
                      color: HubTheme.gold,
                    ),
                  ),
                ],
                if (needsPerm) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: HubTheme.teal.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: HubTheme.teal),
                    ),
                    child: Text(
                      AppL10n.t(
                        '앱 내부에서 바로 업데이트하려면 안드로이드 설정에서 [이 출처 허용]을 1회 켜주세요. 허용 후 돌아와서 아래 [설치 실행]을 누르면 완료됩니다!',
                        'Enable [Allow from this source] once in Android Settings to install updates directly inside the app, then return and tap [Install Now].',
                        'I-on ang [Allow from this source] nang isang beses sa Android Settings, pagkatapos bumalik at pindutin ang [I-install Ngayon].',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: HubTheme.cream,
                      ),
                    ),
                  ),
                ],
                if (isError && service.statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    service.statusMessage,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: HubTheme.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (needsPerm) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: service.openInstallPermissionSettings,
                      style: FilledButton.styleFrom(
                        backgroundColor: HubTheme.teal,
                        foregroundColor: HubTheme.cabinBg,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.settings_rounded, size: 19),
                      label: Text(
                        AppL10n.t(
                          '권한 설정 열기 (이 출처 허용)',
                          'Open Permission Settings',
                          'Buksan ang Settings ng Pahintulot',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: service.triggerInstallDownloadedApk,
                      style: FilledButton.styleFrom(
                        backgroundColor: HubTheme.gold,
                        foregroundColor: HubTheme.cabinBg,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.install_mobile_rounded, size: 19),
                      label: Text(
                        AppL10n.t(
                          '허용 완료 · 설치 실행하기',
                          'Allowed · Install Now',
                          'Pinayagan · I-install Ngayon',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ] else if (isDownloading) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: service.cancelDownload,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HubTheme.mist,
                        side: const BorderSide(color: HubTheme.cabinBorder),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        AppL10n.t(
                          '다운로드 취소',
                          'Cancel Download',
                          'Kanselahin ang Download',
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('update_download_install_btn'),
                      onPressed: service.downloadAndInstall,
                      style: FilledButton.styleFrom(
                        backgroundColor: HubTheme.gold,
                        foregroundColor: HubTheme.cabinBg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.download_for_offline_rounded),
                      label: Text(
                        service.downloadedApkPath != null
                            ? AppL10n.t(
                                '바로 설치하기',
                                'Install Now',
                                'I-install Ngayon',
                              )
                            : AppL10n.t(
                                '지금 다운로드 및 업데이트',
                                'Download & Update Now',
                                'I-download at I-update',
                              ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        AppL10n.t('나중에 할게요', 'Maybe Later', 'Mamaya Na'),
                        style: const TextStyle(color: HubTheme.mist),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
