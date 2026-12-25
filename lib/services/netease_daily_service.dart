import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../core/api_client.dart';
import '../models/music_models.dart';
import 'music_api.dart';

/// 网易云日推服务。
///
/// 只做两件事：
/// 1. 用用户自己配置的网易云 Cookie 请求 `/recommend/songs`，拿到个人日推；
/// 2. 把日推曲目按「归一化歌名 + 歌手 + 时长/专辑」保守匹配到酷狗曲库，
///    匹配成功的直接交给现有酷狗播放链路，匹配不到的在界面置灰并引导模糊搜索。
///
/// Cookie 仅保存在本机 SharedPreferences，不上传、不绕过任何会员权限。
class NeteaseDailyException implements Exception {
  const NeteaseDailyException(this.message, {this.invalidCookie = false});

  final String message;
  final bool invalidCookie;

  @override
  String toString() => 'NeteaseDailyException: $message';
}

class NeteaseDailySong {
  const NeteaseDailySong({
    required this.id,
    required this.name,
    required this.artists,
    required this.album,
    required this.picUrl,
    required this.durationMs,
    this.reason,
  });

  final int id;
  final String name;
  final List<String> artists;
  final String album;
  final String picUrl;
  final int durationMs;
  final String? reason;

  String get artistLine => artists.join(' / ');

  /// 未匹配时带到搜索页的模糊关键词。
  String get fuzzyKeyword => '$name ${artists.isEmpty ? '' : artists.first}'.trim();

  Map<String, dynamic> toCache() => {
        'id': id,
        'name': name,
        'artists': artists,
        'album': album,
        'picUrl': picUrl,
        'durationMs': durationMs,
        if (reason != null && reason!.isNotEmpty) 'reason': reason,
      };

