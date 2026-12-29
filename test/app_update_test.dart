import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kgka_music_hl/config/app_config.dart';
import 'package:kgka_music_hl/controllers/auth_controller.dart';
import 'package:kgka_music_hl/controllers/player_controller.dart';
import 'package:kgka_music_hl/controllers/theme_controller.dart';
import 'package:kgka_music_hl/core/api_client.dart';
import 'package:kgka_music_hl/models/app_version.dart';
import 'package:kgka_music_hl/services/app_update_service.dart';
import 'package:kgka_music_hl/services/cache_service.dart';
import 'package:kgka_music_hl/services/music_api.dart';
import 'package:kgka_music_hl/services/music_audio_handler.dart';
import 'package:kgka_music_hl/ui/pages/about_page.dart';
import 'package:kgka_music_hl/ui/pages/settings_page.dart';
import 'package:kgka_music_hl/ui/widgets/toast.dart';

import 'support/no_disk_store.dart';
import 'support/silent_audio_player.dart';

const androidVariant = TargetPlatformVariant(<TargetPlatform>{
  TargetPlatform.android,
});

Map<String, dynamic> releaseJson({
  String tag = 'v9.9.9',
  String body = '- 修复若干问题\n- 优化首页体验',
  bool withApk = true,
  String? sha256,
  int assetSize = 1024,
}) {
  return {
    'tag_name': tag,
    'name': tag,
    'body': body,
    'html_url': 'https://github.com/crazy-fri-1/kunkun-music/releases/tag/$tag',
    'published_at': '2026-12-28T08:00:00Z',
    'assets': [
      {
        'name': 'checksums.txt',
        'browser_download_url':
            'https://github.com/crazy-fri-1/kunkun-music/releases/download/$tag/checksums.txt',
        'size': 100,
      },
      if (withApk)
        {
          'name': 'app-release.apk',
          'browser_download_url':
              'https://github.com/crazy-fri-1/kunkun-music/releases/download/$tag/app-release.apk',
          'size': assetSize,
          if (sha256 != null) 'digest': 'sha256:$sha256',
        },
    ],
  };
}

class _BytesHttpClientAdapter implements HttpClientAdapter {
  _BytesHttpClientAdapter(this.bytes);

