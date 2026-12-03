import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Semantic version parsed from a pubspec version or GitHub release tag.
@immutable
class ParsedAppVersion implements Comparable<ParsedAppVersion> {
  const ParsedAppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.buildNumber,
  });

  final int major;
  final int minor;
  final int patch;
  final int? buildNumber;

  static final RegExp _pattern = RegExp(
    r'(\d+)\.(\d+)(?:\.(\d+))?(?:\+(\d+))?',
  );

  static ParsedAppVersion? tryParse(String raw) {
    final match = _pattern.firstMatch(raw.trim());
    if (match == null) return null;

    final major = int.tryParse(match.group(1) ?? '');
    final minor = int.tryParse(match.group(2) ?? '');
    final patch = match.group(3) != null ? int.tryParse(match.group(3)!) : 0;
    final buildNumber =
        match.group(4) != null ? int.tryParse(match.group(4)!) : null;

    if (major == null || minor == null || patch == null) return null;
    return ParsedAppVersion(
      major: major,
      minor: minor,
      patch: patch,
      buildNumber: buildNumber,
    );
  }

  String get display => '$major.$minor.$patch';

  @override
  int compareTo(ParsedAppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (buildNumber != null && other.buildNumber != null) {
      return buildNumber!.compareTo(other.buildNumber!);
    }
    return 0;
  }
}

bool isNewerReleaseVersion({
  required String latestTag,
  required String currentVersionName,
  int? currentBuildNumber,
}) {
  final latest = ParsedAppVersion.tryParse(latestTag);
  final current = ParsedAppVersion.tryParse(currentVersionName);
  if (latest == null || current == null) return false;

  final normalizedCurrent = ParsedAppVersion(
    major: current.major,
    minor: current.minor,
    patch: current.patch,
    buildNumber: current.buildNumber ?? currentBuildNumber,
  );
  return latest.compareTo(normalizedCurrent) > 0;
}

class ApkAssetSelection {
  const ApkAssetSelection({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

class AppReleaseInfo {
  const AppReleaseInfo({
    required this.tagName,
    required this.versionLabel,
    required this.releaseNotes,
    required this.assetName,
    required this.downloadUrl,
    required this.assetSizeBytes,
    required this.htmlUrl,
    this.checksumUrl,
  });

  final String tagName;
  final String versionLabel;
  final String releaseNotes;
  final String assetName;
  final String downloadUrl;
  final int assetSizeBytes;
  final String htmlUrl;
  final String? checksumUrl;
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.hasUpdate,
    required this.currentVersion,
    this.release,
  });

  final bool hasUpdate;
  final String currentVersion;
  final AppReleaseInfo? release;
}

enum ApkInstallStatus { launched, needsPermission }

class AppUpdateException implements Exception {
  const AppUpdateException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Checks GitHub Releases for newer Android APK builds and installs them in-app.
class AppUpdateService {
  AppUpdateService({
    required this.githubRepo,
    http.Client? httpClient,
    MethodChannel? channel,
  })  : _httpClient = httpClient ?? http.Client(),
        _channel = channel ??
            const MethodChannel('com.kitecatat.kitecatat_mobile/updater');

  final String githubRepo;
  final http.Client _httpClient;
  final MethodChannel _channel;

  static const Duration _timeout = Duration(seconds: 15);
  static const Set<String> _allowedDownloadHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'github-releases.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static bool isAllowedGithubDownloadUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    return _allowedDownloadHosts.contains(host);
  }

  /// Finds the matching `.sha256` checksum asset for [apkName] if published.
  static String? findChecksumAssetUrl(List<dynamic> assets, String apkName) {
    final expectedName = '${apkName.toLowerCase()}.sha256';
    for (final raw in assets) {
      if (raw is! Map) continue;
      final name = (raw['name']?.toString() ?? '').toLowerCase();
      final url = raw['browser_download_url']?.toString() ?? '';
      if (name == expectedName && isAllowedGithubDownloadUrl(url)) {
        return url;
      }
    }
    return null;
  }

  static final RegExp _sha256Pattern = RegExp(r'\b([a-fA-F0-9]{64})\b');

  static String? parseSha256Text(String raw) {
    final match = _sha256Pattern.firstMatch(raw.trim());
    return match?.group(1)?.toLowerCase();
  }

  /// Selects the best Android APK asset from a GitHub Release `assets` list.
  static ApkAssetSelection? selectApkAsset(List<dynamic> assets) {
    final candidates = <ApkAssetSelection>[];
    for (final raw in assets) {
      if (raw is! Map) continue;
      final name = raw['name']?.toString() ?? '';
      final url = raw['browser_download_url']?.toString() ?? '';
      final size = (raw['size'] as num?)?.toInt() ?? 0;
      if (!name.toLowerCase().endsWith('.apk')) continue;
      if (!isAllowedGithubDownloadUrl(url)) continue;
      candidates.add(
        ApkAssetSelection(name: name, downloadUrl: url, sizeBytes: size),
      );
    }

    if (candidates.isEmpty) return null;

    int scoreAsset(ApkAssetSelection asset) {
      final lower = asset.name.toLowerCase();
      var score = 0;
      if (lower.contains('release')) score += 4;
      if (lower.contains('arm64')) score += 3;
      if (lower.contains('kitecatat')) score += 2;
      if (lower.contains('debug') || lower.contains('profile')) score -= 5;
      return score;
    }

    candidates.sort((a, b) => scoreAsset(b).compareTo(scoreAsset(a)));
    return candidates.first;
  }

