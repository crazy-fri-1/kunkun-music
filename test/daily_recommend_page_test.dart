import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kgka_music_hl/controllers/auth_controller.dart';
import 'package:kgka_music_hl/controllers/player_controller.dart';
import 'package:kgka_music_hl/controllers/theme_controller.dart';
import 'package:kgka_music_hl/core/api_client.dart';
import 'package:kgka_music_hl/models/music_models.dart';
import 'package:kgka_music_hl/services/cache_service.dart';
import 'package:kgka_music_hl/services/music_api.dart';
import 'package:kgka_music_hl/services/music_audio_handler.dart';
import 'package:kgka_music_hl/services/netease_daily_service.dart';
import 'package:kgka_music_hl/ui/pages/daily_recommend_page.dart';
import 'package:kgka_music_hl/ui/pages/search_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/no_disk_store.dart';
import 'support/silent_audio_player.dart';

class _FakeDailyService extends NeteaseDailyService {
  _FakeDailyService(SharedPreferences prefs, this.songs, this.matches)
      : super(
          client: ApiClient(
            client: MockClient((_) async =>
                http.Response('{}', 200, headers: {'content-type': 'application/json'})),
          ),
          prefs: prefs,
        );

  final List<NeteaseDailySong> songs;
  final Map<int, Song?> matches;
  NeteaseDailyException? error;

  @override
  Future<List<NeteaseDailySong>> fetchDailySongs({
    String? cookieOverride,
  }) async {
    if (error != null) throw error!;
    return songs;
  }

  @override
  Future<List<NeteaseDailyEntry>?> loadCachedEntries({
    String? cookieOverride,
  }) async =>
      null;

  @override
  Future<void> saveCachedEntries(
    List<NeteaseDailyEntry> entries, {
    String? cookieOverride,
  }) async {}

  @override
  Future<List<NeteaseDailyEntry>> matchEntries(
    List<NeteaseDailySong> songs, {
    required MusicApi api,
    List<NeteaseDailyEntry>? previous,
    void Function(int index, Song? match)? onEntry,
    int concurrency = 4,
  }) async {
    for (var i = 0; i < songs.length; i++) {
      onEntry?.call(i, matches[songs[i].id]);
    }
    return [
      for (final song in songs)
        NeteaseDailyEntry(song: song, match: matches[song.id]),
    ];
  }
}

Future<void> _openPage(
  WidgetTester tester, {
  required _FakeDailyService daily,
}) async {
  final api = MusicApi(
    ApiClient(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/search')) {
          return http.Response(
            jsonEncode({
              'data': {'songs': []},
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 200);
      }),
    ),
  );
  final player = PlayerController(
    MusicApi(ApiClient()),
    MusicAudioHandler(player: SilentAudioPlayer()),
  );
  final auth = AuthController(api, CacheService(store: NoDiskStore()));
  final theme = ThemeController();
  addTearDown(() {
    player.cancelSleepTimer();
    player.dispose();
    auth.dispose();
    theme.dispose();
  });

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DailyRecommendPage(
                    api: api,
                    auth: auth,
                    player: player,
                    dailyService: daily,
                  ),
                ),
              ),
              child: const Text('打开日推'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开日推'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('匹配曲目正常显示，未匹配置灰且点击带模糊关键词跳搜索', (
    tester,
  ) async {
    final daily = _FakeDailyService(
      await SharedPreferences.getInstance(),
      [
        const NeteaseDailySong(
          id: 1,
          name: '晴天',
          artists: ['周杰伦'],
          album: '叶惠美',
          picUrl: '',
          durationMs: 269000,
          reason: '超79%人播放',
        ),
        const NeteaseDailySong(
          id: 2,
          name: '冷门歌',
          artists: ['某歌手'],
          album: '某专辑',
          picUrl: '',
          durationMs: 200000,
        ),
      ],
      {
        1: Song(id: 'kg-1', title: '晴天', artist: '周杰伦', hash: 'h1'),
        2: null,
      },
    );

    await _openPage(tester, daily: daily);

    expect(find.text('网易云日推'), findsOneWidget);
    expect(find.text('已匹配酷狗版权 1/2 首 · 灰色曲目可点去搜索'), findsOneWidget);
    expect(find.text('超79%人播放'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline_rounded), findsOneWidget);

    final greyRow = find.ancestor(
      of: find.text('冷门歌'),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(greyRow).opacity, 0.55);

    await tester.tap(find.text('去搜索'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchPage), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, contains('冷门歌'));
    expect(field.controller?.text, contains('某歌手'));
  });

  testWidgets('Cookie 失效时提示去设置 Cookie', (tester) async {
    final daily = _FakeDailyService(
      await SharedPreferences.getInstance(),
      const [],
      const {},
    )..error = const NeteaseDailyException(
        '网易云 Cookie 已失效，请到设置中重新填写',
        invalidCookie: true,
      );

    await _openPage(tester, daily: daily);
    expect(find.text('网易云 Cookie 已失效，请到设置中重新填写'), findsOneWidget);
    expect(find.text('去设置 Cookie'), findsOneWidget);
  });
}
