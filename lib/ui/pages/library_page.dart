import 'dart:math' show Random;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../design_tokens.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/download_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../models/music_models.dart';
import '../../services/music_api.dart';
import '../../services/playback_history_service.dart';
import '../widgets/artwork.dart';
import '../widgets/state_selector.dart';
import '../widgets/toast.dart';
import '../widgets/import_playlist_sheet.dart';
import 'cloud_drive_page.dart';
import 'downloaded_songs_page.dart';
import 'playback_history_page.dart';
import 'playback_stats_page.dart';
import 'playlist_detail_page.dart';
import 'settings_page.dart';
import 'vip_info_page.dart';
import 'local_songs_page.dart';
import '../../controllers/local_music_controller.dart';
import '../../core/pinyin_utils.dart';

/// 歌单排序模式。
enum _PlaylistSortMode { defaultOrder, byName, bySongCount }

const _headerIconButtonStyle = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(38, 38)),
  maximumSize: WidgetStatePropertyAll(Size(38, 38)),
  padding: WidgetStatePropertyAll(EdgeInsets.zero),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.api,
    required this.auth,
    required this.player,
    required this.downloads,
    required this.theme,
    required this.localMusic,
  });

  final MusicApi api;
  final AuthController auth;
  final PlayerController player;
  final DownloadController downloads;
  final ThemeController theme;
  final LocalMusicController localMusic;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  // 折叠状态管理（改 tab 为折叠）
  bool _expandedCreated = true;
  bool _expandedCollected = true;
  bool _expandedAlbums = false;
  bool _expandedCloud = true;

  // 歌单排序模式
  _PlaylistSortMode _sortMode = _PlaylistSortMode.defaultOrder;

  // 多选管理状态（按稳定歌单标识而非可变列表下标追踪选中项）
  bool _multiSelectMode = false;
  bool _deletingPlaylists = false;
  final Set<String> _selectedPlaylistKeys = {};
  String _selectedSection = 'created'; // 'created' | 'collected' | 'albums'

  String _playlistKey(PlaylistSummary playlist) {
    final listId = playlist.listId?.trim();
    if (listId != null && listId.isNotEmpty) return 'list:$listId';
    return 'id:${playlist.id.trim()}';
  }

  // 「最近」卡片探出的封面：取播放历史第一首歌，由历史落盘/清空事件驱动刷新。
  String? _recentCoverUrl;

  @override
  void initState() {
    super.initState();
    PlaybackHistoryService.revision.addListener(_onHistoryChanged);
    _loadRecentCover();
  }

  @override
  void didUpdateWidget(covariant LibraryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      _loadRecentCover();
    }
  }

  @override
  void dispose() {
    PlaybackHistoryService.revision.removeListener(_onHistoryChanged);
    super.dispose();
  }

  void _onHistoryChanged() {
    _loadRecentCover();
  }

  Future<void> _loadRecentCover() async {
    try {
      final history = await widget.player.getPlaybackHistory(limit: 1);
      final url = history.isEmpty ? null : history.first.coverUrl;
      if (!mounted || url == _recentCoverUrl) return;
      setState(() => _recentCoverUrl = url);
    } catch (_) {}
  }

  void _openPlaylist(PlaylistSummary playlist) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailPage(
          api: widget.api,
          auth: widget.auth,
          player: widget.player,
          playlist: playlist,
        ),
      ),
    );
  }

  bool _isLandscape(BuildContext ctx) {
    final size = MediaQuery.sizeOf(ctx);
    return size.width > size.height;
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          api: widget.api,
          auth: widget.auth,
          player: widget.player,
          theme: widget.theme,
          downloads: widget.downloads,
          cache: widget.player.cacheService,
          localMusic: widget.localMusic,
        ),
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog() async {
    final name = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => _CreatePlaylistSheet(),
    );
    if (name == null) return;

    await widget.auth.createPlaylist(name);
    if (!mounted) return;
    if (widget.auth.errorMessage != null) {
      Toast.error(widget.auth.errorMessage!);
    } else {
      Toast.success('歌单已创建');
    }
  }

  List<PlaylistSummary> _sortedPlaylists(List<PlaylistSummary> playlists) {
    switch (_sortMode) {
      case _PlaylistSortMode.byName:
        final sorted = List<PlaylistSummary>.of(playlists);
        sorted.sort((a, b) => PinyinUtils.comparePinyin(a.title, b.title));
        return sorted;
      case _PlaylistSortMode.bySongCount:
        final sorted = List<PlaylistSummary>.of(playlists);
        sorted.sort((a, b) => (b.songCount ?? 0).compareTo(a.songCount ?? 0));
        return sorted;
      case _PlaylistSortMode.defaultOrder:
        return playlists;
    }
  }

  String get _sortModeLabel {
    return switch (_sortMode) {
      _PlaylistSortMode.defaultOrder => '默认排序',
      _PlaylistSortMode.byName => '按名称',
      _PlaylistSortMode.bySongCount => '按歌曲数',
    };
  }

  Future<void> _showSortSheet(BuildContext context) async {
    final selected = await showModalBottomSheet<_PlaylistSortMode>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        final options = [
          (_PlaylistSortMode.defaultOrder, '默认排序'),
          (_PlaylistSortMode.byName, '按名称'),
          (_PlaylistSortMode.bySongCount, '按歌曲数'),
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '排序方式',
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                Material(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < options.length; i++) ...[
                        _SortOptionTile(
                          label: options[i].$2,
                          selected: _sortMode == options[i].$1,
                          onTap: () =>
                              Navigator.of(sheetContext).pop(options[i].$1),
                        ),
                        if (i < options.length - 1)
                          Divider(
                            height: 1,
                            indent: 16,
                            color: colorScheme.outlineVariant.withValues(
                              alpha: .3,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null && selected != _sortMode) {
      setState(() => _sortMode = selected);
    }
  }

  void _enterMultiSelect(String section, PlaylistSummary playlist) {
    if (_deletingPlaylists) return;
    if (playlist.isLikedPlaylist) {
      Toast.info('「我喜欢」歌单不支持删除');
      return;
    }
    setState(() {
      _selectedSection = section;
      _multiSelectMode = true;
      _selectedPlaylistKeys
        ..clear()
        ..add(_playlistKey(playlist));
    });
  }

  void _toggleSelected(PlaylistSummary playlist) {
    if (_deletingPlaylists) return;
    if (playlist.isLikedPlaylist) {
      Toast.info('「我喜欢」歌单不支持删除');
      return;
    }
    final key = _playlistKey(playlist);
    setState(() {
      if (_selectedPlaylistKeys.contains(key)) {
        _selectedPlaylistKeys.remove(key);
        if (_selectedPlaylistKeys.isEmpty) {
          _multiSelectMode = false;
        }
      } else {
        _selectedPlaylistKeys.add(key);
      }
    });
  }

  void _exitMultiSelect() {
    if (_deletingPlaylists) return;
    setState(() {
      _multiSelectMode = false;
      _selectedPlaylistKeys.clear();
    });
  }

  Future<void> _deleteSelected(List<PlaylistSummary> currentList) async {
    if (_deletingPlaylists) return;
    final account = widget.auth.accountGeneration;
    final targets = currentList
        .where(
          (playlist) =>
              !playlist.isLikedPlaylist &&
              _selectedPlaylistKeys.contains(_playlistKey(playlist)),
        )
        .toList();
    if (targets.isEmpty) return;

    final previewTitles = targets.take(5).map((p) => '「${p.title}」').join('、');
    final suffix = targets.length > 5 ? ' 等 ${targets.length} 个歌单' : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除歌单'),
        content: Text('确定要删除以下 ${targets.length} 个歌单吗？\n$previewTitles$suffix'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    if (!mounted || _deletingPlaylists) return;
    setState(() => _deletingPlaylists = true);
    var removed = 0;
    try {
      for (final playlist in targets) {
        if (!mounted ||
            widget.auth.accountGeneration != account ||
            !widget.auth.isLoggedIn) {
          break;
        }
        try {
          await widget.auth.deleteOrUncollectPlaylist(playlist);
          if (widget.auth.accountGeneration != account) break;
          if (widget.auth.errorMessage == null) removed++;
        } catch (_) {
          // 此项未确认，继续处理其他已选歌单。
        }
      }
    } finally {
      if (mounted) {
        setState(() => _deletingPlaylists = false);
      } else {
        _deletingPlaylists = false;
      }
    }
    if (!mounted) return;
    if (removed < targets.length) {
      Toast.error(
        '已删除 $removed 个歌单，另有 ${targets.length - removed} 个未确认删除，请刷新核对',
      );
    } else {
      Toast.success('已删除 $removed 个歌单');
    }
    _exitMultiSelect();
  }

  Object _authLibrarySignature() {
    final auth = widget.auth;
    return (
      auth.isLoggedIn,
      auth.isRestoring,
      auth.isLoading,
      auth.profile?.nickname,
      auth.profile?.avatarUrl,
      auth.vipInfo?.hasActiveVip,
      auth.vipInfo?.displayLabel,
      auth.vipInfo?.primaryEndTime,
      auth.likedCount,
      auth.playlists.length,
      Object.hashAll(
        auth.playlists.map(
          (p) => Object.hash(
            p.id,
            p.title,
            p.songCount,
            p.coverUrl,
            p.isCreatedPlaylist,
            p.isCollectedAlbum,
            p.isLikedPlaylist,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SafeArea(
          bottom: false,
          child: ListenableSelector<Object>(
            // downloads / localMusic 仅在快捷卡片内使用（那里各自有局部
            // 选择器），auth 也仅在资料/歌单/收藏数变化时刷新，避免单曲
            // 乐观收藏态或下载进度触发整个歌单列表频繁重建。
            listenable: widget.auth,
            selector: _authLibrarySignature,
            builder: (context, _, _) {
              final colorScheme = Theme.of(context).colorScheme;
              final created = widget.auth.createdPlaylists;
              final collected = widget.auth.collectedPlaylists;
              final albums = widget.auth.collectedAlbums;
              final sortedCreated = _sortedPlaylists(created);
              final sortedCollected = _sortedPlaylists(collected);
              final sortedAlbums = _sortedPlaylists(albums);

              final scrollView = CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // 1. 顶部 Header（方案 B：大标题 + 无底托线性操作图标）
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 10, 0),
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '我的',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      fontSize: 25,
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.onSurface,
                                      letterSpacing: -0.5,
                                      height: 1.2,
                                    ),
                              ),
                            ),
                            IconButton(
                              tooltip: '创建歌单',
                              onPressed: _showCreatePlaylistDialog,
                              style: _headerIconButtonStyle,
                              icon: const Icon(LucideIcons.plus, size: 22),
                            ),
                            IconButton(
                              tooltip: '导入 QQ / 网易云歌单',
                              onPressed: () => showImportPlaylistSheet(
                                context: context,
                                api: widget.api,
                                auth: widget.auth,
                              ),
                              style: _headerIconButtonStyle,
                              icon: const Icon(LucideIcons.listPlus, size: 21),
                            ),
                            IconButton(
                              tooltip: '播放统计',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PlaybackStatsPage(player: widget.player),
                                ),
                              ),
                              style: _headerIconButtonStyle,
                              icon: const Icon(LucideIcons.barChart2, size: 21),
                            ),
                            if (!(_isLandscape(context) &&
                                widget.theme.carModeEnabled))
                              IconButton(
                                tooltip: '设置',
                                onPressed: _openSettings,
                                style: _headerIconButtonStyle,
                                icon: const Icon(
                                  LucideIcons.settings,
                                  size: 21,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 2. 用户资料头部（同款用户区域）
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _UserProfileHeader(
                        auth: widget.auth,
                        onOpenVip: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                VipInfoPage(api: widget.api, auth: widget.auth),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 3. 同款 2x2 核心功能卡片网格（我喜欢、最近播放、本地音乐、已下载）
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 18, 10, 0),
                      child: _LibraryQuickGrid(
                        auth: widget.auth,
                        downloads: widget.downloads,
                        localMusic: widget.localMusic,
                        recentCoverUrl: _recentCoverUrl,
                        onOpenLiked: widget.auth.likedPlaylist == null
                            ? null
                            : () => _openPlaylist(widget.auth.likedPlaylist!),
                        onOpenRecent: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PlaybackHistoryPage(
                                api: widget.api,
                                auth: widget.auth,
                                player: widget.player,
                              ),
                            ),
                          );
                          _loadRecentCover();
                        },
                        onOpenLocal: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LocalSongsPage(
                              player: widget.player,
                              localMusic: widget.localMusic,
                              auth: widget.auth,
                            ),
                          ),
                        ),
                        onOpenDownloads: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DownloadedSongsPage(
                              api: widget.api,
                              auth: widget.auth,
                              player: widget.player,
                              downloads: widget.downloads,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 16)),

                  // 4. 折叠分组 1：我创建的歌单
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CollapsibleSection(
                        title: '我创建的歌单',
                        count: created.length,
                        isExpanded: _expandedCreated,
                        onToggle: () => setState(
                          () => _expandedCreated = !_expandedCreated,
                        ),
                        trailingActions: [
                          IconButton(
                            icon: const Icon(LucideIcons.plus, size: 19),
                            color: colorScheme.onSurfaceVariant,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints.tightFor(
                              width: 34,
                              height: 34,
                            ),
                            tooltip: '新建歌单',
                            onPressed: _multiSelectMode || _deletingPlaylists
                                ? null
                                : _showCreatePlaylistDialog,
                          ),
                          if (created.isNotEmpty)
                            IconButton(
                              icon: const Icon(
                                LucideIcons.arrowUpDown,
                                size: 18,
                              ),
                              color: colorScheme.onSurfaceVariant,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              tooltip: _sortModeLabel,
                              onPressed: _multiSelectMode || _deletingPlaylists
                                  ? null
                                  : () => _showSortSheet(context),
                            ),
                        ],
                        child: _multiSelectMode && _selectedSection == 'created'
                            ? Builder(
                                builder: (context) {
                                  final activeSelectedCount = sortedCreated
                                      .where(
                                        (p) =>
                                            !p.isLikedPlaylist &&
                                            _selectedPlaylistKeys.contains(
                                              _playlistKey(p),
                                            ),
                                      )
                                      .length;
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _MultiSelectBar(
                                        selectedCount: activeSelectedCount,
                                        deleting: _deletingPlaylists,
                                        onCancel: _exitMultiSelect,
                                        onDelete: () =>
                                            _deleteSelected(sortedCreated),
                                      ),
                                      _PlaylistGroup(
                                        playlists: sortedCreated,
                                        multiSelectMode: true,
                                        selectedKeys: _selectedPlaylistKeys,
                                        keyFor: _playlistKey,
                                        onOpen: _openPlaylist,
                                        onTapInMultiSelect: _toggleSelected,
                                      ),
                                    ],
                                  );
                                },
                              )
                            : (sortedCreated.isEmpty
                                  ? const _EmptyGroup()
                                  : _PlaylistGroup(
                                      playlists: sortedCreated,
                                      keyFor: _playlistKey,
                                      onOpen: _openPlaylist,
                                      onLongPress: (playlist) =>
                                          _enterMultiSelect(
                                            'created',
                                            playlist,
                                          ),
                                    )),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 16)),

                  // 5. 折叠分组 2：我收藏的歌单
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CollapsibleSection(
                        title: '我收藏的歌单',
                        count: collected.length,
                        isExpanded: _expandedCollected,
                        onToggle: () => setState(
                          () => _expandedCollected = !_expandedCollected,
                        ),
                        child: sortedCollected.isEmpty
                            ? const _EmptyGroup()
                            : _PlaylistGroup(
                                playlists: sortedCollected,
                                onOpen: _openPlaylist,
                              ),
                      ),
                    ),
                  ),

                  // 6. 折叠分组 3：收藏的专辑（若有或需要展示）
                  if (albums.isNotEmpty) ...[
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _CollapsibleSection(
                          title: '收藏的专辑',
                          count: albums.length,
                          isExpanded: _expandedAlbums,
                          onToggle: () => setState(
                            () => _expandedAlbums = !_expandedAlbums,
                          ),
                          child: sortedAlbums.isEmpty
                              ? const _EmptyGroup()
                              : _PlaylistGroup(
                                  playlists: sortedAlbums,
                                  onOpen: _openPlaylist,
                                ),
                        ),
                      ),
                    ),
                  ],

                  const SliverToBoxAdapter(child: SizedBox(height: 16)),

                  // 7. 折叠分组 4：我的云盘（独立放到最下面）
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CollapsibleSection(
                        title: '我的云盘',
                        isExpanded: _expandedCloud,
                        onToggle: () =>
                            setState(() => _expandedCloud = !_expandedCloud),
                        child: _CloudDriveSectionItem(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CloudDrivePage(
                                api: widget.api,
                                auth: widget.auth,
                                player: widget.player,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 底部安全留白，避免内容被悬浮黑胶底栏遮挡
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppLayout.mobileChromeHeight + 14),
                  ),
                ],
              );
              return RefreshIndicator(
                onRefresh: widget.auth.refreshLibrary,
                child: scrollView,
              );
            },
          ),
        ),
      ],
    );
  }
}
// --- 1. 用户资料头部 (User Profile Header) ---

