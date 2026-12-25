import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kgka_music_hl/controllers/auth_controller.dart';
import 'package:kgka_music_hl/controllers/download_controller.dart';
import 'package:kgka_music_hl/controllers/local_music_controller.dart';
import 'package:kgka_music_hl/controllers/player_controller.dart';
import 'package:kgka_music_hl/controllers/theme_controller.dart';
import 'package:kgka_music_hl/core/api_client.dart';
import 'package:kgka_music_hl/services/cache_service.dart';
import 'package:kgka_music_hl/services/music_api.dart';
import 'package:kgka_music_hl/services/music_audio_handler.dart';
import 'package:kgka_music_hl/services/netease_daily_service.dart';
import 'package:kgka_music_hl/ui/pages/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_disk_store.dart';
import 'support/silent_audio_player.dart';

class _Downloads extends Fake implements DownloadController {}

class _LocalMusic extends Fake implements LocalMusicController {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await NeteaseDailyService.instance.clearCookie();
  });

  tearDown(() async {
    await NeteaseDailyService.instance.clearCookie();
  });

  Future<void> pumpHome(WidgetTester tester, VoidCallback onOpenDaily) async {
    final api = MusicApi(
      ApiClient(
        client: MockClient(
          (_) async => http.Response(
            '{}',
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );
    final cache = CacheService(store: NoDiskStore());
    final auth = AuthController(api, cache)..isRestoring = false;
    final theme = ThemeController();
    final player = PlayerController(
      MusicApi(ApiClient()),
      MusicAudioHandler(player: SilentAudioPlayer()),
    );
    addTearDown(() {
      player.cancelSleepTimer();
      player.dispose();
      auth.dispose();
      theme.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            api: api,
            auth: auth,
            player: player,
            cache: cache,
            theme: theme,
            downloads: _Downloads(),
            localMusic: _LocalMusic(),
            onOpenDailyRecommend: onOpenDaily,
          ),
        ),
      ),
    );
    await tester.pump();
    // 覆盖首页启动自动播放的 2s 延时检查，避免测试结束残留定时器。
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('未配置 Cookie 时首页日推入口仍常显，点击弹出配置弹窗', (tester) async {
    var opened = 0;
    await pumpHome(tester, () => opened++);

    expect(find.byTooltip('网易云日推 · 配置 Cookie'), findsOneWidget);
    await tester.tap(find.byTooltip('网易云日推 · 配置 Cookie'));
    await tester.pumpAndSettle();

    expect(find.text('网易云日推登录'), findsOneWidget);
    expect(find.text('手机扫码'), findsOneWidget);
    expect(find.text('手动粘贴'), findsOneWidget);
    expect(opened, 0);
  });

  testWidgets('已配置 Cookie 时点击日推入口直接打开日推页', (tester) async {
    await NeteaseDailyService.instance.saveCookie('MUSIC_U=stub');
    var opened = 0;
    await pumpHome(tester, () => opened++);

    expect(find.byTooltip('网易云日推'), findsOneWidget);
    await tester.tap(find.byTooltip('网易云日推'));
    await tester.pumpAndSettle();

    expect(opened, 1);
    expect(find.text('网易云日推 Cookie'), findsNothing);
  });
}
