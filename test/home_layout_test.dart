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
import 'package:kunkun_music/services/music_audio_handler.dart';
import 'package:kunkun_music/ui/pages/home_page.dart';
import 'package:kunkun_music/ui/widgets/ud_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_disk_store.dart';
import 'support/silent_audio_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('首页推荐区只保留统一标题的每日推荐与推荐歌单，移除指定模块并保留顶部间距', (tester) async {
    final client = ApiClient(
      client: MockClient((req) async {
        return http.Response('{"status":1,"data":[]}', 200);
      }),
    );
    addTearDown(client.close);
    final api = MusicApi(client);
    final cache = CacheService(store: NoDiskStore());
    final auth = AuthController(api, cache)..isRestoring = false;
    auth.session = LoginSession(token: 't', userId: 'u-home');
    final handler = MusicAudioHandler(player: SilentAudioPlayer());
    final player = PlayerController(api, handler);
    final theme = ThemeController();
    final downloads = DownloadController(DownloadService(), api);
    final localMusic = LocalMusicController(autoInit: false);
    addTearDown(() async {
      player.dispose();
      theme.dispose();
      downloads.dispose();
      localMusic.dispose();
      auth.dispose();
    });

    const songs = [
      Song(id: '1', title: '秋天的海', artist: '苏慧伦', hash: 'h1'),
      Song(id: '2', title: '空窗', artist: '王源', hash: 'h2'),
      Song(id: '3', title: '带走', artist: '周深', hash: 'h3'),
    ];
    const playlists = [
      PlaylistSummary(id: 'p1', title: '粤语怀旧精选', songCount: 88),
      PlaylistSummary(id: 'p2', title: '通勤轻音乐', songCount: 120),
    ];
    await cache.write('cache_home', {
      'userId': 'u-home',
      'daily': const DailyRecommend(title: '每日推荐', songs: songs).toCache(),
      'playlists': playlists.map((p) => p.toCache()).toList(),
      'albums': const [],
      'topSongs': songs.map((s) => s.toCache()).toList(),
      'topAlbums': const [],
      'recommendedSongCards': const [],
    });

    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(
            api: api,
            auth: auth,
            player: player,
            cache: cache,
            theme: theme,
            downloads: downloads,
            localMusic: localMusic,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final discoveryTitle = tester.widget<Text>(find.text('每日推荐'));
    final playlistTitle = tester.widget<Text>(find.text('推荐歌单'));
    expect(discoveryTitle.style?.fontSize, 18);
    expect(playlistTitle.style?.fontSize, 18);
    expect(discoveryTitle.style?.fontWeight, playlistTitle.style?.fontWeight);
    expect(find.text('潮流尝鲜'), findsNothing);

    // 每日推荐标题与顶部图标栏之间保留充足呼吸留白
    final topButtonsBottom = tester.getBottomLeft(find.byTooltip('排行榜')).dy;
    final dailyTitleTop = tester.getTopLeft(find.text('每日推荐')).dy;
    expect(dailyTitleTop - topButtonsBottom, greaterThanOrEqualTo(24));

    // SHEN 横幅不再出现：歌单标题只出现在推荐歌单卡片中一次
    expect(find.text('粤语怀旧精选'), findsOneWidget);
    // 推荐歌单无右侧展开/查看全部；每日推荐自己的查看全部保留
    expect(find.text('展开全部'), findsNothing);
    expect(find.text('查看全部'), findsOneWidget);
    expect(find.text('新歌速递'), findsNothing);
    expect(find.text('新碟上架'), findsNothing);
    // 顶部功能栏使用统一 AppIcon
    expect(find.byType(AppIcon), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
  });
}