  Future<({String versionName, int versionCode})> getInstalledVersion() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getAppVersion',
      );
      final name = raw?['versionName']?.toString() ?? '1.0.0';
      final code = (raw?['versionCode'] as num?)?.toInt() ?? 1;
      return (versionName: name, versionCode: code);
    } catch (_) {
      return (versionName: '1.0.0', versionCode: 1);
    }
  }

  Future<AppReleaseInfo?> fetchLatestRelease() async {
    final cleanRepo = githubRepo.trim();
    if (!cleanRepo.contains('/')) return null;

    final uri = Uri.https('api.github.com', '/repos/$cleanRepo/releases/latest');
    final response = await _httpClient.get(
      uri,
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'kitecatat-mobile',
      },
    ).timeout(_timeout);

    if (response.statusCode == 404) {
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AppUpdateException(
        'Gagal memeriksa update (HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    if (decoded['draft'] == true || decoded['prerelease'] == true) {
      return null;
    }

    final tagName = decoded['tag_name']?.toString() ?? '';
    final parsed = ParsedAppVersion.tryParse(tagName);
    if (parsed == null) return null;

    final assets = decoded['assets'];
    if (assets is! List) return null;
    final apk = selectApkAsset(assets);
    if (apk == null) return null;
    final checksumUrl = findChecksumAssetUrl(assets, apk.name);

    return AppReleaseInfo(
      tagName: tagName,
      versionLabel: parsed.display,
      releaseNotes: (decoded['body']?.toString() ?? '').trim(),
      assetName: apk.name,
      downloadUrl: apk.downloadUrl,
      assetSizeBytes: apk.sizeBytes,
      htmlUrl: decoded['html_url']?.toString() ?? '',
      checksumUrl: checksumUrl,
    );
  }

  Future<AppUpdateCheckResult> checkForUpdate() async {
    final installed = await getInstalledVersion();
    final release = await fetchLatestRelease();
    if (release == null) {
      return AppUpdateCheckResult(
        hasUpdate: false,
        currentVersion: installed.versionName,
      );
    }

    final hasUpdate = isNewerReleaseVersion(
      latestTag: release.tagName,
      currentVersionName: installed.versionName,
      currentBuildNumber: installed.versionCode,
    );

    return AppUpdateCheckResult(
      hasUpdate: hasUpdate,
      currentVersion: installed.versionName,
      release: hasUpdate ? release : null,
    );
  }

  Future<http.StreamedResponse> _sendValidatedDownloadRequest(
    String initialUrl, {
    required Duration timeout,
  }) async {
    var currentUrl = initialUrl;
    const maxRedirects = 5;

    for (var hop = 0; hop <= maxRedirects; hop++) {
      if (!isAllowedGithubDownloadUrl(currentUrl)) {
        throw const AppUpdateException('URL unduhan rilis tidak valid.');
      }

      final request = http.Request('GET', Uri.parse(currentUrl))
        ..followRedirects = false
        ..headers['User-Agent'] = 'kitecatat-mobile';

      final response = await _httpClient.send(request).timeout(timeout);
      final isRedirect = response.statusCode >= 300 &&
          response.statusCode < 400 &&
          response.headers['location'] != null;

      if (!isRedirect) {
        return response;
      }

      // Drain redirect body before following.
      await response.stream.drain<void>();
      final location = response.headers['location']!;
      currentUrl = Uri.parse(currentUrl).resolve(location).toString();
    }

    throw const AppUpdateException('Terlalu banyak pengalihan saat mengunduh update.');
  }

  Future<String?> fetchExpectedSha256(AppReleaseInfo release) async {
    final checksumUrl = release.checksumUrl;
    if (checksumUrl == null || checksumUrl.isEmpty) return null;

    final response = await _sendValidatedDownloadRequest(
      checksumUrl,
      timeout: _timeout,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      throw AppUpdateException(
        'Gagal mengunduh checksum integritas (HTTP ${response.statusCode}).',
      );
    }

    final body = await response.stream.bytesToString();
    final hash = parseSha256Text(body);
    if (hash == null) {
      throw const AppUpdateException('Format checksum SHA-256 tidak valid.');
    }
    return hash;
  }

  Future<String> downloadApk(
    AppReleaseInfo release, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    if (!isAllowedGithubDownloadUrl(release.downloadUrl)) {
      throw const AppUpdateException('URL unduhan rilis tidak valid.');
    }

    final tempDir = await getTemporaryDirectory();
    final updatesDir = Directory('${tempDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    final targetFile = File('${updatesDir.path}/kitecatat-update.apk');
    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    final response = await _sendValidatedDownloadRequest(
      release.downloadUrl,
      timeout: const Duration(minutes: 3),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      throw AppUpdateException(
        'Gagal mengunduh APK (HTTP ${response.statusCode}).',
      );
    }

    final totalBytes = response.contentLength ?? release.assetSizeBytes;
    var receivedBytes = 0;
    final sink = targetFile.openWrite();

    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress?.call(receivedBytes, totalBytes);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    return targetFile.path;
  }

  Future<ApkInstallStatus> installApk(
    String filePath, {
    String? expectedSha256,
  }) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'installApk',
        {
          'filePath': filePath,
          if (expectedSha256 != null && expectedSha256.isNotEmpty)
            'expectedSha256': expectedSha256,
        },
      );
      if (result == 'needs_permission') {
        return ApkInstallStatus.needsPermission;
      }
      return ApkInstallStatus.launched;
    } on PlatformException catch (e) {
      throw AppUpdateException(e.message ?? 'Gagal membuka installer APK.');
    }
  }
}
