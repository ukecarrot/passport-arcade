/// Web stub for APK downloader (in-app APK installation is Android-only).
Future<String> downloadApkFile({
  required String url,
  required String destinationDir,
  required String fileName,
  required void Function(int received, int total) onProgress,
  required bool Function() isCancelled,
}) async {
  throw UnsupportedError('APK 설치는 안드로이드 기기에서만 지원됩니다.');
}