  final List<int> bytes;
  int fetchCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    fetchCount++;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return ResponseBody.fromBytes(
      Uint8List.fromList(bytes),
      200,
      headers: {
        Headers.contentLengthHeader: [bytes.length.toString()],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('版本号语义比较', () {
    test('compareAppVersions 正确处理版本高低与前缀', () {
      expect(compareAppVersions('5.0.1', '5.0.0'), greaterThan(0));
      expect(compareAppVersions('v5.10.0', '5.2.0'), greaterThan(0));
      expect(compareAppVersions('v5.0.0', '5.0'), 0);
      expect(compareAppVersions('v5.0.0+501', '5.0.0'), 0);
      expect(compareAppVersions('5.0.0', '5.0.1'), lessThan(0));
      expect(compareAppVersions('5.1.0-beta', '5.1.0'), lessThan(0));
    });

    test('normalizeAppVersionName 去掉 v 与 build 号', () {
      expect(normalizeAppVersionName('v5.0.1+510'), '5.0.1');
      expect(normalizeAppVersionName('V5.1.0'), '5.1.0');
      expect(normalizeAppVersionName('5.2.0'), '5.2.0');
    });
  });

  group('GitHub Release 模型解析', () {
    test('解析 APK 附件、更新说明、强制更新标记与 SHA-256', () {
      final digest = 'a' * 64;
      // 动态取比当前 AppConfig.appVersion 更高的版本，兼容 CI 先执行
      // auto_version.sh 自动递增版本号（如 5.0.0 -> 5.0.1）的场景。
      final parts = AppConfig.appVersion.split('.').map(int.parse).toList();
      final nextVersion = '${parts[0]}.${parts[1]}.${parts[2] + 1}';
      final info = AppVersionInfo.fromGitHubRelease(
        releaseJson(
          tag: 'v$nextVersion',
          body: '- 新增应用内检查更新\n<!-- force-update -->',
          sha256: digest.toUpperCase(),
        ),
      );
      expect(info.versionName, nextVersion);
      expect(info.tagName, 'v$nextVersion');
      expect(info.assetName, 'app-release.apk');
      expect(info.hasDirectApkDownload, isTrue);
      expect(info.downloadUrl, info.apkDownloadUrl);
      expect(info.apkDownloadUrl, contains('app-release.apk'));
      expect(info.sha256, digest);
      expect(info.forceUpdate, isTrue);
      expect(info.updateContent.contains('force-update'), isFalse);
      expect(info.isNewerThanCurrent, isTrue);
    });

    test('当前版本或更低版本不视为新版本', () {
      final info = AppVersionInfo.fromGitHubRelease(
        releaseJson(tag: 'v${AppConfig.appVersion}'),
      );
      expect(info.isNewerThanCurrent, isFalse);
    });

    test('没有 APK 附件时回退到 Release 网页地址', () {
      final info = AppVersionInfo.fromGitHubRelease(
        releaseJson(withApk: false),
      );
      expect(info.hasDirectApkDownload, isFalse);
      expect(info.downloadUrl, info.releasePageUrl);
      expect(info.releasePageUrl, startsWith('https://github.com/crazy-fri-1/'));
    });
  });

  group('AppUpdateService 手动检查', () {
    void mockAndroidPlatform() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
    }

    test('构造服务不发起网络请求，只有手动调用 checkForUpdate 才请求 GitHub', () async {
      mockAndroidPlatform();
      var calls = 0;
      final client = MockClient((req) async {
        calls++;
        expect(req.url.host, 'api.github.com');
        expect(req.url.path, '/repos/crazy-fri-1/kunkun-music/releases/latest');
        return http.Response.bytes(
          utf8.encode(jsonEncode(releaseJson())),
          200,
        );
      });
      final service = AppUpdateService(httpClient: client);
      addTearDown(service.dispose);

      expect(calls, 0, reason: '未手动触发时绝不应自动请求检查更新');
      final result = await service.checkForUpdate();
      expect(calls, 1);
      expect(result.status, AppUpdateStatus.updateAvailable);
      expect(result.version?.versionName, '9.9.9');
    });

    test('最新版本与本地一致时返回 upToDate', () async {
      mockAndroidPlatform();
      final client = MockClient((req) async {
        return http.Response.bytes(
          utf8.encode(jsonEncode(releaseJson(tag: 'v${AppConfig.appVersion}'))),
          200,
        );
      });
      final service = AppUpdateService(httpClient: client);
      addTearDown(service.dispose);
      final result = await service.checkForUpdate();
      expect(result.status, AppUpdateStatus.upToDate);
    });

    test('仓库没有 Release（404）时返回 noRelease', () async {
      mockAndroidPlatform();
      final client = MockClient((_) async => http.Response('Not Found', 404));
      final service = AppUpdateService(httpClient: client);
      addTearDown(service.dispose);
      final result = await service.checkForUpdate();
      expect(result.status, AppUpdateStatus.noRelease);
    });

    test('限流（403）抛出中文可读 AppUpdateException', () async {
      mockAndroidPlatform();
      final client = MockClient((_) async => http.Response('rate limit', 403));
      final service = AppUpdateService(httpClient: client);
      addTearDown(service.dispose);
      await expectLater(
        service.checkForUpdate(),
        throwsA(isA<AppUpdateException>()),
      );
    });

    test('版本比较优先使用原生返回的真实已安装 versionName', () async {
      mockAndroidPlatform();
      const channelName = 'kgka_music_hl/app_update_version_test';
      const channel = MethodChannel(channelName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getInstalledVersionName') return '5.0.1';
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final client = MockClient((_) async => http.Response.bytes(
        utf8.encode(jsonEncode(releaseJson(tag: 'v5.0.1'))),
        200,
      ));
      final service = AppUpdateService(httpClient: client, channel: channel);
      addTearDown(service.dispose);
      final result = await service.checkForUpdate();
      expect(result.status, AppUpdateStatus.upToDate);
      expect(result.currentVersionName, '5.0.1');
    });
  });

  group('安装包下载与原生安装通道', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('kunkun_update_test_');
    });
    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('下载 APK 校验 SHA-256 成功并复用本地已下载文件', () async {
      final bytes = utf8.encode('fake apk bytes for test');
      final hash = sha256.convert(bytes).toString();
      final adapter = _BytesHttpClientAdapter(bytes);
      final dio = Dio()..httpClientAdapter = adapter;
      final version = AppVersionInfo.fromGitHubRelease(
        releaseJson(sha256: hash, assetSize: bytes.length),
      );

      final service = AppUpdateService(
        dio: dio,
        cacheDirectoryProvider: () async => tempDir,
      );
      addTearDown(service.dispose);

      var progressCalled = false;
      final file1 = await service.downloadUpdatePackage(
        version,
        onProgress: (r, t) => progressCalled = true,
      );
      expect(file1.existsSync(), isTrue);
      expect(await file1.readAsBytes(), bytes);
      expect(progressCalled, isTrue);
      expect(adapter.fetchCount, 1);

      // 第二次下载直接复用已验证文件，不再发网络请求。
      final file2 = await service.downloadUpdatePackage(version);
      expect(file2.path, file1.path);
      expect(adapter.fetchCount, 1);
    });

    test('SHA-256 不一致时删除临时文件并报错', () async {
      final adapter = _BytesHttpClientAdapter(utf8.encode('tampered content'));
      final dio = Dio()..httpClientAdapter = adapter;
      final version = AppVersionInfo(
        platform: 'android',
        versionName: '9.9.9',
        versionCode: 0,
        updateContent: '',
        downloadUrl: '',
        forceUpdate: false,
        apkDownloadUrl: 'https://example.com/app.apk',
        assetName: 'app-release.apk',
        sha256: '0' * 64,
      );
      final service = AppUpdateService(
        dio: dio,
        cacheDirectoryProvider: () async => tempDir,
      );
      addTearDown(service.dispose);

      await expectLater(
        service.downloadUpdatePackage(version),
        throwsA(isA<AppUpdateException>()),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final files = Directory('${tempDir.path}/updates').existsSync()
          ? Directory('${tempDir.path}/updates').listSync()
          : <FileSystemEntity>[];
      expect(files, isEmpty, reason: '校验失败不应残留 .part 或损坏安装包');
    });

    test('installApk 通过 MethodChannel 传递路径并映射权限异常', () async {
      const channelName = 'kgka_music_hl/app_update_test';
      const channel = MethodChannel(channelName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      String? receivedPath;
      var simulatePermissionDenied = false;

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'installApk') {
          receivedPath = (call.arguments as Map)['path'] as String?;
          if (simulatePermissionDenied) {
            throw PlatformException(
              code: 'INSTALL_PERMISSION_REQUIRED',
              message: '请先允许安装未知来源应用',
            );
          }
          return true;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final service = AppUpdateService(channel: channel);
      addTearDown(service.dispose);

      await service.installApk('/tmp/test.apk');
      expect(receivedPath, '/tmp/test.apk');

      simulatePermissionDenied = true;
      await expectLater(
        service.installApk('/tmp/test.apk'),
        throwsA(isA<AppInstallPermissionException>()),
      );
    });
  });

  group('关于页与设置入口', () {
    testWidgets('AboutPage 展示当前项目信息、作者 crazy-fri-1 与更新日志', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final theme = ThemeController();
      addTearDown(theme.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: AboutPage(
            changelogLoader: () async =>
                '## v${AppConfig.appVersion} - 2026-12-28\n\n- 当前新布局与功能说明\n',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('关于'), findsWidgets);
      expect(find.text('crazy-fri-1'), findsOneWidget);
      expect(find.text('crazy-fri-1/kunkun-music'), findsOneWidget);
      expect(find.text('版本 ${AppConfig.appVersion}'), findsOneWidget);
      expect(find.text('更新日志'), findsOneWidget);
      expect(
        find.textContaining('当前新布局与功能说明', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('小埋'), findsNothing);
      expect(find.textContaining('umr-xiaomai'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: androidVariant);

    testWidgets('设置页可进入关于页，手动点击检查更新后弹出新版本对话框', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      var githubCalls = 0;
      final httpClient = MockClient((_) async {
        githubCalls++;
        return http.Response.bytes(
          utf8.encode(jsonEncode(releaseJson(body: '- 这是最新版本更新内容'))),
          200,
        );
      });
      final updateService = AppUpdateService(httpClient: httpClient);
      addTearDown(updateService.dispose);
      const updateChannel = MethodChannel(AppUpdateService.channelName);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(updateChannel, (call) async {
        if (call.method == 'getInstalledVersionName') {
          return AppConfig.appVersion;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(updateChannel, null));

      final client = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(client.close);
      final api = MusicApi(client);
      final auth = AuthController(api, CacheService(store: NoDiskStore()));
      addTearDown(auth.dispose);
      final player = PlayerController(
        api,
        MusicAudioHandler(player: SilentAudioPlayer()),
      );
      addTearDown(player.dispose);
      final theme = ThemeController();
      addTearDown(theme.dispose);

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: Toast.navigatorKey,
          home: Scaffold(
            body: SettingsPage(
              api: api,
              auth: auth,
              player: player,
              theme: theme,
              updateService: updateService,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final updateTile = find.text('检查更新');
      await tester.scrollUntilVisible(
        updateTile,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(githubCalls, 0, reason: '仅展示设置项时不触发网络检查');

      await tester.tap(updateTile);
      await tester.pumpAndSettle();

      expect(githubCalls, 1);
      expect(find.text('发现新版本 9.9.9'), findsOneWidget);
      expect(
        find.textContaining('这是最新版本更新内容', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('立即更新'), findsOneWidget);
      expect(find.text('浏览器下载'), findsOneWidget);

      await tester.tap(find.text('以后再说'));
      await tester.pumpAndSettle();

      // 关于页入口跳转
      final aboutTile = find.text('关于');
      await tester.scrollUntilVisible(
        aboutTile,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(aboutTile);
      await tester.pumpAndSettle();

      expect(find.text('GitHub 仓库'), findsOneWidget);
      expect(find.text('crazy-fri-1/kunkun-music'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: androidVariant);
  });
}