class _UserProfileHeader extends StatelessWidget {
  const _UserProfileHeader({required this.auth, this.onOpenVip});

  // 每次冷启动 App 随机抽一张内置默认头像，本次运行期间保持不变
  static final String _defaultAvatarAsset =
      'lib/assets/default_avatars/avatar_${(Random().nextInt(12) + 1).toString().padLeft(2, '0')}.jpg';

  final AuthController auth;
  final VoidCallback? onOpenVip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final profile = auth.profile;
    final hasAvatar =
        profile?.avatarUrl != null && profile!.avatarUrl!.isNotEmpty;

    final avatarFallback = Image.asset(
      _defaultAvatarAsset,
      width: 66,
      height: 66,
      fit: BoxFit.cover,
    );

    final pillBg = isDark ? const Color(0xFF332915) : const Color(0xFFFFF3D6);
    final pillBorder = isDark
        ? const Color(0xFF4D3E1E)
        : const Color(0xFFF5E1B0);
    final pillFg = isDark ? const Color(0xFFF2D18D) : const Color(0xFFB57A16);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? colorScheme.surfaceContainerHighest
                  : Colors.white,
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? .35 : .55,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? .25 : .07),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: ColoredBox(
                color: const Color(0xFF74A9E3),
                child: hasAvatar
                    ? Image.network(
                        profile.avatarUrl!,
                        width: 62,
                        height: 62,
                        fit: BoxFit.cover,
                        cacheWidth: 124,
                        cacheHeight: 124,
                        errorBuilder: (_, _, _) => avatarFallback,
                      )
                    : avatarFallback,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  profile?.nickname ?? '坤坤动听用户',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: colorScheme.onSurface,
                    letterSpacing: -0.2,
                    height: 1.25,
                  ),
                ),
                if (auth.isLoggedIn) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpenVip,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 230),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: pillBg,
                        border: Border.all(color: pillBorder),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.crown, size: 12, color: pillFg),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              auth.vipInfo?.hasActiveVip == true
                                  ? '${auth.vipInfo!.displayLabel}${auth.vipInfo!.primaryEndTime != null ? ' · ${auth.vipInfo!.primaryEndTime!.split(' ').first}到期' : ''}'
                                  : '每日VIP福利',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: pillFg,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (auth.isLoggedIn)
            IconButton(
              tooltip: '同步个人信息',
              onPressed: auth.isLoading ? null : auth.refreshUserInfo,
              style: IconButton.styleFrom(
                backgroundColor: colorScheme.onSurface.withValues(
                  alpha: isDark ? .07 : .045,
                ),
                foregroundColor: colorScheme.onSurfaceVariant,
                fixedSize: const Size(36, 36),
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: auth.isLoading
                  ? SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary,
                      ),
                    )
                  : const Icon(LucideIcons.refreshCw, size: 17),
            ),
        ],
      ),
    );
  }
}

