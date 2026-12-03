import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kitecatat_mobile/core/theme/app_theme.dart';
import 'package:kitecatat_mobile/core/update/app_update_dialog.dart';
import 'package:kitecatat_mobile/core/update/app_update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppUpdateService', () {
    test('compares semantic versions and build numbers accurately', () {
      expect(
        isNewerReleaseVersion(
          latestTag: 'mobile-v1.1.0',
          currentVersionName: '1.0.0',
          currentBuildNumber: 1,
        ),
        isTrue,
      );
      expect(
        isNewerReleaseVersion(
          latestTag: 'v1.0.0+2',
          currentVersionName: '1.0.0',
          currentBuildNumber: 1,
        ),
        isTrue,
      );
      expect(
        isNewerReleaseVersion(
          latestTag: 'v1.0.0',
          currentVersionName: '1.0.0',
          currentBuildNumber: 1,
        ),
        isFalse,
      );
      expect(
        isNewerReleaseVersion(
          latestTag: 'v0.9.9',
          currentVersionName: '1.0.0',
        ),
        isFalse,
      );
    });

    test('selects release APK over debug/profile and enforces HTTPS GitHub hosts', () {
      final selected = AppUpdateService.selectApkAsset([
        {
          'name': 'app-debug.apk',
          'browser_download_url':
              'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/v1.1.0/app-debug.apk',
          'size': 80000000,
        },
        {
          'name': 'kitecatat-v1.1.0-release.apk',
          'browser_download_url':
              'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/v1.1.0/kitecatat-v1.1.0-release.apk',
          'size': 25000000,
        },
        {
          'name': 'malicious.apk',
          'browser_download_url': 'http://evil.example.com/malicious.apk',
          'size': 1000,
        },
      ]);

      expect(selected?.name, 'kitecatat-v1.1.0-release.apk');
      expect(
        AppUpdateService.isAllowedGithubDownloadUrl('http://github.com/a.apk'),
        isFalse,
      );
      expect(
        AppUpdateService.isAllowedGithubDownloadUrl('https://evil.com/a.apk'),
        isFalse,
      );
      expect(
        AppUpdateService.isAllowedGithubDownloadUrl(
          'https://raw.githubusercontent.com/evil/repo/main/a.apk',
        ),
        isFalse,
      );
      expect(
        AppUpdateService.parseSha256Text(
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  kitecatat-v1.1.0-release.apk',
        ),
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      );
    });

    test('checkForUpdate returns release info when GitHub has newer version', () async {
      const channel = MethodChannel('test.updater.channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getAppVersion') {
          return {'versionName': '1.0.0', 'versionCode': 1};
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.github.com/repos/stevenzektyramadhan/expense-tracker/releases/latest',
        );
        return http.Response(
          jsonEncode({
            'tag_name': 'mobile-v1.2.0',
            'body': '- Tambah periode semester\n- Optimasi performa',
            'html_url': 'https://github.com/stevenzektyramadhan/expense-tracker/releases/tag/mobile-v1.2.0',
            'draft': false,
            'prerelease': false,
            'assets': [
              {
                'name': 'kitecatat-mobile-v1.2.0-release.apk',
                'browser_download_url':
                    'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/mobile-v1.2.0/kitecatat-mobile-v1.2.0-release.apk',
                'size': 24 * 1024 * 1024,
              },
              {
                'name': 'kitecatat-mobile-v1.2.0-release.apk.sha256',
                'browser_download_url':
                    'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/mobile-v1.2.0/kitecatat-mobile-v1.2.0-release.apk.sha256',
                'size': 102,
              },
            ],
          }),
          200,
        );
      });

      final service = AppUpdateService(
        githubRepo: 'stevenzektyramadhan/expense-tracker',
        httpClient: client,
        channel: channel,
      );

      final result = await service.checkForUpdate();
      expect(result.hasUpdate, isTrue);
      expect(result.currentVersion, '1.0.0');
      expect(result.release?.versionLabel, '1.2.0');
      expect(result.release?.assetName, 'kitecatat-mobile-v1.2.0-release.apk');
      expect(
        result.release?.checksumUrl,
        'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/mobile-v1.2.0/kitecatat-mobile-v1.2.0-release.apk.sha256',
      );
    });
  });

  testWidgets('AppUpdateDialog renders version transition and triggers install', (tester) async {
    final fakeService = _FakeAppUpdateService();
    const release = AppReleaseInfo(
      tagName: 'mobile-v1.2.0',
      versionLabel: '1.2.0',
      releaseNotes: 'Perbaikan performa & periode semester.',
      assetName: 'kitecatat-mobile-v1.2.0-release.apk',
      downloadUrl:
          'https://github.com/stevenzektyramadhan/expense-tracker/releases/download/mobile-v1.2.0/kitecatat-mobile-v1.2.0-release.apk',
      assetSizeBytes: 25 * 1024 * 1024,
      htmlUrl: 'https://github.com/stevenzektyramadhan/expense-tracker/releases/tag/mobile-v1.2.0',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showAppUpdateDialog(
                  context,
                  updateService: fakeService,
                  release: release,
                  currentVersion: '1.0.0',
                ),
                child: const Text('Buka Update'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Update'));
    await tester.pumpAndSettle();

    expect(find.text('Pembaruan Tersedia'), findsOneWidget);
    expect(find.text('v1.0.0 → v1.2.0'), findsOneWidget);
    expect(find.text('25.0 MB'), findsOneWidget);
    expect(find.text('Perbaikan performa & periode semester.'), findsOneWidget);

    await tester.tap(find.text('Unduh & Pasang'));
    await tester.pumpAndSettle();

    expect(fakeService.downloaded, isTrue);
    expect(fakeService.installedPath, '/tmp/kitecatat-update.apk');
    expect(find.text('Pembaruan Tersedia'), findsNothing);
  });
}

class _FakeAppUpdateService extends AppUpdateService {
  _FakeAppUpdateService()
      : super(githubRepo: 'stevenzektyramadhan/expense-tracker');

  bool downloaded = false;
  String? installedPath;

  @override
  Future<String> downloadApk(
    AppReleaseInfo release, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    downloaded = true;
    onProgress?.call(release.assetSizeBytes, release.assetSizeBytes);
    return '/tmp/kitecatat-update.apk';
  }

  @override
  Future<ApkInstallStatus> installApk(
    String filePath, {
    String? expectedSha256,
  }) async {
    installedPath = filePath;
    return ApkInstallStatus.launched;
  }
}
