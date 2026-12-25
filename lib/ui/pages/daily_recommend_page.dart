import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../models/music_models.dart';
import '../../services/music_api.dart';
import '../../services/netease_daily_service.dart';
import '../design_tokens.dart';
import '../widgets/artwork.dart';
import 'search_page.dart';
import 'settings_page.dart';

/// 网易云个人日推页。
///
/// 日推曲目先尽力匹配酷狗版权，匹配成功的直接走酷狗播放链路；
/// 匹配不到的置灰显示，点击带「歌名 + 主歌手」模糊关键词跳到搜索页手动选。
class DailyRecommendPage extends StatefulWidget {
  const DailyRecommendPage({
    super.key,
    required this.api,
    required this.auth,
    required this.player,
    this.theme,
    this.dailyService,
  });

  final MusicApi api;
  final AuthController auth;
  final PlayerController player;
  final ThemeController? theme;
  final NeteaseDailyService? dailyService;

  @override
  State<DailyRecommendPage> createState() => _DailyRecommendPageState();
}

class _DailyRecommendPageState extends State<DailyRecommendPage> {
  NeteaseDailyService get _daily =>
      widget.dailyService ?? NeteaseDailyService.instance;

  List<NeteaseDailyEntry> _entries = const [];
  bool _loading = true;
  bool _matching = false;
  bool _refreshing = false;
  String? _error;
  bool _invalidCookie = false;

  @override
  void initState() {
    super.initState();
    _load(refresh: false);
  }

  Future<void> _load({required bool refresh}) async {
    final daily = _daily;
    List<NeteaseDailyEntry>? cached;
    if (!refresh) {
      try {
        cached = await daily.loadCachedEntries();
      } catch (_) {
        cached = null;
      }
      if (cached != null && cached.isNotEmpty && mounted) {
        setState(() {
          _entries = cached!;
          _loading = false;
        });
      }
    }

    if (mounted) {
      setState(() {
        if (_entries.isEmpty) _loading = true;
        _refreshing = refresh;
        _error = null;
        _invalidCookie = false;
      });
    }

    try {
      final songs = await daily.fetchDailySongs();
      if (!mounted) return;
      if (songs.isEmpty) {
        setState(() {
          _entries = const [];
          _loading = false;
          _refreshing = false;
          _matching = false;
        });
        return;
      }
      final entries = [
        for (final song in songs) NeteaseDailyEntry(song: song, match: null),
      ];
      setState(() {
        _entries = entries;
        _loading = false;
        _matching = true;
      });

      final matched = await daily.matchEntries(
        songs,
        api: widget.api,
        previous: cached,
        onEntry: (index, song) {
          if (!mounted || index >= entries.length) return;
          setState(() {
            entries[index] = NeteaseDailyEntry(song: songs[index], match: song);
          });
        },
      );
      await daily.saveCachedEntries(matched);
      if (!mounted) return;
      setState(() {
        _entries = matched;
        _matching = false;
        _refreshing = false;
      });
    } on NeteaseDailyException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _matching = false;
        _refreshing = false;
        _error = e.message;
        _invalidCookie = e.invalidCookie;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _matching = false;
        _refreshing = false;
        _error = '加载网易云日推失败，请检查网络后重试';
      });
    }
  }

  Future<void> _playAll() async {
    final matched = _entries
        .map((entry) => entry.match)
        .whereType<Song>()
        .toList();
    if (matched.isEmpty) return;
    await widget.player.playSong(matched.first, queue: matched);
  }

  Future<void> _openSearch(String keyword) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          api: widget.api,
          auth: widget.auth,
          player: widget.player,
          initialKeyword: keyword,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          api: widget.api,
          auth: widget.auth,
          player: widget.player,
          theme: widget.theme ?? ThemeController.instance,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final matchedCount = _entries.where((e) => e.match != null).length;
    final date = DateTime.now();
    final dateLabel = '${date.month}月${date.day}日';

    return Scaffold(
      appBar: AppBar(
        title: const Text('网易云日推'),
        actions: [
          IconButton(
            tooltip: '刷新日推',
            onPressed: _loading || _refreshing
                ? null
                : () => _load(refresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading && _entries.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _invalidCookie
                                ? Icons.key_off_rounded
                                : Icons.cloud_off_rounded,
                            size: 48,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_invalidCookie)
                                FilledButton(
                                  onPressed: _openSettings,
                                  child: const Text('去设置 Cookie'),
                                )
                              else
                                FilledButton(
                                  onPressed: () => _load(refresh: true),
                                  child: const Text('重试'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          AppSpacing.md,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '$dateLabel · 个人日推',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _matching
                                            ? '正在匹配酷狗版权 $matchedCount/${_entries.length}'
                                            : '已匹配酷狗版权 $matchedCount/${_entries.length} 首 · 灰色曲目可点去搜索',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                FilledButton.icon(
                                  onPressed:
                                      matchedCount == 0 ? null : _playAll,
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('全部播放'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: colorScheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            0,
                            AppSpacing.lg,
                            AppSpacing.xxl,
                          ),
                          itemCount: _entries.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final entry = _entries[index];
                            return _DailySongTile(
                              entry: entry,
                              onTap: () {
                                final matched = entry.match;
                                if (matched != null) {
                                  final queue = _entries
                                      .map((e) => e.match)
                                      .whereType<Song>()
                                      .toList();
                                  widget.player.playSong(
                                    matched,
                                    queue: queue,
                                  );
                                } else {
                                  _openSearch(entry.song.fuzzyKeyword);
                                }
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _DailySongTile extends StatelessWidget {
  const _DailySongTile({required this.entry, required this.onTap});

  final NeteaseDailyEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final song = entry.song;
    final matched = entry.match != null;
    final cover = sizedNeteaseCover(song.picUrl);

    return Opacity(
      opacity: matched ? 1.0 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Artwork(
                  url: cover,
                  size: 48,
                  borderRadius: AppRadius.sm,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        song.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        song.artistLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (song.reason != null && song.reason!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          song.reason!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colorScheme.primary),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (matched)
                  Icon(
                    Icons.play_circle_outline_rounded,
                    color: colorScheme.primary,
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '去搜索',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 网易云图片统一升级 HTTPS 并请求缩略尺寸，避免原图 1~2MB。
@visibleForTesting
String? sizedNeteaseCover(String url) {
  if (url.isEmpty) return null;
  var result = url.startsWith('http://')
      ? 'https://${url.substring('http://'.length)}'
      : url;
  if (!result.contains('?')) {
    result = '$result?param=120y120';
  }
  return result;
}