// --- 2. 同款 2x2 核心功能卡片网格 (2x2 Quick Grid) ---

class _LibraryQuickGrid extends StatelessWidget {
  const _LibraryQuickGrid({
    required this.auth,
    required this.downloads,
    required this.localMusic,
    required this.recentCoverUrl,
    required this.onOpenLiked,
    required this.onOpenRecent,
    required this.onOpenLocal,
    required this.onOpenDownloads,
  });

  final AuthController auth;
  final DownloadController downloads;
  final LocalMusicController localMusic;
  final String? recentCoverUrl;
  final VoidCallback? onOpenLiked;
  final VoidCallback onOpenRecent;
  final VoidCallback onOpenLocal;
  final VoidCallback onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _QuickHubTile(
            icon: LucideIcons.heart,
            title: '收藏',
            subtitle: '${auth.likedCount} 首',
            coverUrl: auth.likedPlaylist?.coverUrl,
            accent: const Color(0xFFF43F5E),
            onTap: onOpenLiked,
          ),
        ),
        Expanded(
          child: _QuickHubTile(
            icon: LucideIcons.history,
            title: '最近',
            subtitle: '播放历史',
            coverUrl: recentCoverUrl,
            accent: const Color(0xFF2B6DE5),
            onTap: onOpenRecent,
          ),
        ),
        if (!kIsWeb) ...[
          Expanded(
            child: ListenableSelector<({int count, String? coverUrl})>(
              listenable: localMusic,
              selector: () => (
                count: localMusic.songs.length,
                coverUrl: localMusic.songs.isEmpty
                    ? null
                    : localMusic.songs.first.coverUrl,
              ),
              builder: (context, summary, _) => _QuickHubTile(
                icon: LucideIcons.smartphone,
                title: '本地',
                subtitle: '${summary.count} 首',
                coverUrl: summary.coverUrl,
                accent: const Color(0xFF0D9488),
                onTap: onOpenLocal,
              ),
            ),
          ),
          Expanded(
            child: ListenableSelector<({int count, String? coverUrl})>(
              listenable: downloads,
              selector: () {
                var count = 0;
                String? firstCover;
                for (final entry in downloads.downloadEntries) {
                  if (entry.status == DownloadStatus.downloaded) {
                    if (count == 0) firstCover = entry.song.coverUrl;
                    count++;
                  }
                }
                return (count: count, coverUrl: firstCover);
              },
              builder: (context, summary, _) => _QuickHubTile(
                icon: LucideIcons.download,
                title: '已下载',
                subtitle: '${summary.count} 首',
                coverUrl: summary.coverUrl,
                accent: const Color(0xFF4F6BF6),
                onTap: onOpenDownloads,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickHubTile extends StatefulWidget {
  const _QuickHubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    this.coverUrl,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final String? coverUrl;
  final VoidCallback? onTap;

  @override
  State<_QuickHubTile> createState() => _QuickHubTileState();
}

class _QuickHubTileState extends State<_QuickHubTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final coverUrl = widget.coverUrl;
    final hasCover = coverUrl != null && coverUrl.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: AppMotion.ease,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 44,
              height: 38,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(widget.icon, color: widget.accent, size: 28),
                  if (hasCover)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          color: colorScheme.surface,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Artwork(
                          url: coverUrl,
                          size: 18,
                          borderRadius: 4.5,
                          icon: widget.icon,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
                color: colorScheme.onSurface,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- 3. 折叠分组组件 (Collapsible Section) ---

class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({
    required this.title,
    this.count,
    required this.isExpanded,
    required this.onToggle,
    required this.child,
    this.trailingActions,
  });

  final String title;
  final int? count;
  final bool isExpanded;
  final VoidCallback onToggle;
  final Widget child;
  final List<Widget>? trailingActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 16.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (count != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '($count)',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: isExpanded ? 0.0 : -0.25,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          LucideIcons.chevronDown,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                ...?trailingActions,
              ],
            ),
          ),
        ),
        const SizedBox(height: 7),
        AnimatedCrossFade(
          firstChild: child,
          secondChild: const SizedBox.shrink(),
          crossFadeState: isExpanded
              ? CrossFadeState.showFirst
              : CrossFadeState.showSecond,
          duration: const Duration(milliseconds: 220),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}

// --- 4. 云盘独立列表项组件 (Cloud Drive Section Item) ---

class _CloudDriveSectionItem extends StatelessWidget {
  const _CloudDriveSectionItem({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? .2 : .04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF181B23) : Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 50,
                  child: Center(
                    child: Icon(
                      LucideIcons.cloud,
                      color: Color(0xFF2B6DE5),
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '云盘音乐',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '随时随地，同步云端音乐资产',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: colorScheme.outlineVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- 5. 排序选项条目 (Sort Option Tile) ---

class _SortOptionTile extends StatelessWidget {
  const _SortOptionTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: selected ? colorScheme.primary : null,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_rounded, size: 20, color: colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

// --- 6. 多选模式操作栏 (Multi-Select Bar) ---

class _MultiSelectBar extends StatelessWidget {
  const _MultiSelectBar({
    required this.selectedCount,
    required this.onCancel,
    required this.onDelete,
    this.deleting = false,
  });

  final int selectedCount;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final bool deleting;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: '取消',
            onPressed: deleting ? null : onCancel,
            icon: const Icon(Icons.close_rounded),
          ),
          Expanded(
            child: Text(
              deleting ? '正在删除...' : '已选中 $selectedCount 项',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: !deleting && selectedCount > 0 ? onDelete : null,
            icon: deleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline_rounded, size: 18),
            label: Text(deleting ? '删除中' : '删除'),
            style: FilledButton.styleFrom(foregroundColor: colorScheme.error),
          ),
        ],
      ),
    );
  }
}

// --- 7. 空态提示组件 (Empty Group) ---

class _EmptyGroup extends StatelessWidget {
  const _EmptyGroup();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.library_music_outlined,
              size: 42,
              color: colorScheme.outline,
            ),
            const SizedBox(height: 10),
            Text(
              '这里还没有内容',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- 8. 歌单卡片分组 (Playlist Group) ---

class _PlaylistGroup extends StatelessWidget {
  const _PlaylistGroup({
    required this.playlists,
    required this.onOpen,
    this.multiSelectMode = false,
    this.selectedKeys = const {},
    this.keyFor,
    this.onLongPress,
    this.onTapInMultiSelect,
  });

  final List<PlaylistSummary> playlists;
  final void Function(PlaylistSummary) onOpen;
  final bool multiSelectMode;
  final Set<String> selectedKeys;
  final String Function(PlaylistSummary)? keyFor;
  final void Function(PlaylistSummary playlist)? onLongPress;
  final void Function(PlaylistSummary playlist)? onTapInMultiSelect;

  bool _isSelected(PlaylistSummary playlist) {
    if (!multiSelectMode || playlist.isLikedPlaylist) return false;
    final key = keyFor?.call(playlist) ?? playlist.id;
    return selectedKeys.contains(key);
  }

  Widget _card(BuildContext context, Widget child) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? .2 : .04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF181B23) : Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 720;
    final isUltraWide = size.width >= 1200;

    if (isWide) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: isUltraWide ? 280 : 340,
          mainAxisExtent: 76,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: playlists.length,
        itemBuilder: (context, i) {
          final playlist = playlists[i];
          return _card(
            context,
            _PlaylistRow(
              playlist: playlist,
              selected: _isSelected(playlist),
              multiSelectMode: multiSelectMode,
              onTap: multiSelectMode
                  ? () => onTapInMultiSelect?.call(playlist)
                  : () => onOpen(playlist),
              onLongPress: onLongPress == null
                  ? null
                  : () => onLongPress!(playlist),
            ),
          );
        },
      );
    }

    return _card(
      context,
      Column(
        children: [
          for (var i = 0; i < playlists.length; i++) ...[
            _PlaylistRow(
              playlist: playlists[i],
              selected: _isSelected(playlists[i]),
              multiSelectMode: multiSelectMode,
              onTap: multiSelectMode
                  ? () => onTapInMultiSelect?.call(playlists[i])
                  : () => onOpen(playlists[i]),
              onLongPress: onLongPress == null
                  ? null
                  : () => onLongPress!(playlists[i]),
            ),
            if (i < playlists.length - 1)
              Divider(
                height: 1,
                indent: 76,
                endIndent: 14,
                color: isDark
                    ? const Color(0xFF252933)
                    : const Color(0xFFEEF0F5),
              ),
          ],
        ],
      ),
    );
  }
}

