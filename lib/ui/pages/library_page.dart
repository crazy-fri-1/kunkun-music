import 'dart:math' show Random, pi;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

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
import '../widgets/ud_icon.dart';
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
  // 歌单 Tab 切换与展开状态（0 自建歌单 / 1 收藏歌单 / 2 收藏的专辑）
  int _selectedPlaylistTab = 0;
  bool _showAllPlaylists = false;
  // 歌单固定使用「错落斜排」展示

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
  int _recentCount = 0;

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
      final history = await widget.player.getPlaybackHistory(limit: 100);
      final url = history.isEmpty ? null : history.first.coverUrl;
      if (!mounted ||
          (url == _recentCoverUrl && history.length == _recentCount)) {
        return;
      }
      setState(() {
        _recentCoverUrl = url;
        _recentCount = history.length;
      });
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

  Widget _topCircleButton(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Ink(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: UdPalette.cardBg(context),
              shape: BoxShape.circle,
              boxShadow: UdPalette.cardShadow(context),
            ),
            child: Center(
              child: AppIcon(icon, size: 24),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabText(
    BuildContext context, {
    required int index,
    required String label,
    required int selectedTab,
  }) {
    final selected = index == selectedTab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() {
        _selectedPlaylistTab = index;
        _showAllPlaylists = false;
        if (_multiSelectMode) _exitMultiSelect();
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: selected ? 17.5 : 15.5,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
            color: selected ? UdPalette.ink(context) : UdPalette.ink3(context),
            letterSpacing: -.3,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListenableSelector<Object>(
        listenable: widget.auth,
        selector: _authLibrarySignature,
        builder: (context, _, _) {
          final created = widget.auth.createdPlaylists;
          final collected = widget.auth.collectedPlaylists;
          final albums = widget.auth.collectedAlbums;
          final sortedCreated = _sortedPlaylists(created);
          final sortedCollected = _sortedPlaylists(collected);
          final sortedAlbums = _sortedPlaylists(albums);
          final hasAlbumTab = albums.isNotEmpty;
          final selectedTab = (_selectedPlaylistTab == 2 && !hasAlbumTab)
              ? 0
              : _selectedPlaylistTab;

          final List<PlaylistSummary> rawActiveList = switch (selectedTab) {
            1 => sortedCollected,
            2 => sortedAlbums,
            _ => sortedCreated,
          };
          // 「我喜欢」始终置顶展示（仅调整显示顺序，不改控制器与持久化排序）。
          final List<PlaylistSummary> activeList = [
            ...rawActiveList.where((p) => p.isLikedPlaylist),
            ...rawActiveList.where((p) => !p.isLikedPlaylist),
          ];
          final activeSection = switch (selectedTab) {
            1 => 'collected',
            2 => 'albums',
            _ => 'created',
          };
          final isMultiSelectHere =
              _multiSelectMode && _selectedSection == activeSection;
          final activeSelectedCount = activeList
              .where(
                (p) =>
                    !p.isLikedPlaylist &&
                    _selectedPlaylistKeys.contains(_playlistKey(p)),
              )
              .length;

          final scrollView = CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 1. 顶部诗意标题 + 右上简洁白圆功能钮
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 18, 0),
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'mine',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 29,
                                  fontWeight: FontWeight.w900,
                                  color: UdPalette.ink(context),
                                  letterSpacing: -.6,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _topCircleButton(
                          context,
                          tooltip: '我的云盘',
                          icon: Icons.cloud_outlined,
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
                        const SizedBox(width: 8),
                        _topCircleButton(
                          context,
                          tooltip: '导入 QQ / 网易云歌单',
                          icon: Icons.download_rounded,
                          onTap: () => showImportPlaylistSheet(
                            context: context,
                            api: widget.api,
                            auth: widget.auth,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _topCircleButton(
                          context,
                          tooltip: '播放统计',
                          icon: Icons.bar_chart_rounded,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  PlaybackStatsPage(player: widget.player),
                            ),
                          ),
                        ),
                        if (!(_isLandscape(context) &&
                            widget.theme.carModeEnabled)) ...[
                          const SizedBox(width: 8),
                          _topCircleButton(
                            context,
                            tooltip: '设置',
                            icon: Icons.settings_outlined,
                            onTap: _openSettings,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // 2. 资料卡：本地圆头像 + 昵称 + VIP 银标 + 浅黄会员条
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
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

              // 3. 喜欢 / 最近双白卡 + 本地/已下载紧凑入口
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: _LibraryQuickGrid(
                    auth: widget.auth,
                    downloads: widget.downloads,
                    localMusic: widget.localMusic,
                    recentCoverUrl: _recentCoverUrl,
                    recentCount: _recentCount,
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

              // 4. 歌单 Tab 切换 + 新建/排序按钮（固定错落斜排）
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _tabText(
                                context,
                                index: 0,
                                label: '自建歌单 ${created.length}',
                                selectedTab: selectedTab,
                              ),
                              const SizedBox(width: 14),
                              _tabText(
                                context,
                                index: 1,
                                label: '收藏歌单 ${collected.length}',
                                selectedTab: selectedTab,
                              ),
                              if (hasAlbumTab) ...[
                                const SizedBox(width: 14),
                                _tabText(
                                  context,
                                  index: 2,
                                  label: '专辑 ${albums.length}',
                                  selectedTab: selectedTab,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                        tooltip: '新建歌单',
                        onPressed: _multiSelectMode || _deletingPlaylists
                            ? null
                            : _showCreatePlaylistDialog,
                        icon: Icon(
                          Icons.add_circle_outline_rounded,
                          size: 24,
                          color: UdPalette.ink2(context),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                        tooltip: _sortModeLabel,
                        onPressed: _multiSelectMode || _deletingPlaylists
                            ? null
                            : () => _showSortSheet(context),
                        icon: Icon(
                          Icons.sort_rounded,
                          size: 22,
                          color: UdPalette.ink2(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 5. 当前 Tab 歌单列表（默认前 3 条 + 展开全部/收起歌单）
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isMultiSelectHere)
                        _MultiSelectBar(
                          selectedCount: activeSelectedCount,
                          deleting: _deletingPlaylists,
                          onCancel: _exitMultiSelect,
                          onDelete: () => _deleteSelected(activeList),
                        ),
                      if (activeList.isEmpty && !isMultiSelectHere)
                        const _EmptyGroup()
                      else
                        _PlaylistGroup(
                          playlists: (_showAllPlaylists || isMultiSelectHere)
                              ? activeList
                              : activeList.take(3).toList(),
                          multiSelectMode: isMultiSelectHere,
                          selectedKeys: _selectedPlaylistKeys,
                          keyFor: _playlistKey,
                          onOpen: _openPlaylist,
                          staggered: true,
                          onLongPress: selectedTab == 0
                              ? (playlist) =>
                                    _enterMultiSelect('created', playlist)
                              : null,
                          onTapInMultiSelect: _toggleSelected,
                        ),
                      if (!isMultiSelectHere) ...[
                        if (_showAllPlaylists && selectedTab == 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: InkWell(
                              onTap: _deletingPlaylists
                                  ? null
                                  : _showCreatePlaylistDialog,
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: UdPalette.ink3(
                                          context,
                                        ).withValues(alpha: .12),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        Icons.add_rounded,
                                        size: 26,
                                        color: UdPalette.ink2(context),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Text(
                                      '新建歌单',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: UdPalette.ink(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (activeList.length > 3 || _showAllPlaylists)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Center(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: UdPalette.cardShadow(context),
                                ),
                                child: Material(
                                  color: UdPalette.cardBg(context),
                                  borderRadius: BorderRadius.circular(999),
                                  child: InkWell(
                                    onTap: () => setState(
                                      () => _showAllPlaylists =
                                          !_showAllPlaylists,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        _showAllPlaylists ? '收起歌单' : '展开全部',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: UdPalette.ink2(context),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),

              // 底部安全留白，避免内容被分离式悬浮底栏遮挡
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
    );
  }
}

// --- 1. 用户资料头部 (User Profile Header) ---

class _UserProfileHeader extends StatelessWidget {
  const _UserProfileHeader({required this.auth, this.onOpenVip});

  // 每次冷启动 App 随机抽一张内置默认头像，本次运行期间保持不变（纯本地头像，不请求网络头像）
  static final String _defaultAvatarAsset =
      'lib/assets/default_avatars/avatar_${(Random().nextInt(12) + 1).toString().padLeft(2, '0')}.jpg';

  final AuthController auth;
  final VoidCallback? onOpenVip;

  @override
  Widget build(BuildContext context) {
    final profile = auth.profile;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVip = auth.vipInfo?.hasActiveVip == true;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: UdPalette.cardBg(context),
        borderRadius: BorderRadius.circular(28),
        boxShadow: UdPalette.cardShadow(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipOval(
                child: Image.asset(
                  _defaultAvatarAsset,
                  width: 62,
                  height: 62,
                  fit: BoxFit.cover,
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
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: UdPalette.ink(context),
                        letterSpacing: -0.3,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onOpenVip,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isVip
                                ? const [Color(0xFFBFC5D6), Color(0xFF9EA6BE)]
                                : const [Color(0xFFD8DCE6), Color(0xFFBCC2D1)],
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bolt_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              isVip ? auth.vipInfo!.displayLabel : 'VIP',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (auth.isLoggedIn)
                Tooltip(
                  message: '同步个人信息',
                  child: Material(
                    color: UdPalette.udSoftBg(context),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: auth.isLoading ? null : auth.refreshUserInfo,
                      child: SizedBox.square(
                        dimension: 36,
                        child: Center(
                          child: auth.isLoading
                              ? const SizedBox.square(
                                  dimension: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: UdPalette.primary,
                                  ),
                                )
                              : Icon(
                                  Icons.refresh_rounded,
                                  size: 19,
                                  color: UdPalette.ink2(context),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Material(
            color: isDark ? const Color(0xFF3B341F) : const Color(0xFFFBF4D8),
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenVip,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 23,
                      color: isDark
                          ? const Color(0xFFE0C175)
                          : const Color(0xFFC4A043),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '会员中心',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFFE4C77B)
                                  : const Color(0xFFB38B2A),
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isVip ? auth.vipInfo!.displayLabel : '会员畅享千万好歌',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? const Color(0xFFB9A268)
                                  : const Color(0xFFC2A767),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- 2. 喜欢 / 最近 双白卡与紧凑入口 ---

class _LibraryQuickGrid extends StatelessWidget {
  const _LibraryQuickGrid({
    required this.auth,
    required this.downloads,
    required this.localMusic,
    required this.recentCoverUrl,
    required this.recentCount,
    required this.onOpenLiked,
    required this.onOpenRecent,
    required this.onOpenLocal,
    required this.onOpenDownloads,
  });

  final AuthController auth;
  final DownloadController downloads;
  final LocalMusicController localMusic;
  final String? recentCoverUrl;
  final int recentCount;
  final VoidCallback? onOpenLiked;
  final VoidCallback onOpenRecent;
  final VoidCallback onOpenLocal;
  final VoidCallback onOpenDownloads;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickStatCard(
                label: '喜欢',
                countText: '${auth.likedCount}',
                coverUrl: auth.likedPlaylist?.coverUrl,
                fallbackIcon: Icons.favorite_rounded,
                onTap: onOpenLiked,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickStatCard(
                label: '最近',
                countText: '$recentCount',
                coverUrl: recentCoverUrl,
                fallbackIcon: Icons.schedule_rounded,
                onTap: onOpenRecent,
              ),
            ),
          ],
        ),
        if (!kIsWeb) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniHubChip(
                  tooltip: '本地音乐',
                  icon: Icons.phone_iphone_rounded,
                  label: '本地',
                  onTap: onOpenLocal,
                ),
              ),
              const SizedBox(width: 8),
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
                  builder: (context, summary, _) => _MiniHubChip(
                    tooltip: '已下载',
                    coverUrl: summary.coverUrl,
                    icon: Icons.download_rounded,
                    label: '${summary.count} 首',
                    onTap: onOpenDownloads,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({
    required this.label,
    required this.countText,
    required this.coverUrl,
    required this.fallbackIcon,
    required this.onTap,
  });

  final String label;
  final String countText;
  final String? coverUrl;
  final IconData fallbackIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final url = coverUrl;
    final hasCover = url != null && url.isNotEmpty;
    final radius = BorderRadius.circular(24);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: UdPalette.cardShadow(context),
      ),
      child: Material(
        color: UdPalette.cardBg(context),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  hasCover
                      ? Artwork(url: url, size: 48, borderRadius: 12)
                      : Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: UdPalette.lilacSoft(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: AppIcon(
                              fallbackIcon,
                              size: 23,
                              vars: fallbackIcon == Icons.favorite_rounded
                                  ? {'--h-c': UdPalette.udPrimary(context)}
                                  : const {},
                            ),
                          ),
                        ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: UdPalette.ink(context),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              countText,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: UdPalette.ink2(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniHubChip extends StatelessWidget {
  const _MiniHubChip({
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.onTap,
    this.coverUrl,
  });

  final String tooltip;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final url = coverUrl;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: UdPalette.cardBg(context),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (url != null && url.isNotEmpty)
                    Artwork(url: url, size: 24, borderRadius: 6)
                  else
                    Icon(icon, size: 16, color: UdPalette.ink2(context)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: UdPalette.ink2(context),
                      ),
                    ),
                  ),
                ],
              ),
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
    this.staggered = true,
  });

  final List<PlaylistSummary> playlists;
  final void Function(PlaylistSummary) onOpen;
  final bool multiSelectMode;
  final Set<String> selectedKeys;
  final String Function(PlaylistSummary)? keyFor;
  final void Function(PlaylistSummary playlist)? onLongPress;
  final void Function(PlaylistSummary playlist)? onTapInMultiSelect;
  final bool staggered;

  bool _isSelected(PlaylistSummary playlist) {
    if (!multiSelectMode || playlist.isLikedPlaylist) return false;
    final key = keyFor?.call(playlist) ?? playlist.id;
    return selectedKeys.contains(key);
  }

  Widget _card(BuildContext context, Widget child) {
    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: UdPalette.cardShadow(context),
      ),
      child: Material(
        color: UdPalette.cardBg(context),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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

    final gap = staggered ? 4.0 : 8.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < playlists.length; i++) ...[
          _PlaylistRow(
            playlist: playlists[i],
            index: i,
            staggered: staggered,
            selected: _isSelected(playlists[i]),
            multiSelectMode: multiSelectMode,
            onTap: multiSelectMode
                ? () => onTapInMultiSelect?.call(playlists[i])
                : () => onOpen(playlists[i]),
            onLongPress: onLongPress == null
                ? null
                : () => onLongPress!(playlists[i]),
          ),
          if (i < playlists.length - 1) SizedBox(height: gap),
        ],
      ],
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
    this.staggered = false,
    this.index = 0,
  });

  final PlaylistSummary playlist;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool multiSelectMode;
  final bool staggered;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectable = !playlist.isLikedPlaylist;
    final isFeatured = playlist.isLikedPlaylist && !multiSelectMode;
    final isStaggered = staggered && !multiSelectMode;
    final coverIndent = (!isStaggered || isFeatured)
        ? 0.0
        : (index.clamp(0, 3) * 4.0);

    final cover = Container(
      width: 48,
      height: 48,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: UdPalette.vinylBody(context),
        boxShadow: [
          BoxShadow(
            color: const Color(0x470F1228),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipOval(
            child: Artwork(url: playlist.coverUrl, size: 42, borderRadius: 21),
          ),
          IgnorePointer(
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: const Color(0x59000000), width: 1),
              ),
            ),
          ),
        ],
      ),
    );

    Widget meta = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          playlist.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontSize: 14.5,
            letterSpacing: -.2,
            color: UdPalette.ink(context),
            height: 1.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          playlist.songCount == null
              ? (playlist.subtitle ?? '歌单')
              : '${playlist.songCount} 首歌',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontSize: 11.5,
            color: UdPalette.ink3(context),
            height: 1.2,
          ),
        ),
      ],
    );
    if (isStaggered && !isFeatured) {
      meta = Transform.rotate(
        angle: -10 * pi / 180,
        alignment: Alignment.centerLeft,
        child: meta,
      );
    }

    final rowContent = Row(
      children: [
        if (multiSelectMode)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: !selectable
                ? Icon(
                    Icons.lock_outline_rounded,
                    size: 22,
                    color: colorScheme.outline.withValues(alpha: .6),
                  )
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 150),
                    child: selected
                        ? Icon(
                            Icons.check_circle_rounded,
                            key: const ValueKey('checked'),
                            size: 25,
                            color: colorScheme.primary,
                          )
                        : Icon(
                            Icons.radio_button_unchecked_rounded,
                            key: const ValueKey('unchecked'),
                            size: 25,
                            color: colorScheme.outline,
                          ),
                  ),
          )
        else
          Padding(
            padding: EdgeInsets.only(left: coverIndent),
            child: cover,
          ),
        const SizedBox(width: 12),
        Expanded(child: meta),
        if (!multiSelectMode) ...[
          if (isFeatured) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: UdPalette.lilacSoft(context),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '默认',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: UdPalette.lilacFg(context),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: UdPalette.ink3(context),
          ),
        ],
      ],
    );

    if (isFeatured) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: UdPalette.cardShadow(context),
          ),
          child: Material(
            color: UdPalette.cardBg(context),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                child: rowContent,
              ),
            ),
          ),
        ),
      );
    }

    if (isStaggered) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
            child: rowContent,
          ),
        ),
      );
    }

    final radius = BorderRadius.circular(22);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: UdPalette.cardShadow(context),
      ),
      child: Material(
        color: UdPalette.cardBg(context),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
            child: rowContent,
          ),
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
