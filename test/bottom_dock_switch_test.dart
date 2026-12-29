import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kunkun_music/controllers/auth_controller.dart';
import 'package:kunkun_music/controllers/download_controller.dart';
import 'package:kunkun_music/controllers/local_music_controller.dart';
import 'package:kunkun_music/controllers/player_controller.dart';
import 'package:kunkun_music/controllers/theme_controller.dart';
import 'package:kunkun_music/core/api_client.dart';
import 'package:kunkun_music/models/music_models.dart';
import 'package:kunkun_music/services/cache_service.dart';
import 'package:kunkun_music/services/download_service.dart';
import 'package:kunkun_music/services/music_api.dart';
import 'package:kunkun_music/ui/pages/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_disk_store.dart';

class _FakePlayer extends Fake with ChangeNotifier implements PlayerController {
  @override
  Song? currentSong;
  @override
  bool get isPlaying => false;
  @override
  bool get autoPlayOnStartupEnabled => false;
  @override
  bool get isPersonalFmActive => false;
  @override
  bool get isLoadingPersonalFm => false;
  @override
  Future<void> get settingsRestored async {}
  @override
  final positionNotifier = ValueNotifier(Duration.zero);
  @override
  Duration get duration => Duration.zero;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('底栏首页/我的创意切换钮无字直切并流畅翻转回切', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = ApiClient(
      client: MockClient((_) async {
        return http.Response('{"status":1,"data":[]}', 200);
      }),
    );
    addTearDown(client.close);
    final api = MusicApi(client);
    final cache = CacheService(store: NoDiskStore());
    final auth = AuthController(api, cache)..isRestoring = false;
    final player = _FakePlayer();
    final downloads = DownloadController(DownloadService(), api);
    final theme = ThemeController();
    final localMusic = LocalMusicController(autoInit: false);
    addTearDown(() async {
      downloads.dispose();
      theme.dispose();
      localMusic.dispose();
      auth.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6C5CE7)),
        ),
        home: AppShell(
          api: api,
          auth: auth,
          player: player,
          cache: cache,
          downloads: downloads,
          theme: theme,
          localMusic: localMusic,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // 首页时右下圆钮提示「我的」，点击后翻到「我的」，再点提示「首页」
    expect(find.byTooltip('我的'), findsOneWidget);
    expect(find.byTooltip('首页'), findsNothing);

    await tester.tap(find.byTooltip('我的'));
    await tester.pump(const Duration(milliseconds: 310));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byTooltip('首页'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('首页'));
    await tester.pump(const Duration(milliseconds: 310));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byTooltip('我的'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