// --- 9. 歌单列表单项 (Playlist Row) ---

class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({
    required this.playlist,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.multiSelectMode = false,
  });

  final PlaylistSummary playlist;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool multiSelectMode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectable = !playlist.isLikedPlaylist;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            if (multiSelectMode)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: !selectable
                    ? Icon(
                        LucideIcons.lock,
                        size: 22,
                        color: colorScheme.outline.withValues(alpha: .6),
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        child: selected
                            ? Icon(
                                LucideIcons.checkCircle2,
                                key: const ValueKey('checked'),
                                size: 25,
                                color: colorScheme.primary,
                              )
                            : Icon(
                                LucideIcons.circle,
                                key: const ValueKey('unchecked'),
                                size: 25,
                                color: colorScheme.outline,
                              ),
                      ),
              )
            else
              Artwork(url: playlist.coverUrl, size: 50, borderRadius: 8),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    playlist.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      fontSize: 15,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    playlist.songCount == null
                        ? (playlist.subtitle ?? '歌单')
                        : '${playlist.songCount} 首歌',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            if (!multiSelectMode)
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: colorScheme.outlineVariant,
              ),
          ],
        ),
      ),
    );
  }
}

// --- 10. 创建歌单 BottomSheet ---

class _CreatePlaylistSheet extends StatefulWidget {
  @override
  State<_CreatePlaylistSheet> createState() => _CreatePlaylistSheetState();
}

class _CreatePlaylistSheetState extends State<_CreatePlaylistSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit([String? value]) {
    final trimmed = (value ?? _controller.text).trim();
    Navigator.of(context).pop(trimmed.isEmpty ? null : trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '创建歌单',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            maxLength: 40,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: '请输入歌单名称',
              counterText: '',
              border: OutlineInputBorder(),
            ),
            onSubmitted: _submit,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _submit(), child: const Text('创建')),
            ],
          ),
        ],
      ),
    );
  }
}
