import 'dart:io';

/// Streams an APK download from [url] to [destinationPath] on native platforms,
/// cleaning older cached APKs in the same directory first.
Future<String> downloadApkFile({
  required String url,
  required String destinationDir,
  required String fileName,
  required void Function(int received, int total) onProgress,
  required bool Function() isCancelled,
}) async {
  final dir = Directory(destinationDir);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }

  // Clean up previously cached update APKs so device storage never bloats.
  try {
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.apk')) {
        await entity.delete();
      }
    }
  } catch (_) {}

  final destFile = File('${dir.path}/$fileName');
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 12)
    ..userAgent = 'PassportArcade-Updater';

  try {
    final request = await client.getUrl(Uri.parse(url));
    request.followRedirects = true;
    request.maxRedirects = 8;
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
    }

    final totalBytes = response.contentLength;
    var received = 0;
    final sink = destFile.openWrite();
    try {
      await for (final chunk in response) {
        if (isCancelled()) {
          await sink.close();
          if (await destFile.exists()) await destFile.delete();
          throw StateError('cancelled');
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, totalBytes);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return destFile.path;
  } finally {
    client.close(force: true);
  }
}