  factory NeteaseDailySong.fromCache(Map<String, dynamic> json) {
    return NeteaseDailySong(
      id: asInt(json['id']) ?? 0,
      name: asString(json['name']) ?? '',
      artists: (json['artists'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      album: asString(json['album']) ?? '',
      picUrl: asString(json['picUrl']) ?? '',
      durationMs: asInt(json['durationMs']) ?? 0,
      reason: asString(json['reason']),
    );
  }
}

class NeteaseDailyEntry {
  const NeteaseDailyEntry({required this.song, required this.match});

  final NeteaseDailySong song;

  /// 非 null 表示已匹配到酷狗歌曲，可直接播放；null 表示酷狗暂无版权/未匹配。
  final Song? match;

  Map<String, dynamic> toCache() => {
        'song': song.toCache(),
        if (match != null) 'match': match!.toCache(),
      };

  factory NeteaseDailyEntry.fromCache(Map<String, dynamic> json) {
    return NeteaseDailyEntry(
      song: NeteaseDailySong.fromCache(asMap(json['song'])),
      match: json['match'] is Map<String, dynamic>
          ? Song.fromCache(json['match'] as Map<String, dynamic>)
          : null,
    );
  }
}

/// 归一化歌名：去首尾空白、大小写、全半角空格，去掉括号内的版本后缀。
String normalizeDailyTitle(String raw) {
  var text = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  text = text.replaceAll(RegExp(r'[（(][^）)]*[）)]'), ' ');
  return text.replaceAll(RegExp(r'\s+'), '').trim();
}

String _normalizeArtist(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

List<String> _candidateArtists(Song song) {
  final result = <String>[
    if (song.artist.isNotEmpty) _normalizeArtist(song.artist),
    for (final artist in song.artists)
      if (artist.name.isNotEmpty) _normalizeArtist(artist.name),
  ];
  return result.where((e) => e.isNotEmpty).toSet().toList();
}

/// 保守匹配：歌名归一化后必须完全一致且至少有一位歌手对上，
/// 再用专辑名与时长差做排序；不满足硬条件一律返回 null（交给用户模糊搜索）。
@visibleForTesting
Song? matchKugouSong(NeteaseDailySong daily, List<Song> candidates) {
  final targetTitle = normalizeDailyTitle(daily.name);
  if (targetTitle.isEmpty) return null;
  final targetArtists = daily.artists.map(_normalizeArtist).toList();
  final targetAlbum = _normalizeArtist(daily.album);

  Song? best;
  var bestScore = -1.0;
  for (final candidate in candidates) {
    if (normalizeDailyTitle(candidate.title) != targetTitle) continue;
    final candidateArtists = _candidateArtists(candidate);
    final artistHit = targetArtists.any((target) {
      if (target.isEmpty) return false;
      return candidateArtists.any(
        (c) => c.contains(target) || target.contains(c),
      );
    });
    if (!artistHit) continue;

    var score = 100.0;
    if (targetAlbum.isNotEmpty &&
        _normalizeArtist(candidate.albumName ?? '') == targetAlbum) {
      score += 15;
    }
    if (daily.durationMs > 0 && candidate.duration != null) {
      final diffMs =
          (daily.durationMs - candidate.duration!.inMilliseconds).abs();
      if (diffMs <= 3000) {
        score += 20;
      } else if (diffMs <= 10000) {
        score += 5;
      } else {
        score -= 20;
      }
    }
    if (score > bestScore) {
      bestScore = score;
      best = candidate;
    }
  }
  return best;
}

class NeteaseDailyService {
  NeteaseDailyService({ApiClient? client, SharedPreferences? prefs})
      : _client = client ?? ApiClient(),
        _prefs = prefs;

  static final instance = NeteaseDailyService();

  static const _cookieKey = 'settings.netease_cookie';
  static const _cachePrefix = 'netease_daily_match_v1_';

  final ApiClient _client;
  SharedPreferences? _prefs;
  final ValueNotifier<String?> cookieNotifier = ValueNotifier<String?>(null);

  String? get cookie => cookieNotifier.value;
  bool get hasCookie => (cookie ?? '').trim().isNotEmpty;

  Future<SharedPreferences> get _sharedPrefs async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> load() async {
    final prefs = await _sharedPrefs;
    final stored = prefs.getString(_cookieKey)?.trim();
    cookieNotifier.value = (stored != null && stored.isNotEmpty) ? stored : null;
  }

  Future<void> saveCookie(String raw) async {
    final trimmed = raw.trim();
    final prefs = await _sharedPrefs;
    if (trimmed.isEmpty) {
      await prefs.remove(_cookieKey);
    } else {
      await prefs.setString(_cookieKey, trimmed);
    }
    // Cookie 变了，旧账号的匹配缓存不能复用。
    await _removeTodayCache();
    cookieNotifier.value = trimmed.isEmpty ? null : trimmed;
  }

  Future<void> clearCookie() => saveCookie('');

  Future<void> _removeTodayCache() async {
    final prefs = await _sharedPrefs;
    await prefs.remove('$_cachePrefix${_todayKey()}');
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// 请求个人日推。
  Future<List<NeteaseDailySong>> fetchDailySongs({String? cookieOverride}) async {
    final effectiveCookie = (cookieOverride ?? cookie)?.trim();
    if (effectiveCookie == null || effectiveCookie.isEmpty) {
      throw const NeteaseDailyException('请先在设置中填写网易云 Cookie');
    }

    final uri = AppConfig.neteaseApi.replace(
      path: '/recommend/songs',
      queryParameters: {'cookie': effectiveCookie},
    );
    final envelope = await _client.getRawEnvelope(uri);
    final json = asMap(envelope);
    final code = asInt(json['code']) ?? 0;
    if (code == 301 || code == 401) {
      throw const NeteaseDailyException(
        '网易云 Cookie 已失效，请到设置中重新填写',
        invalidCookie: true,
      );
    }
    if (code != 200) {
      throw NeteaseDailyException('获取网易云日推失败（code=$code）');
    }

    final data = asMap(json['data']);
    final rawSongs = data['dailySongs'];
    if (rawSongs is! List) {
      throw const NeteaseDailyException('日推数据格式异常');
    }

    final reasons = <int, String>{};
    final rawReasons = data['recommendReasons'];
    if (rawReasons is List) {
      for (final item in rawReasons) {
        final map = asMap(item);
        final id = asInt(map['songId']);
        final reason = asString(map['reason']);
        if (id != null && reason != null && reason.isNotEmpty) {
          reasons[id] = reason;
        }
      }
    }

    return rawSongs
        .whereType<Map<String, dynamic>>()
        .map((item) {
          final id = asInt(item['id']) ?? 0;
          final name = asString(item['name']) ?? '';
          final artists = (item['ar'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map((a) => asString(a['name']) ?? '')
              .where((a) => a.isNotEmpty)
              .toList();
          final albumMap = asMap(item['al']);
          final album = asString(albumMap['name']) ?? '';
          final picUrl = asString(albumMap['picUrl']) ?? '';
          return NeteaseDailySong(
            id: id,
            name: name,
            artists: artists,
            album: album,
            picUrl: picUrl,
            durationMs: asInt(item['dt']) ?? 0,
            reason: reasons[id],
          );
        })
        .where((song) => song.id > 0 && song.name.isNotEmpty)
        .toList();
  }

  Future<List<NeteaseDailyEntry>?> loadCachedEntries({
    String? cookieOverride,
  }) async {
    final effectiveCookie = (cookieOverride ?? cookie)?.trim();
    if (effectiveCookie == null || effectiveCookie.isEmpty) return null;
    final prefs = await _sharedPrefs;
    final raw = prefs.getString('$_cachePrefix${_todayKey()}');
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['cookie'] != effectiveCookie) return null;
      final entries = json['entries'];
      if (entries is! List) return null;
      return entries
          .whereType<Map<String, dynamic>>()
          .map(NeteaseDailyEntry.fromCache)
          .where((entry) => entry.song.id > 0)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedEntries(
    List<NeteaseDailyEntry> entries, {
    String? cookieOverride,
  }) async {
    final effectiveCookie = (cookieOverride ?? cookie)?.trim();
    if (effectiveCookie == null || effectiveCookie.isEmpty) return;
    final prefs = await _sharedPrefs;
    await prefs.setString(
      '$_cachePrefix${_todayKey()}',
      jsonEncode({
        'cookie': effectiveCookie,
        'entries': entries.map((e) => e.toCache()).toList(),
      }),
    );
  }

  /// 逐首匹配酷狗版权，最多 4 路并发，结果通过 [onEntry] 渐进回填。
  Future<List<NeteaseDailyEntry>> matchEntries(
    List<NeteaseDailySong> songs, {
    required MusicApi api,
    List<NeteaseDailyEntry>? previous,
    void Function(int index, Song? match)? onEntry,
    int concurrency = 4,
  }) async {
    final previousMatches = <int, Song?>{
      for (final entry in previous ?? const <NeteaseDailyEntry>[])
        entry.song.id: entry.match,
    };
    final results = List<Song?>.filled(songs.length, null);
    var next = 0;

    Future<void> worker() async {
      while (true) {
        final index = next++;
        if (index >= songs.length) return;
        final song = songs[index];
        if (previousMatches.containsKey(song.id)) {
          results[index] = previousMatches[song.id];
          onEntry?.call(index, results[index]);
          continue;
        }
        Song? matched;
        try {
          final candidates = await api.searchSongs(
            song.fuzzyKeyword,
            pageSize: 10,
          );
          matched = matchKugouSong(song, candidates);
        } catch (_) {
          matched = null;
        }
        results[index] = matched;
        onEntry?.call(index, matched);
      }
    }

    final workers = <Future<void>>[
      for (var i = 0; i < concurrency && i < songs.length; i++) worker(),
    ];
    await Future.wait(workers);

    return [
      for (var i = 0; i < songs.length; i++)
        NeteaseDailyEntry(song: songs[i], match: results[i]),
    ];
  }

  /// 申请扫码登录用的 unikey。
  Future<String> requestQrKey() async {
    final json = asMap(
      await _client.getRawEnvelope(
        AppConfig.neteaseApi.replace(
          path: '/login/qr/key',
          queryParameters: {
            'timestamp': '${DateTime.now().millisecondsSinceEpoch}',
          },
        ),
      ),
    );
    final key = asString(asMap(json['data'])['unikey']);
    if (key == null || key.isEmpty) {
      throw const NeteaseDailyException('获取登录二维码失败，请稍后重试');
    }
    return key;
  }

  /// 获取二维码图片（data:image/png;base64,...）。
  Future<String> requestQrImage(String key) async {
    final json = asMap(
      await _client.getRawEnvelope(
        AppConfig.neteaseApi.replace(
          path: '/login/qr/create',
          queryParameters: {
            'key': key,
            'qrimg': 'true',
            'timestamp': '${DateTime.now().millisecondsSinceEpoch}',
          },
        ),
      ),
    );
    final qrimg = asString(asMap(json['data'])['qrimg']);
    if (qrimg == null || qrimg.isEmpty) {
      throw const NeteaseDailyException('生成登录二维码失败，请稍后重试');
    }
    return qrimg;
  }

  /// 查询扫码登录状态：800 已过期 / 801 等待扫码 / 802 待确认 / 803 授权成功。
  Future<({int code, String? cookie, String message})> checkQr(
    String key,
  ) async {
    final json = asMap(
      await _client.getRawEnvelope(
        AppConfig.neteaseApi.replace(
          path: '/login/qr/check',
          queryParameters: {
            'key': key,
            'timestamp': '${DateTime.now().millisecondsSinceEpoch}',
          },
        ),
      ),
    );
    final data = asMap(json['data']);
    return (
      code: asInt(json['code']) ?? 0,
      cookie: asString(json['cookie']) ?? asString(data['cookie']),
      message: asString(json['message']) ?? '',
    );
  }

  /// 从授权成功返回的 Cookie 中提取日推所需的 MUSIC_U；找不到则保留整串。
  static String extractMusicU(String rawCookie) {
    final match = RegExp(r'MUSIC_U=[^;]+').firstMatch(rawCookie);
    return match?.group(0) ?? rawCookie.trim();
  }

  @visibleForTesting
  static String cacheKeyForDate(String date) => '$_cachePrefix$date';
}
