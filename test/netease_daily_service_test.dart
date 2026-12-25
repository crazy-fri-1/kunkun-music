import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kgka_music_hl/core/api_client.dart';
import 'package:kgka_music_hl/models/music_models.dart';
import 'package:kgka_music_hl/services/music_api.dart';
import 'package:kgka_music_hl/services/netease_daily_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

NeteaseDailySong _daily({
  int id = 1,
  String name = '晴天',
  List<String> artists = const ['周杰伦'],
  String album = '叶惠美',
  int durationMs = 269000,
}) =>
    NeteaseDailySong(
      id: id,
      name: name,
      artists: artists,
      album: album,
      picUrl: 'http://p1.music.126.net/a.jpg',
      durationMs: durationMs,
    );

Song _kugou({
  String title = '晴天',
  String artist = '周杰伦',
  String albumName = '叶惠美',
  int durationMs = 269000,
  String hash = 'abc',
}) =>
    Song(
      id: 'kg-$hash',
      title: title,
      artist: artist,
      hash: hash,
      albumName: albumName,
      duration: Duration(milliseconds: durationMs),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('日推 → 酷狗版权匹配', () {
    test('归一化歌名 + 歌手命中后选出时长/专辑最接近的候选', () {
      final matched = matchKugouSong(_daily(), [
        _kugou(hash: 'wrong-artist', artist: '其他歌手'),
        _kugou(hash: 'short', title: '晴天 (Live)', durationMs: 300000),
        _kugou(hash: 'best', title: '晴天（Live版）', durationMs: 269500),
      ]);
      expect(matched?.hash, 'best');
    });

    test('歌名不同或歌手不对一律不匹配，交由用户模糊搜索', () {
      expect(matchKugouSong(_daily(), [_kugou(title: '晴天雨天')]), isNull);
      expect(matchKugouSong(_daily(), [_kugou(artist: '林俊杰')]), isNull);
      expect(matchKugouSong(_daily(name: '晴天 (Live)'), [_kugou()])?.hash,
          'abc');
    });

    test('模糊关键词保留歌名与主歌手', () {
      expect(_daily(artists: const ['周杰伦', '费玉清']).fuzzyKeyword,
          '晴天 周杰伦');
    });
  });

  group('NeteaseDailyService', () {
    test('解析 /recommend/songs 的日推列表与推荐理由', () async {
      final service = NeteaseDailyService(
        client: ApiClient(
          client: MockClient((request) async {
            expect(request.url.path, '/recommend/songs');
            expect(request.url.queryParameters['cookie'], 'MUSIC_U=demo');
            return _json({
              'code': 200,
              'data': {
                'dailySongs': [
                  {
                    'id': 10,
                    'name': '晴天',
                    'ar': [{'name': '周杰伦'}],
                    'al': {'name': '叶惠美', 'picUrl': 'http://p1.music.126.net/a.jpg'},
                    'dt': 269000,
                  },
                ],
                'recommendReasons': [
                  {'songId': 10, 'reason': '超79%人播放'},
                ],
              },
            });
          }),
        ),
        prefs: await SharedPreferences.getInstance(),
      );

      final songs = await service.fetchDailySongs(cookieOverride: 'MUSIC_U=demo');
      expect(songs, hasLength(1));
      expect(songs.first.name, '晴天');
      expect(songs.first.artistLine, '周杰伦');
      expect(songs.first.album, '叶惠美');
      expect(songs.first.reason, '超79%人播放');
    });

    test('Cookie 失效时给出明确提示', () async {
      final service = NeteaseDailyService(
        client: ApiClient(
          client: MockClient((_) async => _json({'code': 301, 'msg': '需要登录'})),
        ),
        prefs: await SharedPreferences.getInstance(),
      );
      await expectLater(
        service.fetchDailySongs(cookieOverride: 'bad'),
        throwsA(
          isA<NeteaseDailyException>()
              .having((e) => e.invalidCookie, 'invalidCookie', isTrue),
        ),
      );
    });

    test('按日缓存匹配结果，Cookie 变化后不复用旧缓存', () async {
      final prefs = await SharedPreferences.getInstance();
      final service = NeteaseDailyService(
        client: ApiClient(client: MockClient((_) async => _json({}))),
        prefs: prefs,
      );
      await service.saveCookie('MUSIC_U=first');
      expect(service.hasCookie, isTrue);

      final entry = NeteaseDailyEntry(song: _daily(), match: _kugou());
      await service.saveCachedEntries([entry]);
      final cached = await service.loadCachedEntries();
      expect(cached, hasLength(1));
      expect(cached!.first.match?.hash, 'abc');

      await service.saveCookie('MUSIC_U=second');
      expect(await service.loadCachedEntries(), isNull);

      await service.clearCookie();
      expect(service.hasCookie, isFalse);
    });

    test('matchEntries 复用前一次匹配结果，不重复搜索', () async {
      final prefs = await SharedPreferences.getInstance();
      var searchCalls = 0;
      final api = MusicApi(
        ApiClient(
          client: MockClient((request) async {
            searchCalls++;
            return _json({
              'data': {
                'songs': [
                  {
                    'name': '晴天',
                    'singers': [{'name': '周杰伦'}],
                    'album': {'name': '叶惠美'},
                    '_duration': 269000,
                    'hash': 'abc',
                  },
                ],
              },
            });
          }),
        ),
      );
      final service = NeteaseDailyService(
        client: ApiClient(client: MockClient((_) async => _json({}))),
        prefs: prefs,
      );
      final songs = [_daily()];
      final previous = [
        NeteaseDailyEntry(song: songs.first, match: _kugou(hash: 'cached')),
      ];

      final result = await service.matchEntries(
        songs,
        api: api,
        previous: previous,
      );
      expect(result.first.match?.hash, 'cached');
      expect(searchCalls, 0);
    });
  });

  group('扫码登录', () {
    test('申请二维码 key、二维码图片并查询扫码状态', () async {
      final paths = <String>[];
      final client = ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          paths.add(path);
          if (path == '/login/qr/key') {
            return _json({'code': 200, 'data': {'unikey': 'uni-123'}});
          }
          if (path == '/login/qr/create') {
            expect(request.url.queryParameters['key'], 'uni-123');
            expect(request.url.queryParameters['qrimg'], 'true');
            return _json({
              'code': 200,
              'data': {'qrimg': 'data:image/png;base64,iVBORw0KGgo='},
            });
          }
          if (path == '/login/qr/check') {
            return _json({
              'code': 803,
              'message': '授权成功',
              'cookie': 'NMTID=abc; MUSIC_U=secret-token; __csrf=xyz',
            });
          }
          return _json({'code': 400});
        }),
      );
      final service = NeteaseDailyService(client: client);

      final key = await service.requestQrKey();
      final qrimg = await service.requestQrImage(key);
      final status = await service.checkQr(key);

      expect(paths, ['/login/qr/key', '/login/qr/create', '/login/qr/check']);
      expect(key, 'uni-123');
      expect(qrimg, 'data:image/png;base64,iVBORw0KGgo=');
      expect(status.code, 803);
      expect(
        NeteaseDailyService.extractMusicU(status.cookie ?? ''),
        'MUSIC_U=secret-token',
      );
    });

    test('提取不到 MUSIC_U 时保留原始 Cookie 串', () {
      expect(
        NeteaseDailyService.extractMusicU('  NMTID=abc; __csrf=xyz  '),
        'NMTID=abc; __csrf=xyz',
      );
    });
  });
}
