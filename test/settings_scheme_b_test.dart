import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kgka_music_hl/controllers/auth_controller.dart';
import 'package:kgka_music_hl/controllers/download_controller.dart';
import 'package:kgka_music_hl/controllers/player_controller.dart';
import 'package:kgka_music_hl/controllers/theme_controller.dart';
import 'package:kgka_music_hl/services/cache_service.dart';
import 'package:kgka_music_hl/services/download_service.dart';
import 'package:kgka_music_hl/services/music_api.dart';
import 'package:kgka_music_hl/services/music_audio_handler.dart';
import 'package:kgka_music_hl/core/api_client.dart';
import 'package:kgka_music_hl/ui/pages/settings_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_disk_store.dart';
import 'support/silent_audio_player.dart';

class _AllSupportedPlayer extends PlayerController {
  _AllSupportedPlayer(super.api, super.handler);

  @override
  bool get isAudioSessionControlsSupported => true;
  @override
  bool get isBluetoothLyricsSupported => true;
  @override
  bool get bluetoothLyricsEnabled => true;
  @override
  bool get isAudioEffectsSupported => true;
  @override
  bool get isKeepScreenOnSupported => true;
  @override
  bool get isDesktopLyricsSupported => true;
  @override
  bool get isDesktopLyricsStyleSupported => true;
  @override
  bool get desktopLyricsEnabled => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('方案 B 设置页全量条目保留且无布局溢出（$brightness）', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final client = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(client.close);
      final api = MusicApi(client);
      final auth = AuthController(api, CacheService(store: NoDiskStore()));
      addTearDown(auth.dispose);
      final player = _AllSupportedPlayer(
        api,
        MusicAudioHandler(player: SilentAudioPlayer()),
      );
      addTearDown(player.dispose);
      final downloadService = DownloadService();
      addTearDown(downloadService.dispose);
      final downloads = DownloadController(downloadService, api);
      addTearDown(downloads.dispose);
      final theme = ThemeController();
      addTearDown(theme.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: brightness,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF2B6DE5),
              brightness: brightness,
            ),
          ),
          home: Scaffold(
            body: SettingsPage(
              api: api,
              auth: auth,
              player: player,
              theme: theme,
              downloads: downloads,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      const expectedTitles = [
        '我的 VIP',
        '退出登录',
        '音质',
        '智能音质',
        '移动网络节省流量',
        '限制蓝牙音质',
        '启动时',
        '连接新音频设备自动播放',
        '车载蓝牙歌词',
        '蓝牙标题显示歌词',
        '音效',
        '音量均衡',
        '播放页面保持屏幕常亮',
        '增加听歌时长',
        '与其他应用同时播放',
        '桌面歌词',
        '歌词设置',
        '歌词延迟',
        '主题、字体与特效',
        '缓存管理',
        'API 服务器地址',
        '运行日志与诊断',
        '检查更新',
        '关于',
      ];

      for (final title in expectedTitles) {
        final finder = find.text(title);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }
        expect(finder, findsOneWidget, reason: '缺少设置项：$title');
        expect(tester.takeException(), isNull, reason: '布局异常：$title');
      }

      // 「检查更新」与「关于」已恢复，在上方 expectedTitles 中统一断言。

      // 退出登录仍走原确认弹窗。
      await tester.scrollUntilVisible(
        find.text('退出登录'),
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('退出登录'));
      await tester.pumpAndSettle();
      expect(find.text('确定要退出当前账号吗？'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
    }));
  }
}
