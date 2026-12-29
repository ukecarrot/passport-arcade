import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'apk_downloader.dart';

enum UpdateStatus {
  idle,
  checking,
  upToDate,
  updateAvailable,
  offline,
  downloading,
  needsInstallPermission,
  readyToInstall,
  error,
}

class UpdateReleaseInfo {
  const UpdateReleaseInfo({
    required this.tagName,
    required this.version,
    required this.title,
    required this.releaseNotes,
    required this.apkName,
    required this.apkDownloadUrl,
    required this.apkSizeBytes,
    required this.isArm64Build,
  });

  final String tagName;
  final String version;
  final String title;
  final String releaseNotes;
  final String apkName;
  final String apkDownloadUrl;
  final int apkSizeBytes;
  final bool isArm64Build;

  String get formattedSize {
    if (apkSizeBytes <= 0) return '';
    final mb = apkSizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

/// Offline-safe in-app updater backed by GitHub Releases API + Android FileProvider.
///
/// Never interrupts offline/airplane-mode play; when online, automatically detects
/// newer releases, downloads the ABI-matched APK directly in-app, and launches the
/// native Android package installer dialog.
class UpdateService extends ChangeNotifier {
  UpdateService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  static const String repoOwner = 'ukecarrot';
  static const String repoName = 'passport-arcade';
  static const String fallbackVersion = '1.5.0';
  static const MethodChannel _channel =
      MethodChannel('com.voyagearcade.passport_arcade/updater');

  final http.Client _httpClient;

  String currentVersion = fallbackVersion;
  List<String> supportedAbis = const ['arm64-v8a'];
  String _updatesDir = '';
  bool _appInfoAttempted = false;

  UpdateStatus status = UpdateStatus.idle;
  UpdateReleaseInfo? latestRelease;
  double downloadProgress = 0.0;
  int downloadedBytes = 0;
  int totalBytes = 0;
  String? downloadedApkPath;
  String statusMessage = '';
  bool _downloadCancelled = false;

  bool get hasUpdateAvailable =>
      latestRelease != null &&
      compareSemver(latestRelease!.version, currentVersion) > 0;

  bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initAppInfo() async {
    _appInfoAttempted = true;
    if (!isAndroidNative) {
      currentVersion = fallbackVersion;
      return;
    }
    try {
      final info = await _channel
          .invokeMapMethod<String, dynamic>('getAppInfo')
          .timeout(const Duration(seconds: 2));
      if (info != null) {
        currentVersion =
            _normalizeVersion((info['versionName'] as String?) ?? fallbackVersion);
        final abis = info['supportedAbis'];
        if (abis is List) {
          supportedAbis = abis.map((e) => e.toString()).toList();
        }
        _updatesDir = (info['updatesDir'] as String?) ?? '';
      }
    } catch (_) {
      currentVersion = fallbackVersion;
    }
    notifyListeners();
  }

  /// Checks GitHub Releases for a newer version.
  /// When [silent] is true (startup check), offline/network failures stay quiet.
  Future<void> checkForUpdates({bool silent = true}) async {
    if (status == UpdateStatus.downloading) return;
    if (!_appInfoAttempted && isAndroidNative) {
      await initAppInfo();
    }

    status = UpdateStatus.checking;
    if (!silent) {
      statusMessage = '최신 버전을 확인하는 중...';
    }
    notifyListeners();

    try {
      final uri = Uri.parse(
        'https://api.github.com/repos/$repoOwner/$repoName/releases/latest',
      );
      final resp = await _httpClient.get(
        uri,
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'PassportArcade/$fallbackVersion',
        },
      ).timeout(const Duration(seconds: 7));

      if (resp.statusCode != 200) {
        status = silent ? UpdateStatus.idle : UpdateStatus.offline;
        statusMessage = silent ? '' : '업데이트 서버에 연결할 수 없습니다 (오프라인 가능)';
        notifyListeners();
        return;
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) {
        status = UpdateStatus.error;
        statusMessage = '업데이트 정보를 읽지 못했습니다.';
        notifyListeners();
        return;
      }

      final parsed = parseLatestReleaseJson(decoded, supportedAbis);
      if (parsed == null) {
        status = UpdateStatus.upToDate;
        statusMessage = '최신 버전입니다 (v$currentVersion)';
        notifyListeners();
        return;
      }

      latestRelease = parsed;
      if (compareSemver(parsed.version, currentVersion) > 0) {
        status = UpdateStatus.updateAvailable;
        statusMessage = '새 버전 ${parsed.tagName} 업데이트 가능!';
      } else {
        status = UpdateStatus.upToDate;
        statusMessage = '최신 버전입니다 (v$currentVersion)';
      }
      notifyListeners();
    } catch (_) {
      status = silent ? UpdateStatus.offline : UpdateStatus.offline;
      statusMessage = silent ? '' : '오프라인(비행기 모드) 상태입니다. 게임은 그대로 즐길 수 있어요!';
      notifyListeners();
    }
  }

  /// Downloads the ABI-matched APK directly in-app and triggers the Android installer.
  Future<void> downloadAndInstall() async {
    final release = latestRelease;
    if (release == null) return;
    if (!isAndroidNative) {
      status = UpdateStatus.error;
      statusMessage = '안드로이드 앱에서만 바로 설치할 수 있습니다.';
      notifyListeners();
      return;
    }

    // If already downloaded for this release, skip straight to install!
    if (downloadedApkPath != null &&
        downloadedApkPath!.endsWith(release.apkName)) {
      await triggerInstallDownloadedApk();
      return;
    }

    if (_updatesDir.isEmpty) {
      await initAppInfo();
    }

    _downloadCancelled = false;
    status = UpdateStatus.downloading;
    downloadProgress = 0.0;
    downloadedBytes = 0;
    totalBytes = release.apkSizeBytes;
    statusMessage = '${release.tagName} 다운로드 중...';
    notifyListeners();

    try {
      final savedPath = await downloadApkFile(
        url: release.apkDownloadUrl,
        destinationDir: _updatesDir,
        fileName: release.apkName,
        isCancelled: () => _downloadCancelled,
        onProgress: (received, total) {
          downloadedBytes = received;
          if (total > 0) {
            totalBytes = total;
          }
          final denom = totalBytes > 0 ? totalBytes : release.apkSizeBytes;
          downloadProgress = denom > 0 ? (received / denom).clamp(0.0, 1.0) : 0.0;
          notifyListeners();
        },
      );

      downloadedApkPath = savedPath;
      downloadProgress = 1.0;
      await triggerInstallDownloadedApk();
    } catch (e) {
      if (_downloadCancelled) {
        status = UpdateStatus.updateAvailable;
        statusMessage = '다운로드가 취소되었습니다.';
      } else {
        status = UpdateStatus.error;
        statusMessage = '다운로드 실패: 네트워크 연결을 확인해 주세요.';
      }
      notifyListeners();
    }
  }

  void cancelDownload() {
    _downloadCancelled = true;
  }

  /// Checks Android's "Install unknown apps" permission and launches the system installer.
  Future<void> triggerInstallDownloadedApk() async {
    final path = downloadedApkPath;
    if (path == null || !isAndroidNative) return;

    try {
      final allowed =
          await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
      if (!allowed) {
        status = UpdateStatus.needsInstallPermission;
        statusMessage = '설치를 위해 "이 출처 허용" 권한을 1회 켜주세요.';
        notifyListeners();
        return;
      }

      status = UpdateStatus.readyToInstall;
      statusMessage = '안드로이드 업데이트 설치 창을 여는 중...';
      notifyListeners();

      await _channel.invokeMethod<bool>('installApk', {'filePath': path});
    } catch (_) {
      status = UpdateStatus.error;
      statusMessage = '설치 화면을 열지 못했습니다. 다시 시도해 주세요.';
      notifyListeners();
    }
  }

  Future<void> openInstallPermissionSettings() async {
    if (!isAndroidNative) return;
    try {
      await _channel.invokeMethod<bool>('openInstallPermissionSettings');
    } catch (_) {}
  }

  /// Parses a GitHub `/releases/latest` JSON payload and selects the optimal APK asset.
  static UpdateReleaseInfo? parseLatestReleaseJson(
    Map<String, dynamic> json,
    List<String> supportedAbis,
  ) {
    final tag = (json['tag_name'] as String?)?.trim();
    if (tag == null || tag.isEmpty) return null;

    final rawAssets = json['assets'];
    if (rawAssets is! List) return null;

    final allApks = <Map<String, dynamic>>[];
    for (final a in rawAssets) {
      if (a is Map<String, dynamic>) {
        final name = (a['name'] as String?) ?? '';
        final url = (a['browser_download_url'] as String?) ?? '';
        if (name.toLowerCase().endsWith('.apk') && url.isNotEmpty) {
          allApks.add(a);
        }
      }
    }
    if (allApks.isEmpty) return null;

    final hubApks = allApks
        .where(
          (a) => (a['name'] as String)
              .toLowerCase()
              .startsWith('passport-arcade'),
        )
        .toList();
    final apkAssets = hubApks.isNotEmpty ? hubApks : allApks;

    final prefersArm64 =
        supportedAbis.any((abi) => abi.toLowerCase().contains('arm64'));
    Map<String, dynamic>? chosen;
    var isArm64 = false;

    if (prefersArm64) {
      for (final a in apkAssets) {
        if ((a['name'] as String).toLowerCase().contains('arm64')) {
          chosen = a;
          isArm64 = true;
          break;
        }
      }
    }
    chosen ??= apkAssets.firstWhere(
      (a) => (a['name'] as String).toLowerCase().contains('universal'),
      orElse: () => apkAssets.first,
    );
    if (!isArm64) {
      isArm64 = (chosen['name'] as String).toLowerCase().contains('arm64');
    }

    return UpdateReleaseInfo(
      tagName: tag,
      version: _normalizeVersion(tag),
      title: ((json['name'] as String?)?.trim().isNotEmpty ?? false)
          ? (json['name'] as String).trim()
          : 'Passport Arcade $tag',
      releaseNotes: ((json['body'] as String?) ?? '').trim(),
      apkName: chosen['name'] as String,
      apkDownloadUrl: chosen['browser_download_url'] as String,
      apkSizeBytes: (chosen['size'] as num?)?.toInt() ?? 0,
      isArm64Build: isArm64,
    );
  }

  /// Compares two semantic version strings (e.g. `v1.3.0` vs `1.2.1+4`).
  /// Returns > 0 if [a] is newer than [b], 0 if equal, < 0 if older.
  static int compareSemver(String a, String b) {
    final pa = _parseVersionParts(a);
    final pb = _parseVersionParts(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static String _normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIdx = v.indexOf('+');
    if (plusIdx >= 0) v = v.substring(0, plusIdx);
    final dashIdx = v.indexOf('-');
    if (dashIdx >= 0) v = v.substring(0, dashIdx);
    return v;
  }

  static List<int> _parseVersionParts(String raw) {
    final cleaned = _normalizeVersion(raw);
    final tokens = cleaned.split('.');
    return [
      tokens.isNotEmpty ? int.tryParse(tokens[0]) ?? 0 : 0,
      tokens.length > 1 ? int.tryParse(tokens[1]) ?? 0 : 0,
      tokens.length > 2 ? int.tryParse(tokens[2]) ?? 0 : 0,
    ];
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }
}
