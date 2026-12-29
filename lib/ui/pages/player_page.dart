import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../adaptive_layout.dart';
import '../design_tokens.dart';
import '../widgets/crossfade_artwork.dart';
import '../widgets/ud_icon.dart';
import '../widgets/status_bar_overlay.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lyric/flutter_lyric.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../core/lyric_timeline.dart';
import '../../models/music_models.dart';
import '../../services/lyric_converter.dart';
import '../widgets/audio_effects_sheet.dart';
import '../widgets/audio_quality_sheet.dart';
import '../widgets/blurred_lyric_view.dart';
import '../widgets/baked_cover_image.dart';
import '../widgets/playback_speed_sheet.dart';
import '../widgets/player_queue_view.dart';
import '../widgets/sleep_timer_sheet.dart';
import '../widgets/favorite_button.dart';
import '../widgets/song_action_sheets.dart';
import '../widgets/state_selector.dart';
import '../widgets/toast.dart';
import '../widgets/marquee_text.dart';
import '../widgets/clickable_artist_text.dart';
import 'comment_page.dart';
import 'song_detail_page.dart';
import 'desktop_lyrics_settings_page.dart';

/// 首页覆盖层和独立路由共用读屏范围。
class PlayerRouteSemantics extends StatelessWidget {
  const PlayerRouteSemantics({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(scopesRoute: true, explicitChildNodes: true, child: child);
  }
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({
    super.key,
    required this.player,
    required this.auth,
    this.onClose,
    this.transition,
  });

  static const Key landscapeCoverKey = ValueKey('player_landscape_cover');

  final PlayerController player;
  final AuthController auth;
  final VoidCallback? onClose;
  final AnimationController? transition;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with WidgetsBindingObserver {
  static const _screenChannel = MethodChannel('kunkun_music/screen');
  Song? _currentSong;
  bool _isScreenOn = false;
  bool _isAppVisible = true;
  bool _isRouteCurrent = true;

  static bool _isLifecycleVisible(AppLifecycleState? state) {
    return state == null || state == AppLifecycleState.resumed;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isAppVisible = _isLifecycleVisible(WidgetsBinding.instance.lifecycleState);
    _currentSong = widget.player.currentSong;
    widget.player.addListener(_onPlayerStateChanged);
    _syncKeepScreenOn();
    // 不在此处调用 setPreferredOrientations：方向策略由 ThemeController 全局管理。
    // 如果这里解锁方向，即使用户在设置里没开横屏模式，旋转手机时播放页也会
    // 跟着旋转，影响竖屏体验。
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final isCurrent = route == null || route.isCurrent;
    if (_isRouteCurrent != isCurrent) {
      _isRouteCurrent = isCurrent;
      _syncKeepScreenOn();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = _isLifecycleVisible(state);
    if (_isAppVisible == visible) return;
    _isAppVisible = visible;
    _syncKeepScreenOn();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.player.removeListener(_onPlayerStateChanged);
    if (_isScreenOn) {
      unawaited(_setKeepScreenOn(false));
      _isScreenOn = false;
    }
    super.dispose();
  }

  void _syncKeepScreenOn() {
    final desired =
        widget.player.keepScreenOnEnabled && _isAppVisible && _isRouteCurrent;
    if (_isScreenOn == desired) return;
    _isScreenOn = desired;
    unawaited(_setKeepScreenOn(desired));
  }

  void _onPlayerStateChanged() {
    final newSong = widget.player.currentSong;
    _syncKeepScreenOn();
    if (!identical(_currentSong, newSong)) {
      setState(() {
        _currentSong = newSong;
      });
    }
  }

  Future<void> _setKeepScreenOn(bool enabled) async {
    try {
      await _screenChannel.invokeMethod<void>('setKeepScreenOn', enabled);
    } on MissingPluginException {
      // Non-Android targets can ignore this page-level screen setting.
    } on PlatformException {
      // Keeping playback usable is more important than failing the page open.
    }
  }

  @override
  Widget build(BuildContext context) {
    final close =
        widget.onClose ??
        () {
          final route = ModalRoute.of(context);
          if (route == null || route.isCurrent) {
            Navigator.of(context).pop();
          }
        };
    final song = _currentSong;
    final Widget body = song == null
        ? StatusBarOverlay(
            brightness: Brightness.dark,
            child: Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  const _FallbackBackground(),
                  SafeArea(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 5),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _GlassIconButton(
                              tooltip: '返回',
                              size: 40,
                              onPressed: close,
                              icon: Icons.keyboard_arrow_down_rounded,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  Icons.music_note_rounded,
                                  size: 48,
                                  color: Colors.white.withValues(alpha: .42),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '暂无正在播放的歌曲',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Colors.white.withValues(
                                          alpha: .72,
                                        ),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        : _PlayerBody(
            transition: widget.transition,
            player: widget.player,
            auth: widget.auth,
            song: song,
            onClose: close,
            onQueue: () => _showQueue(context),
          );
    final transition = widget.transition;
    if (transition == null) return body;
    final size = MediaQuery.sizeOf(context);
    final vertical =
        !AdaptiveLayout.isWatchSize(size) && size.height >= size.width;
    final curve = Curves.decelerate;
    return SlideTransition(
      position: transition.drive(
        Tween<Offset>(
          begin: vertical ? const Offset(0, 1) : const Offset(1, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: curve)),
      ),
      child: RepaintBoundary(child: ClipRect(child: body)),
    );
  }

  void _showQueue(BuildContext context) {
    showPlayerQueue(context, player: widget.player, auth: widget.auth);
  }
}

class _PlayerBody extends StatefulWidget {
  const _PlayerBody({
    required this.transition,
    required this.player,
    required this.auth,
    required this.song,
    required this.onClose,
    required this.onQueue,
  });

  final PlayerController player;
  final AuthController auth;
  final Song song;
  final VoidCallback onClose;
  final VoidCallback onQueue;
  final AnimationController? transition;

  @override
  State<_PlayerBody> createState() => _PlayerBodyState();
}

enum _DismissState { open, dragging, settling, closing }

/// 网格操作项的音质副标题：一行内同时表达设置档位与服务端真实回传档位。
///
/// 网格副标题只有一行，不能照搬横屏列表版的「请求 X，实际 Y」；
/// 降级时（如请求无损只回 320K）显示 `FLAC → 320K`，
/// 一致或接口未返回码率时只显示设置档位，避免无信息量的提示挤占空间。
String _gridQualitySubtitle(PlayerController player) {
  if (player.isLocalPlaybackFile || player.isPlayingDownload) {
    return player.playbackQualityBadge;
  }
  final badge = player.audioQuality.badge;
  final actual = player.currentActualQualityLabel;
  if (actual.isEmpty || actual == badge) return badge;
  return '$badge → $actual';
}

/// 播放页菜单的音质子标题：显示实际码率与设置档位是否一致。
String _actualQualitySubtitle(PlayerController player) {
  if (player.isLocalPlaybackFile) return '本地文件无法切换音质';
  if (player.isPlayingDownload) return '正在播放已下载文件';
  final actual = player.playbackQualityBadge;
  if (player.canRetryQuality) {
    return '已选 ${player.audioQuality.badge}，当前 $actual · 点按重试';
  }
  return player.playbackDetails;
}

class _PlayerBodyState extends State<_PlayerBody> with WidgetsBindingObserver {
  static const _posterPage = 0;
  static const _lyricPage = 1;
  static const _queuePage = 2;

  final _pageController = PageController();
  var _page = 0;
  var _pageScrolling = false;
  bool? _lastSystemUiLandscape;
  _DismissState _dismissState = _DismissState.open;
  double? _dragFraction;

  bool get _lyricPageVisible => _page == _lyricPage || _pageScrolling;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.transition?.addStatusListener(_onTransitionStatus);
    _onTransitionStatus(widget.transition?.status);
  }

  @override
  void didUpdateWidget(covariant _PlayerBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transition != widget.transition) {
      oldWidget.transition?.removeStatusListener(_onTransitionStatus);
      widget.transition?.addStatusListener(_onTransitionStatus);
      _onTransitionStatus(widget.transition?.status);
    }
  }

  void _onTransitionStatus(AnimationStatus? status) {
    // 收起时只平移最后一帧，避免每帧重新绘制封面和歌词。
    if (status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed) {
      // 系统返回或关闭按钮已开始收起，立刻作废手势，防止旧拖动写回进度或二次关闭。
      _dismissState = _DismissState.closing;
      _dragFraction = null;
    } else if (status == AnimationStatus.completed) {
      if (_dismissState != _DismissState.dragging) {
        _dismissState = _DismissState.open;
      }
    }
  }

  @override
  void didChangeMetrics() {
    if (_dismissState == _DismissState.dragging ||
        _dismissState == _DismissState.settling) {
      _restoreOpenImmediately();
    }
  }

  void _restoreOpenImmediately() {
    _dragFraction = null;
    final transition = widget.transition;
    if (transition == null) {
      _dismissState = _DismissState.open;
      return;
    }
    if (transition.status == AnimationStatus.reverse ||
        transition.status == AnimationStatus.dismissed) {
      _dismissState = _DismissState.closing;
      return;
    }
    _dismissState = _DismissState.open;
    if (transition.value != 1.0) {
      transition.value = 1.0;
    }
  }

  void _requestClose() {
    if (_dismissState == _DismissState.closing) return;
    _dismissState = _DismissState.closing;
    _dragFraction = null;
    widget.onClose();
  }

  void _goToPage(int page) {
    if (!_pageController.hasClients) return;
    unawaited(
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.transition?.removeStatusListener(_onTransitionStatus);
    if (_dismissState == _DismissState.dragging ||
        _dismissState == _DismissState.settling) {
      _restoreOpenImmediately();
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.height < 150 || size.width < 150) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: SizedBox.shrink(),
      );
    }
    final landscape = size.width > size.height;
    _syncSystemUi(landscape);
    // 横屏（普通横屏与车机模式）统一使用左封面右歌词的分栏布局。
    // 手表等极小屏（shortestSide < 300dp）：一屏放不下全部内容，
    // 播放页需要切换成"纵向可滚动 + 压缩尺寸"的布局。
    final isWatch = AdaptiveLayout.isWatchSize(size);

    final content = _buildContent(landscape, isWatch);
    if (isWatch || landscape) {
      if (_dismissState == _DismissState.dragging ||
          _dismissState == _DismissState.settling) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _restoreOpenImmediately();
        });
      }
      return content;
    }
    final canDrag =
        _page == _posterPage &&
        !_pageScrolling &&
        _dismissState != _DismissState.closing;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: canDrag ? _startDrag : null,
      onVerticalDragUpdate: canDrag ? _updateDrag : null,
      onVerticalDragEnd: canDrag ? _endDrag : null,
      onVerticalDragCancel: canDrag ? _cancelDrag : null,
      child: content,
    );
  }

  void _startDrag(DragStartDetails details) {
    if (_dismissState != _DismissState.open) return;
    final transition = widget.transition;
    if (transition != null && !transition.isCompleted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _dismissState = _DismissState.dragging;
    _dragFraction = 0;
  }

  void _updateDrag(DragUpdateDetails details) {
    if (_dismissState != _DismissState.dragging || _dragFraction == null) {
      return;
    }
    final transition = widget.transition;
    if (transition != null &&
        (transition.status == AnimationStatus.reverse ||
            transition.status == AnimationStatus.dismissed)) {
      _dismissState = _DismissState.closing;
      _dragFraction = null;
      return;
    }
    final fraction =
        (_dragFraction! + details.delta.dy / MediaQuery.sizeOf(context).height)
            .clamp(0.0, 1.0);
    _dragFraction = fraction;
    // decelerate 的剩余位移为 (1-t)²，反算进度让位移严格跟手。
    // 未松手前不让路由进入 dismissed 状态。
    transition?.value = math.max(.001, 1 - math.sqrt(fraction));
  }

  void _cancelDrag() {
    if (_dismissState != _DismissState.dragging) return;
    _dragFraction = null;
    final transition = widget.transition;
    if (transition == null) {
      _dismissState = _DismissState.open;
      return;
    }
    if (transition.status == AnimationStatus.reverse ||
        transition.status == AnimationStatus.dismissed) {
      _dismissState = _DismissState.closing;
      return;
    }
    _dismissState = _DismissState.settling;
    transition.animateTo(1, duration: const Duration(milliseconds: 190)).then((
      _,
    ) {
      if (mounted &&
          _dismissState == _DismissState.settling &&
          transition.isCompleted) {
        _dismissState = _DismissState.open;
      }
    });
  }

  void _endDrag(DragEndDetails details) {
    if (_dismissState != _DismissState.dragging) return;
    final fraction = _dragFraction;
    if (fraction == null) {
      _dismissState = _DismissState.open;
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    if (fraction >= .18 || (fraction > .025 && velocity > 750)) {
      _requestClose();
    } else {
      _cancelDrag();
    }
  }

  Widget _buildContent(bool isSplitLayout, bool isWatch) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final plLight = !isSplitLayout && !isWatch && !isDarkTheme;
    return StatusBarOverlay(
      brightness: plLight ? Brightness.light : Brightness.dark,
      child: Scaffold(
        backgroundColor: plLight ? const Color(0xFFECEBFA) : Colors.black,
        body: Stack(
          children: [
            ArtworkBackground(song: widget.song, portraitLight: plLight),
            SafeArea(
              // 横屏时同样需要处理顶部状态栏和底部系统导航栏（如车机空调控制栏）的遮挡。
              // 竖屏已由外层 Scaffold 处理，这里对所有方向统一保留 SafeArea。
              child: Column(
                children: [
                  if (!isSplitLayout)
                    _TopBar(
                      player: widget.player,
                      auth: widget.auth,
                      song: widget.song,
                      onClose: _requestClose,
                      onArtistTap: _openArtist,
                      compact: isWatch,
                      lightSurface: plLight,
                    ),
                  if (!isSplitLayout && !isWatch)
                    _PlayerPageDots(
                      count: 3,
                      current: _page,
                      color: plLight ? const Color(0xFF191B29) : Colors.white,
                      onSelect: _goToPage,
                    ),
                  Expanded(
                    child: isSplitLayout
                        ? _LandscapePlayerContent(
                            player: widget.player,
                            auth: widget.auth,
                            song: widget.song,
                            onClose: _requestClose,
                            onQueue: widget.onQueue,
                            onArtistTap: _openArtist,
                          )
                        : NotificationListener<ScrollNotification>(
                            onNotification: _handlePageScrollNotification,
                            child: PageView(
                              controller: _pageController,
                              allowImplicitScrolling: true,
                              onPageChanged: (value) =>
                                  _setPageState(page: value),
                              children: [
                                _PosterPlayerPage(
                                  key: const PageStorageKey(
                                    'poster-player-page',
                                  ),
                                  player: widget.player,
                                  song: widget.song,
                                  onQueue: () => _goToPage(_queuePage),
                                  isPageVisible:
                                      _page == _posterPage || _pageScrolling,
                                  isWatch: isWatch,
                                  lightPl: plLight,
                                ),
                                _LyricPlayerPage(
                                  key: const PageStorageKey(
                                    'lyric-player-page',
                                  ),
                                  player: widget.player,
                                  song: widget.song,
                                  isPageVisible: _lyricPageVisible,
                                  isWatch: isWatch,
                                  lightPl: plLight,
                                ),
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    plLight ? 16 : 20,
                                  ),
                                  child: Theme(
                                    data: plLight
                                        ? Theme.of(context)
                                        : ThemeData.dark(useMaterial3: true),
                                    child: Material(
                                      color: plLight
                                          ? UdPalette.cardBg(
                                              context,
                                            ).withValues(alpha: .88)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(28),
                                      clipBehavior: Clip.antiAlias,
                                      child: PlayerQueueView(
                                        key: const PageStorageKey(
                                          'player-queue-page',
                                        ),
                                        player: widget.player,
                                        auth: widget.auth,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _syncSystemUi(bool landscape) {
    if (_lastSystemUiLandscape == landscape) {
      return;
    }
    _lastSystemUiLandscape = landscape;
    // 保持 Android 沉浸式全屏，状态栏样式由 StatusBarOverlay 统一负责。
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    });
  }

  bool _handlePageScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.horizontal) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _cancelDrag();
      _setPageState(scrolling: true);
    } else if (notification is ScrollEndNotification) {
      _setPageState(scrolling: false);
    }
    return false;
  }

  void _setPageState({int? page, bool? scrolling}) {
    final nextPage = page ?? _page;
    final nextScrolling = scrolling ?? _pageScrolling;

    if (nextPage == _page && nextScrolling == _pageScrolling) {
      return;
    }

    setState(() {
      _page = nextPage;
      _pageScrolling = nextScrolling;
    });
  }

  Future<void> _openArtist(Song song) async {
    await openArtistDetail(
      context: context,
      api: widget.player.api,
      auth: widget.auth,
      player: widget.player,
      song: song,
    );
  }
}

const _lyricDisplayModeKey = 'settings.lyric_display_mode';

enum _LyricDisplayMode {
  lyricsWithTranslation,
  lyricsOnly,
  lyricsWithRomanization,
}

_LyricDisplayMode _parseLyricDisplayMode(String? raw) {
  for (final mode in _LyricDisplayMode.values) {
    if (mode.name == raw) return mode;
  }
  return _LyricDisplayMode.lyricsWithTranslation;
}

/// 根据当前歌曲实际具备的音轨计算本次生效的显示模式，不覆写用户的偏好设置。
_LyricDisplayMode _resolveLyricDisplayMode(
  List<LyricLine> lyrics,
  _LyricDisplayMode preferred,
) {
  final availableModes = _availableLyricDisplayModes(lyrics);
  if (availableModes.isEmpty) {
    return _LyricDisplayMode.lyricsOnly;
  }
  if (availableModes.contains(preferred)) {
    return preferred;
  }
  return _LyricDisplayMode.lyricsOnly;
}

List<_LyricDisplayMode> _availableLyricDisplayModes(List<LyricLine> lyrics) {
  if (lyrics.isEmpty) {
    return const [];
  }

  final modes = <_LyricDisplayMode>[];
  final hasTranslation = lyrics.any(
    (line) => line.translation != null && line.translation!.isNotEmpty,
  );
  final hasRomanization = lyrics.any(
    (line) => line.romanization != null && line.romanization!.isNotEmpty,
  );

  if (hasTranslation) {
    modes.add(_LyricDisplayMode.lyricsWithTranslation);
  }
  modes.add(_LyricDisplayMode.lyricsOnly);
  if (hasRomanization) {
    modes.add(_LyricDisplayMode.lyricsWithRomanization);
  }
  return modes;
}

String _lyricDisplayModeLabel(_LyricDisplayMode mode) {
  return switch (mode) {
    _LyricDisplayMode.lyricsWithTranslation => '歌词 + 翻译',
    _LyricDisplayMode.lyricsWithRomanization => '歌词 + 音译',
    _LyricDisplayMode.lyricsOnly => '仅歌词',
  };
}

double get _backgroundBlur =>
    ThemeController.maybeInstance?.playerBackgroundBlur ??
    ThemeController.defaultPlayerBackgroundBlur;

// 大图首帧就绪前，前景复用背景解码的原图。主题变化时两层一起更新。
int _coverPreviewPixels() => _backgroundBlur > 0 ? 360 : 720;

/// 新旧封面各自保留烘焙结果，背景和前景使用相同的过渡规则。
class ArtworkBackground extends StatelessWidget {
  const ArtworkBackground({
    super.key,
    required this.song,
    this.portraitLight = false,
  });

  final Song song;
  final bool portraitLight;

  @override
  Widget build(BuildContext context) {
    final layer = ArtworkTransition(
      song: song,
      fit: StackFit.expand,
      builder: (url) => _BakedBackgroundLayer(url: url),
    );
    return RepaintBoundary(
      child: ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (portraitLight)
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFECEBFA)),
              )
            else
              const _FallbackBackground(),
            portraitLight ? Opacity(opacity: .36, child: layer) : layer,
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: portraitLight
                      ? const [0, .52, 1]
                      : const [0, .16, .4, .72, 1],
                  colors: portraitLight
                      ? const [
                          Color(0xB8ECEBFA),
                          Color(0xE0F6F7FB),
                          Color(0xF5ECEBFA),
                        ]
                      : const [
                          Color(0x55090C12),
                          Color(0x4D090C12),
                          Color(0x29090C12),
                          Color(0x51090C12),
                          Color(0x6B090C12),
                        ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 封面页 / 歌词页 / 队列页指示小圆点（激活态拉长为胶囊）。
class _PlayerPageDots extends StatelessWidget {
  const _PlayerPageDots({
    required this.count,
    required this.current,
    required this.color,
    required this.onSelect,
  });

  final int count;
  final int current;
  final Color color;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 1, bottom: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: current == i ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: current == i ? 1 : .35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BakedBackgroundLayer extends StatelessWidget {
  const _BakedBackgroundLayer({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final coverUrl = url;
    if (coverUrl == null || coverUrl.isEmpty) return const SizedBox.shrink();
    final blur = _backgroundBlur;
    final maxDimension = MediaQuery.sizeOf(context).longestSide;
    final decodeSize = _coverPreviewPixels();
    // 屏幕上的逻辑像素换算为烘焙图像的像素。
    final sigma = maxDimension > 0 ? blur * decodeSize / maxDimension : 0.0;
    final bakeSigma = sigma;
    return ClipRect(
      child: BakedCoverImage(
        url: coverUrl,
        decodeWidth: decodeSize,
        decodeHeight: decodeSize,
        blurSigma: bakeSigma,
        // 保留封面色彩，并抬高暗部亮度。
        // dart format off
        colorFilter: const ColorFilter.matrix([
          .70, -.20, -.02, 0, 46,
          -.06, .56, -.02, 0, 46,
          -.06, -.20, .74, 0, 46,
          0, 0, 0, 1, 0,
        ]),
        // dart format on
        filterQuality: blur > 0 ? FilterQuality.low : FilterQuality.medium,
      ),
    );
  }
}

class _FallbackBackground extends StatelessWidget {
  const _FallbackBackground();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(const Color(0xFF414852), accent, .26)!,
            Color.lerp(const Color(0xFF293440), accent, .16)!,
            const Color(0xFF222832),
          ],
        ),
      ),
    );
  }
}

class _LandscapePlayerContent extends StatelessWidget {
  const _LandscapePlayerContent({
    required this.player,
    required this.auth,
    required this.song,
    required this.onClose,
    required this.onQueue,
    required this.onArtistTap,
  });

  final PlayerController player;
  final AuthController auth;
  final Song song;
  final VoidCallback onClose;
  final VoidCallback onQueue;
  final ValueChanged<Song> onArtistTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 350;
        final header = _LandscapeHeader(
          player: player,
          auth: auth,
          song: song,
          onClose: onClose,
          compact: compact,
          trackInfo: _trackInfo(context, compact: compact),
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 24,
            compact ? 4 : 10,
            compact ? 16 : 30,
            compact ? 24 : 36,
          ),
          child: Column(
            children: [
              header,
              SizedBox(height: compact ? 2 : 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      flex: 9,
                      child: _LandscapeArtworkShowcase(
                        player: player,
                        song: song,
                        compact: compact,
                      ),
                    ),
                    SizedBox(width: compact ? 18 : 34),
                    Expanded(
                      flex: 12,
                      child: _LandscapeRightPanel(
                        player: player,
                        auth: auth,
                        onQueue: onQueue,
                        compact: compact,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _trackInfo(BuildContext context, {required bool compact}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MarqueeText(
          text: song.title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Colors.white.withValues(alpha: .96),
            fontSize: compact ? 14 : 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (!compact)
          ClickableArtistText(
            song: song,
            api: player.api,
            auth: auth,
            player: player,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: .58),
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }
}

class _LandscapeHeader extends StatelessWidget {
  const _LandscapeHeader({
    required this.player,
    required this.auth,
    required this.song,
    required this.onClose,
    required this.compact,
    required this.trackInfo,
  });

  final PlayerController player;
  final AuthController auth;
  final Song song;
  final VoidCallback onClose;
  final bool compact;
  final Widget trackInfo;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: auth,
      builder: (context, _) {
        final liked = auth.isLiked(song);
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 40 : 48),
          child: Row(
            children: [
              _LandscapeHeaderButton(
                tooltip: '返回',
                size: compact ? 36 : 42,
                iconSize: compact ? 20 : 22,
                onPressed: onClose,
                icon: Icons.keyboard_arrow_left_rounded,
              ),
              SizedBox(width: compact ? 10 : 18),
              Expanded(child: trackInfo),
              _LandscapeHeaderButton(
                tooltip: liked ? '取消收藏' : '收藏',
                size: compact ? 36 : 42,
                iconSize: compact ? 20 : 22,
                onPressed:
                    FavoriteAction.canToggle(song) && !auth.isLikePending(song)
                    ? () => FavoriteAction.toggle(context, auth, song)
                    : null,
                iconColor: liked ? Colors.redAccent : Colors.white,
                icon: liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              SizedBox(width: compact ? 6 : 8),
              _LandscapeHeaderButton(
                tooltip: '更多',
                size: compact ? 36 : 42,
                iconSize: compact ? 20 : 22,
                onPressed: () => _showMoreSheet(context),
                icon: Icons.more_horiz_rounded,
              ),
            ],
          ),
        );
      },
    );
  }

  void _showMoreSheet(BuildContext context) {
    showSongActionSheet(
      context: context,
      song: song,
      actions: [
        SongSheetAction(
          icon: Icons.speed_rounded,
          title: '倍速播放',
          subtitle: player.playbackSpeedLabel,
          onTap: () => showPlaybackSpeedSheet(context: context, player: player),
        ),
        SongSheetAction(
          icon: Icons.high_quality_rounded,
          title: '音质：${player.playbackQualityLabel}',
          subtitle: _actualQualitySubtitle(player),
          onTap: () => showPlaybackQualityPicker(context, player),
        ),
        SongSheetAction(
          icon: Icons.auto_awesome_rounded,
          title: '试听高潮',
          subtitle: '播放歌曲高潮片段',
          onTap: () async {
            final ok = await player.playClimaxPreview();
            if (!ok) Toast.error('暂无高潮片段');
          },
        ),
        if (player.isAudioEffectsSupported)
          SongSheetAction(
            icon: Icons.graphic_eq_rounded,
            title: '音效',
            subtitle: player.audioEffectsLabel,
            onTap: () =>
                showAudioEffectsSheet(context: context, player: player),
          ),
        if (song.source == SongSource.kugou)
          SongSheetAction(
            icon: Icons.playlist_add_rounded,
            title: '添加到歌单',
            onTap: () => showAddToPlaylistSheet(
              context: context,
              auth: auth,
              song: song,
            ),
          ),
        SongSheetAction(
          icon: Icons.bedtime_rounded,
          title: '定时播放',
          subtitle: player.isSleepTimerActive
              ? '剩余 ${_formatSleepRemaining(player.sleepTimerRemaining)}'
              : player.isSleepFinishCurrentSong
              ? '播完歌曲后停止'
              : null,
          onTap: () => showSleepTimerSheet(context: context, player: player),
        ),
        if (player.isDesktopLyricsSupported) ...[
          SongSheetAction(
            icon: player.desktopLyricsEnabled
                ? Icons.lyrics_rounded
                : Icons.lyrics_outlined,
            title: '桌面歌词',
            subtitle: player.desktopLyricsEnabled ? '已开启' : '已关闭',
            onTap: () async {
              // 操作面板已关闭，不能再 pop 承载播放器的页面。
              await player.setDesktopLyricsEnabled(
                !player.desktopLyricsEnabled,
              );
            },
          ),
          if (player.desktopLyricsEnabled &&
              player.isDesktopLyricsStyleSupported)
            SongSheetAction(
              icon: Icons.tune_rounded,
              title: '歌词设置',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DesktopLyricsSettingsPage(player: player),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _LandscapeHeaderButton extends StatelessWidget {
  const _LandscapeHeaderButton({
    required this.tooltip,
    required this.size,
    required this.iconSize,
    required this.onPressed,
    required this.icon,
    this.iconColor = Colors.white,
  });

  final String tooltip;
  final double size;
  final double iconSize;
  final VoidCallback? onPressed;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: .075),
        shape: CircleBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: .13)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox.square(
          dimension: size,
          child: IconButton(
            iconSize: iconSize,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(width: size, height: size),
            onPressed: onPressed,
            icon: AppIcon(
              icon,
              color: onPressed == null
                  ? iconColor.withValues(alpha: .4)
                  : iconColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _LandscapeArtworkShowcase extends StatefulWidget {
  const _LandscapeArtworkShowcase({
    required this.player,
    required this.song,
    required this.compact,
  });

  final PlayerController player;
  final Song song;
  final bool compact;

  @override
  State<_LandscapeArtworkShowcase> createState() =>
      _LandscapeArtworkShowcaseState();
}

class _LandscapeArtworkShowcaseState extends State<_LandscapeArtworkShowcase> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0.0;
        if (velocity < -200) {
          widget.player.next();
        } else if (velocity > 200) {
          widget.player.previous();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available = math.min(
            constraints.maxWidth,
            constraints.maxHeight,
          );
          final coverSize = (available * (widget.compact ? .82 : .9))
              .clamp(140.0, 360.0)
              .toDouble();

          return Center(
            child: RepaintBoundary(
              child: ExcludeSemantics(
                child: Container(
                  width: coverSize,
                  height: coverSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      widget.compact ? 16 : 22,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .12),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x38070C16),
                        blurRadius: 36,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      widget.compact ? 15 : 21,
                    ),
                    child: CrossfadeArtwork(
                      key: PlayerPage.landscapeCoverKey,
                      song: widget.song,
                      size: double.infinity,
                      previewPixels: _coverPreviewPixels,
                      borderRadius: widget.compact ? 15 : 21,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LandscapeRightPanel extends StatelessWidget {
  const _LandscapeRightPanel({
    required this.player,
    required this.auth,
    required this.onQueue,
    required this.compact,
  });

  final PlayerController player;
  final AuthController auth;
  final VoidCallback onQueue;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final song = player.currentSong;
    return LayoutBuilder(
      builder: (context, constraints) {
        final veryTight = constraints.maxHeight < 250;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _LandscapeLyricPanel(
                player: player,
                songHash: song?.hash ?? '',
                lyrics: player.lyrics,
                compact: compact || veryTight,
              ),
            ),
            SizedBox(height: veryTight ? 2 : 6),
            _Progress(player: player, bright: true, compact: true),
            SizedBox(height: veryTight ? 0 : 4),
            _Controls(
              player: player,
              bright: true,
              onQueue: onQueue,
              compactOverride: true,
              denseOverride: veryTight,
            ),
          ],
        );
      },
    );
  }
}

class _LandscapeLyricPanel extends StatefulWidget {
  const _LandscapeLyricPanel({
    required this.player,
    required this.songHash,
    required this.lyrics,
    required this.compact,
  });

  final PlayerController player;
  final String songHash;
  final List<LyricLine> lyrics;
  final bool compact;

  @override
  State<_LandscapeLyricPanel> createState() => _LandscapeLyricPanelState();
}

// 分栏和竖屏共用定位规则。连续播放只更新进度，手动定位和补偿变化
// 则结束浏览，并让视口立即跟上新的当前行。
class _PlayerLyricController extends LyricController {
  int? _seekRevision;
  int? _offsetMs;

  void resetForEmptyLyrics() {
    // 视图卸载后就收不到新歌词的重置事件了，先取消浏览并清掉旧曲行号。
    stopSelection();
    selectedIndexNotifier.value = 0;
  }

  void syncPosition(PlayerController player) {
    setProgress(player.lyricPosition);
    final jump =
        player.isScrubbing ||
        _seekRevision != player.seekRevision ||
        _offsetMs != player.lyricOffsetMs;
    _seekRevision = player.seekRevision;
    _offsetMs = player.lyricOffsetMs;
    if (jump) stopSelection();
  }
}

LyricStyle _playbackLyricStyle(LyricStyle style) => style;

class _LandscapeLyricPanelState extends State<_LandscapeLyricPanel>
    with SingleTickerProviderStateMixin {
  static const _lyricScaleKey = 'settings.lyric_scale';

  late final _PlayerLyricController _lyricController;
  late final Ticker _ticker;
  late bool _playing;
  final _selectedCenter = ValueNotifier<double?>(null);
  bool get _useBlurredLandscapeView => true;

  /// 已加载歌词的快照：用于区分"歌词为空但准备中"与"歌词为空且加载完成"。
  List<LyricLine> _loadedLyrics = const [];

  /// 上次的准备状态快照：isPreparing 变化时也要刷新（"正在准备音乐..."->"暂无歌词"）。
  bool _lastPreparing = false;
  double _lyricScale = 1.0;
  _LyricDisplayMode _preferredDisplayMode =
      _LyricDisplayMode.lyricsWithTranslation;
  bool _userChangedScale = false;
  bool _userChangedDisplayMode = false;

  @override
  void initState() {
    super.initState();
    _playing = widget.player.isPlaying;
    _loadedLyrics = widget.lyrics;
    _lastPreparing = widget.player.isPreparing;
    _loadLyricPreferences();
    _lyricController = _PlayerLyricController();
    _lyricController.setOnTapLineCallback(_jumpToLine);
    if (!_useBlurredLandscapeView) {
      _lyricController.isSelectingNotifier.addListener(_syncTicker);
    }
    // 横屏分栏布局下，歌词并非由父级 rebuild 传入（_PlayerPage 仅在
    // currentSong 变化时 setState），切歌后 isPreparing/lyrics 的后续变化
    // 必须由本组件自己监听 player，否则歌词会一直卡在"正在准备音乐..."。
    widget.player.addListener(_onPlayerChanged);
    widget.player.positionNotifier.addListener(_onScrubPositionChanged);
    _syncLyrics();
    _ticker = createTicker(_onTick);
    _syncTicker();
  }

  Future<void> _loadLyricPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final scale = prefs.getDouble(_lyricScaleKey) ?? 1.0;
    final preferred = _parseLyricDisplayMode(
      prefs.getString(_lyricDisplayModeKey),
    );
    setState(() {
      if (!_userChangedScale) _lyricScale = scale;
      if (!_userChangedDisplayMode) {
        _preferredDisplayMode = preferred;
        _syncLyrics();
      }
    });
  }

  Future<void> _setLyricScale(double scale) async {
    _userChangedScale = true;
    final clamped = scale.clamp(0.7, 1.6);
    setState(() => _lyricScale = clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_lyricScaleKey, clamped);
  }

  Future<void> _setPreferredDisplayMode(_LyricDisplayMode mode) async {
    _userChangedDisplayMode = true;
    setState(() {
      _preferredDisplayMode = mode;
      _syncLyrics();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lyricDisplayModeKey, mode.name);
  }

  void _toggleDisplayMode() {
    final modes = _availableLyricDisplayModes(_loadedLyrics);
    if (modes.length <= 1) return;
    final effective = _resolveLyricDisplayMode(
      _loadedLyrics,
      _preferredDisplayMode,
    );
    final idx = modes.indexOf(effective);
    final nextIdx = idx >= 0 ? (idx + 1) % modes.length : 0;
    unawaited(_setPreferredDisplayMode(modes[nextIdx]));
  }

  @override
  void didUpdateWidget(covariant _LandscapeLyricPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_onPlayerChanged);
      oldWidget.player.positionNotifier.removeListener(_onScrubPositionChanged);
      widget.player.addListener(_onPlayerChanged);
      widget.player.positionNotifier.addListener(_onScrubPositionChanged);
    }
    if (oldWidget.songHash != widget.songHash ||
        oldWidget.lyrics != widget.lyrics) {
      _loadedLyrics = widget.lyrics;
      _syncLyrics();
    }
    _syncTicker();
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayerChanged);
    widget.player.positionNotifier.removeListener(_onScrubPositionChanged);
    _selectedCenter.dispose();
    _lyricController.isSelectingNotifier.removeListener(_syncTicker);
    _ticker.dispose();
    _lyricController.dispose();
    super.dispose();
  }

  void _jumpToLine(Duration time) {
    unawaited(widget.player.seek(widget.player.lyricSeekTarget(time)));
  }

  /// player 状态变化（切歌/加载完成/歌词到达）时自动刷新，不依赖父级 rebuild。
  void _onPlayerChanged() {
    if (!mounted) return;
    final incoming = widget.player.lyrics;
    final lyricsChanged =
        !identical(incoming, _loadedLyrics) &&
        !listEquals(incoming, _loadedLyrics);
    final changed =
        lyricsChanged || _lastPreparing != widget.player.isPreparing;
    if (changed ||
        (_useBlurredLandscapeView && _playing != widget.player.isPlaying)) {
      setState(() {
        _playing = widget.player.isPlaying;
        if (changed) {
          _loadedLyrics = lyricsChanged ? incoming : _loadedLyrics;
          _lastPreparing = widget.player.isPreparing;
          _syncLyrics();
        }
      });
    }
    _syncTicker();
  }

  void _onScrubPositionChanged() {
    if (!mounted || !_useBlurredLandscapeView || !widget.player.isScrubbing) {
      return;
    }
    if (_loadedLyrics.isNotEmpty) {
      _lyricController.syncPosition(widget.player);
    }
  }

  void _syncLyrics() {
    final lyrics = _loadedLyrics;
    if (lyrics.isEmpty) {
      _lyricController.resetForEmptyLyrics();
    } else {
      final mode = _resolveLyricDisplayMode(lyrics, _preferredDisplayMode);
      final model = convertToFlutterLyricModel(
        lyrics,
        showTranslation: mode == _LyricDisplayMode.lyricsWithTranslation,
        showRomanization: mode == _LyricDisplayMode.lyricsWithRomanization,
      );
      _lyricController.loadLyricModel(model);
    }
  }

  void _syncTicker() {
    final player = widget.player;
    if (_loadedLyrics.isNotEmpty &&
        (_useBlurredLandscapeView || !player.isScrubbing)) {
      _lyricController.syncPosition(player);
    }
    final shouldTick =
        widget.player.isPlaying &&
        _loadedLyrics.isNotEmpty &&
        !widget.player.isScrubbing &&
        // 浏览歌词时只固定视口，实际播放行和逐字高亮继续按音频时间更新。
        (_useBlurredLandscapeView ||
            !_lyricController.isSelectingNotifier.value);
    if (shouldTick && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.player.isScrubbing) {
      return;
    }
    _lyricController.setProgress(widget.player.lyricPosition);
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final lyrics = _loadedLyrics;
    if (lyrics.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(
          player.isPreparing ? '正在准备音乐...' : '暂无歌词',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white.withValues(alpha: .62),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    final baseSize = widget.compact ? 26.0 : 34.0;
    final fontSize = baseSize * _lyricScale;
    final inactiveFontSize = (widget.compact ? 18.0 : 24.0) * _lyricScale;
    final translationFontSize = (widget.compact ? 14.0 : 18.0) * _lyricScale;
    final availableModes = _availableLyricDisplayModes(lyrics);
    final canToggleMode = availableModes.length > 1;
    final displayMode = _resolveLyricDisplayMode(lyrics, _preferredDisplayMode);

    final style = LyricStyles.default1.copyWith(
      textStyle: Theme.of(context).textTheme.titleLarge!.copyWith(
        color: Colors.white.withValues(alpha: .36),
        fontSize: inactiveFontSize,
        height: 1.24,
        fontWeight: FontWeight.w600,
      ),
      activeStyle: Theme.of(context).textTheme.headlineMedium!.copyWith(
        color: Colors.white.withValues(alpha: .55),
        fontSize: fontSize,
        height: 1.24,
        fontWeight: FontWeight.w700,
      ),
      translationStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
        color: Colors.white.withValues(alpha: .48),
        fontSize: translationFontSize,
        height: 1.24,
        fontWeight: FontWeight.w500,
      ),
      lineGap: widget.compact ? 10 : 16,
      contentPadding: EdgeInsets.fromLTRB(
        24,
        // 首句同样允许滚到中线，不能被默认的 32 点上边距卡在顶部。
        widget.compact ? 16 : 32,
        _useBlurredLandscapeView ? 78 : 24,
        widget.compact ? 16 : 32,
      ),
      fadeRange: FadeRange(top: 32, bottom: 32),
      textAlign: TextAlign.left,
      contentAlignment: CrossAxisAlignment.start,
      activeHighlightColor: Colors.white,
      enableSwitchAnimation: true,
      switchEnterDuration: const Duration(milliseconds: 320),
      switchExitDuration: const Duration(milliseconds: 280),
      switchEnterCurve: Curves.easeOutCubic,
      switchExitCurve: Curves.easeOutCubic,
    );
    final view = _useBlurredLandscapeView
        ? _withLyricSelection(
            controller: _lyricController,
            player: player,
            lyrics: lyrics,
            compact: true,
            selectedCenter: _selectedCenter,
            jumpToLine: _jumpToLine,
            child: BlurredLyricView(
              onSelectedCenterChanged: (center) =>
                  _selectedCenter.value = center,
              controller: _lyricController,
              playing: player.isPlaying,
              style: _playbackLyricStyle(style),
              maxBlurSigma: 0,
            ),
          )
        : ExcludeSemantics(
            // Windows 上隔离歌词高频重绘，避免触发 AXTree 竞态。
            child: LyricView(controller: _lyricController, style: style),
          );
    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_useBlurredLandscapeView)
          ValueListenableBuilder<bool>(
            valueListenable: _lyricController.isSelectingNotifier,
            builder: (_, selecting, _) => selecting
                ? Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _GlassIconButton(
                      tooltip: '回到当前歌词',
                      size: 32,
                      onPressed: _lyricController.stopSelection,
                      icon: Icons.my_location_rounded,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        _GlassIconButton(
          tooltip: '缩小歌词',
          size: 32,
          onPressed: () => _setLyricScale(_lyricScale - 0.1),
          icon: Icons.text_decrease_rounded,
        ),
        const SizedBox(width: 6),
        _GlassIconButton(
          tooltip: '放大歌词',
          size: 32,
          onPressed: () => _setLyricScale(_lyricScale + 0.1),
          icon: Icons.text_increase_rounded,
        ),
        if (canToggleMode) ...[
          const SizedBox(width: 6),
          _GlassIconButton(
            tooltip: '切换歌词模式（当前：${_lyricDisplayModeLabel(displayMode)}）',
            size: 32,
            onPressed: _toggleDisplayMode,
            icon: switch (displayMode) {
              _LyricDisplayMode.lyricsWithTranslation =>
                Icons.translate_rounded,
              _LyricDisplayMode.lyricsWithRomanization =>
                Icons.record_voice_over_rounded,
              _LyricDisplayMode.lyricsOnly => Icons.lyrics_rounded,
            },
          ),
        ],
      ],
    );
    return Stack(
      children: [
        view,
        Positioned(right: 4, bottom: 4, child: tools),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.player,
    required this.auth,
    required this.song,
    required this.onClose,
    required this.onArtistTap,
    this.compact = false,
    this.lightSurface = false,
  });

  final PlayerController player;
  final AuthController auth;
  final Song song;
  final VoidCallback onClose;
  final ValueChanged<Song> onArtistTap;

  /// 手表等极小屏：压缩内边距与按钮尺寸，避免横向溢出。
  final bool compact;
  final bool lightSurface;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: auth,
      builder: (context, _) {
        final liked = auth.isLiked(song);
        final buttonSize = compact ? 32.0 : 38.0;
        final titleColor = lightSurface
            ? const Color(0xFF191B29)
            : Colors.white.withValues(alpha: .96);
        final artistColor = lightSurface
            ? const Color(0xFF191B29).withValues(alpha: .62)
            : Colors.white.withValues(alpha: .82);
        return Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(8, 3, 8, 3)
              : const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              _GlassIconButton(
                tooltip: '返回',
                size: buttonSize,
                lightSurface: lightSurface,
                onPressed: onClose,
                icon: Icons.keyboard_arrow_down_rounded,
              ),
              SizedBox(
                width: compact
                    ? 6
                    : (MediaQuery.sizeOf(context).width >= 350 ? 10 : 8),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MarqueeText(
                      text: song.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: titleColor,
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 13 : 15.5,
                      ),
                    ),
                    Center(
                      child: ClickableArtistText(
                        song: song,
                        api: player.api,
                        auth: auth,
                        player: player,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: artistColor,
                          fontWeight: FontWeight.w600,
                          fontSize: compact ? 10 : 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _GlassIconButton(
                tooltip: liked ? '取消收藏' : '收藏',
                size: buttonSize,
                lightSurface: lightSurface,
                liked: liked,
                onPressed:
                    FavoriteAction.canToggle(song) && !auth.isLikePending(song)
                    ? () => FavoriteAction.toggle(context, auth, song)
                    : null,
                iconColor: liked
                    ? UdPalette.heart
                    : (lightSurface ? const Color(0xFF3F3D56) : Colors.white),
                icon: liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              SizedBox(width: compact ? 4 : 10),
              _GlassIconButton(
                tooltip: '更多',
                size: buttonSize,
                lightSurface: lightSurface,
                onPressed: () => _showMoreSheet(context),
                icon: Icons.more_horiz_rounded,
              ),
            ],
          ),
        );
      },
    );
  }

  void _showMoreSheet(BuildContext context) {
    showSongActionSheet(
      context: context,
      song: song,
      actions: [
        // Grid actions
        SongSheetAction(
          icon: Icons.speed_rounded,
          title: '倍速',
          subtitle: player.playbackSpeedLabel,
          isGrid: true,
          onTap: () => showPlaybackSpeedSheet(context: context, player: player),
        ),
        SongSheetAction(
          icon: Icons.high_quality_rounded,
          title: '音质',
          subtitle: _gridQualitySubtitle(player),
          isGrid: true,
          onTap: () => showPlaybackQualityPicker(context, player),
        ),
        if (player.isAudioEffectsSupported)
          SongSheetAction(
            icon: Icons.graphic_eq_rounded,
            title: '音效',
            isGrid: true,
            onTap: () =>
                showAudioEffectsSheet(context: context, player: player),
          ),
        SongSheetAction(
          icon: Icons.auto_awesome_rounded,
          title: '高潮',
          isGrid: true,
          onTap: () async {
            if (!player.isClimaxSupported) {
              Toast.error(
                player.currentSong?.source == SongSource.netease
                    ? '网易云歌曲暂不支持高潮片段'
                    : '这首歌暂不支持高潮片段',
              );
              return;
            }
            final ok = await player.playClimaxPreview();
            if (!ok) Toast.error('暂无高潮片段');
          },
        ),
        SongSheetAction(
          icon: Icons.bedtime_rounded,
          title: '定时',
          isGrid: true,
          onTap: () => showSleepTimerSheet(context: context, player: player),
        ),

        if (player.isDesktopLyricsSupported) ...[
          SongSheetAction(
            icon: player.desktopLyricsEnabled
                ? Icons.lyrics_rounded
                : Icons.lyrics_outlined,
            title: '桌面歌词',
            isGrid: true,
            onTap: () async {
              // 操作面板已关闭，不能再 pop 承载播放器的页面。
              await player.setDesktopLyricsEnabled(
                !player.desktopLyricsEnabled,
              );
            },
          ),
          if (player.desktopLyricsEnabled &&
              player.isDesktopLyricsStyleSupported)
            SongSheetAction(
              icon: Icons.tune_rounded,
              title: '歌词设置',
              isGrid: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DesktopLyricsSettingsPage(player: player),
                ),
              ),
            ),
        ],
        // List actions
        SongSheetAction(
          icon: Icons.info_outline_rounded,
          title: '详细信息',
          subtitle: '专辑、发行年份、时长、音源',
          onTap: () => openSongDetailPage(context, song, api: player.api),
        ),
        if (supportsComments(song))
          SongSheetAction(
            icon: Icons.comment_outlined,
            title: '查看评论',
            subtitle: '热门 / 最新、楼层回复',
            onTap: () => openCommentPage(context, song),
          ),
        if (song.source == SongSource.kugou)
          SongSheetAction(
            icon: Icons.playlist_add_rounded,
            title: '添加到歌单',
            onTap: () => showAddToPlaylistSheet(
              context: context,
              auth: auth,
              song: song,
            ),
          ),
      ],
    );
  }
}

String _formatSleepRemaining(Duration? remaining) {
  if (remaining == null || remaining <= Duration.zero) return '';
  final minutes = remaining.inMinutes;
  final seconds = remaining.inSeconds.remainder(60);
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

bool _isPhonePortrait(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.height > size.width &&
      !AdaptiveLayout.isWatchSize(size) &&
      !AdaptiveLayout.isTablet(context);
}

class _PosterPlayerPage extends StatefulWidget {
  const _PosterPlayerPage({
    super.key,
    required this.player,
    required this.song,
    required this.onQueue,
    this.isPageVisible = true,
    this.lightPl = false,
    this.isWatch = false,
  });

  final PlayerController player;
  final Song song;
  final VoidCallback onQueue;
  final bool isPageVisible;

  /// 手表等极小屏：整页改为纵向滚动，控件尺寸同时压缩。
  final bool isWatch;
  final bool lightPl;

  @override
  State<_PosterPlayerPage> createState() => _PosterPlayerPageState();
}

class _PosterPlayerPageState extends State<_PosterPlayerPage>
    with AutomaticKeepAliveClientMixin {
  void _openMoreMenu(BuildContext context) {
    showSongActionSheet(
      context: context,
      song: widget.song,
      actions: [
        SongSheetAction(
          icon: Icons.speed_rounded,
          title: '倍速',
          subtitle: widget.player.playbackSpeedLabel,
          isGrid: true,
          onTap: () =>
              showPlaybackSpeedSheet(context: context, player: widget.player),
        ),
        SongSheetAction(
          icon: Icons.high_quality_rounded,
          title: '音质',
          subtitle: _gridQualitySubtitle(widget.player),
          isGrid: true,
          onTap: () => showPlaybackQualityPicker(context, widget.player),
        ),
        if (widget.player.isAudioEffectsSupported)
          SongSheetAction(
            icon: Icons.graphic_eq_rounded,
            title: '音效',
            isGrid: true,
            onTap: () =>
                showAudioEffectsSheet(context: context, player: widget.player),
          ),
        SongSheetAction(
          icon: Icons.bedtime_outlined,
          title: '定时关闭',
          subtitle: widget.player.sleepTimerRemaining == null
              ? null
              : formatDuration(widget.player.sleepTimerRemaining!),
          isGrid: true,
          onTap: () =>
              showSleepTimerSheet(context: context, player: widget.player),
        ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (widget.isWatch) {
          return _buildWatchScrollable(constraints);
        }

        final compact = constraints.maxHeight < 620;
        // 极矮横屏（某些分辨率）下：唱片区弹性缩放，控制按钮永不被挤出屏幕
        final tiny = constraints.maxHeight < 460;
        final portrait = constraints.maxHeight > constraints.maxWidth;
        final phonePortrait = _isPhonePortrait(context);
        // 竖屏将进度条和播控提到单手自然握持区，消除评论与进度条之间的空档，同时封顶底部留白。
        final lift = portrait
            ? ((constraints.maxHeight - 580) * .38).clamp(0.0, 56.0)
            : 0.0;
        final artworkMaxWidth = portrait
            ? math.min(constraints.maxWidth * (phonePortrait ? .8 : .74), 400.0)
            : math.min(constraints.maxWidth - 56, 400.0);
        final artworkRadius = compact ? 14.0 : 18.0;

        final Widget artwork = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: artworkMaxWidth),
          child: AspectRatio(
            aspectRatio: 1,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openMoreMenu(context),
              child: portrait
                  ? Hero(
                      tag: 'player_cover',
                      child: ListenableBuilder(
                        listenable: widget.player,
                        builder: (context, _) => _TurntableArtwork(
                          song: widget.song,
                          isPlaying: widget.player.isPlaying,
                        ),
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(artworkRadius),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x38070C16),
                            blurRadius: 30,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(artworkRadius),
                        child: Hero(
                          tag: 'player_cover',
                          child: CrossfadeArtwork(
                            song: widget.song,
                            size: double.infinity,
                            previewPixels: _coverPreviewPixels,
                            borderRadius: artworkRadius,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(28, 8, 28, 18 + lift),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, space) {
                    if (tiny) return Center(child: artwork);
                    final gap = compact ? 12.0 : 20.0;
                    // 手机歌词随封面实际宽度对齐，平板和桌面保留整行预览。
                    final available =
                        space.maxHeight -
                        gap -
                        _PosterLyricPreview.heightFor(compact);
                    return SizedBox(
                      width: phonePortrait
                          ? math.min(artworkMaxWidth, math.max(0.0, available))
                          : space.maxWidth,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: artwork),
                          SizedBox(height: gap),
                          _PosterLyricPreview(
                            player: widget.player,
                            isPageVisible: widget.isPageVisible,
                            compact: compact,
                            lightPl: widget.lightPl,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              _CommentEntry(
                player: widget.player,
                song: widget.song,
                lightPl: widget.lightPl,
              ),
              SizedBox(height: tiny ? 2 : (compact ? 2 : 6)),
              _Progress(
                player: widget.player,
                bright: true,
                lightPl: widget.lightPl,
              ),
              const SizedBox(height: 10),
              _Controls(
                player: widget.player,
                bright: true,
                lightPl: widget.lightPl,
                spreadOut: portrait && !widget.isWatch,
                onQueue: widget.onQueue,
              ),
            ],
          ),
        );
      },
    );
  }

  /// 手表等极小屏布局：内容一屏放不下，改为纵向滚动。
  ///
  /// 封面按屏宽弹性缩放，歌词预览 / 进度条 / 控制按钮依次排布；
  /// 使用 [AlwaysScrollableScrollPhysics] 保证即使内容刚好铺满也能拖动，
  /// 不会出现"整页滑不动、底部控件看不到"的情况。
  Widget _buildWatchScrollable(BoxConstraints constraints) {
    final artworkSize = (constraints.maxWidth * .58).clamp(64.0, 132.0);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: artworkSize.toDouble(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Hero(
                tag: 'player_cover',
                child: CrossfadeArtwork(
                  song: widget.song,
                  size: double.infinity,
                  previewPixels: _coverPreviewPixels,
                  borderRadius: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          _PosterLyricPreview(
            player: widget.player,
            isPageVisible: widget.isPageVisible,
            compact: true,
          ),
          const SizedBox(height: 2),
          _CommentEntry(player: widget.player, song: widget.song),
          _Progress(player: widget.player, bright: true, compact: true),
          const SizedBox(height: 2),
          // 控件行最宽约 220dp，小屏上等比缩小到可见区域内，避免横向溢出。
          FittedBox(
            fit: BoxFit.scaleDown,
            child: _Controls(
              player: widget.player,
              bright: true,
              compactOverride: true,
              denseOverride: true,
              onQueue: widget.onQueue,
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterLyricPreview extends StatefulWidget {
  static double heightFor(bool compact) => compact ? 58 : 96;

  const _PosterLyricPreview({
    required this.player,
    this.isPageVisible = true,
    this.compact = false,
    this.lightPl = false,
  });

  final bool lightPl;

  final PlayerController player;
  final bool isPageVisible;

  /// 手表等极小屏：缩小行高与字号，减少占用的竖向空间。
  final bool compact;

  @override
  State<_PosterLyricPreview> createState() => _PosterLyricPreviewState();
}

class _PosterLyricPreviewState extends State<_PosterLyricPreview>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _positionNotifier = ValueNotifier<Duration>(Duration.zero);
  int _currentIndex = -1;
  List<LyricLine> _lastLyrics = const [];
  bool _lastIsPreparing = false;
  bool _lastIsPlaying = false;

  @override
  void initState() {
    super.initState();
    _positionNotifier.value = widget.player.lyricPosition;
    _lastLyrics = widget.player.lyrics;
    _lastIsPreparing = widget.player.isPreparing;
    _lastIsPlaying = widget.player.isPlaying;
    _currentIndex = lyricIndexAt(_lastLyrics, _positionNotifier.value);
    _ticker = createTicker(_onTick);
    widget.player.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _PosterLyricPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_syncTicker);
      widget.player.addListener(_syncTicker);
      _lastIsPlaying = widget.player.isPlaying;
    }
    if (!widget.player.isScrubbing) {
      _positionNotifier.value = widget.player.lyricPosition;
    }
    _syncTicker();
  }

  @override
  void dispose() {
    widget.player.removeListener(_syncTicker);
    _ticker.dispose();
    _positionNotifier.dispose();
    super.dispose();
  }

  void _syncTicker() {
    final lyricsChanged = !identical(widget.player.lyrics, _lastLyrics);
    final preparingChanged = widget.player.isPreparing != _lastIsPreparing;
    final playingChanged = widget.player.isPlaying != _lastIsPlaying;
    if (lyricsChanged || preparingChanged || playingChanged) {
      _lastLyrics = widget.player.lyrics;
      _lastIsPreparing = widget.player.isPreparing;
      _lastIsPlaying = widget.player.isPlaying;
      _positionNotifier.value = widget.player.lyricPosition;
      _currentIndex = lyricIndexAt(_lastLyrics, _positionNotifier.value);
      if (mounted) {
        setState(() {});
      }
    } else if (widget.isPageVisible && !widget.player.isScrubbing) {
      // 暂停时没有逐帧回调，seek 和切页也要刷新预览行号。
      _updatePreview();
    }
    final shouldTick =
        widget.isPageVisible &&
        widget.player.isPlaying &&
        widget.player.lyrics.isNotEmpty &&
        !widget.player.isScrubbing;
    if (shouldTick && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.player.isScrubbing) {
      return;
    }
    _updatePreview();
  }

  void _updatePreview() {
    final lyrics = widget.player.lyrics;
    if (lyrics.isEmpty) return;
    final newPos = widget.player.lyricPosition;
    _positionNotifier.value = newPos;
    final newIndex = lyricIndexAt(lyrics, newPos);
    // 只有换行时才调用 setState 重建组件树，避免卡拉OK逐字进度每帧全量 rebuild
    if (newIndex != _currentIndex) {
      setState(() {
        _currentIndex = newIndex;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.player.lyrics;
    final compact = widget.compact;
    // 封面与歌词整体居中，切歌时占位和正文必须等高。
    final previewHeight = _PosterLyricPreview.heightFor(compact);
    if (lyrics.isEmpty) {
      final phonePortrait = _isPhonePortrait(context);
      return SizedBox(
        height: previewHeight,
        child: Align(
          alignment: phonePortrait ? Alignment.centerLeft : Alignment.center,
          child: Text(
            widget.player.isPreparing ? '歌词加载中...' : '暂无歌词',
            textAlign: phonePortrait ? TextAlign.left : TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: widget.lightPl
                  ? const Color(0xFF191B29).withValues(alpha: .62)
                  : Colors.white.withValues(alpha: .78),
              fontWeight: FontWeight.w800,
              fontSize: compact ? 15 : null,
            ),
          ),
        ),
      );
    }

    final index = _currentIndex >= 0 && _currentIndex < lyrics.length
        ? _currentIndex
        : lyricIndexAt(lyrics, _positionNotifier.value);
    final current = lyrics[index];
    final next = index + 1 < lyrics.length ? lyrics[index + 1] : null;
    final currentStyle = Theme.of(context).textTheme.titleLarge!.copyWith(
      color: widget.lightPl
          ? const Color(0xFF191B29)
          : Colors.white.withValues(alpha: .96),
      fontSize: compact ? 15 : 20,
      height: 1.3,
      fontWeight: FontWeight.w800,
    );
    final nextStyle = Theme.of(context).textTheme.titleMedium!.copyWith(
      color: widget.lightPl
          ? const Color(0xFF191B29).withValues(alpha: .62)
          : Colors.white.withValues(alpha: .76),
      fontSize: compact ? 12 : 13.5,
      height: 1.24,
      fontWeight: FontWeight.w500,
    );

    // 逐行歌词可能没有时长，也可能标到了下一句之后。
    final songEnd =
        widget.player.duration -
        Duration(milliseconds: widget.player.lyricOffsetMs);
    final available = (next?.time ?? songEnd) - current.time;
    var duration = lyricDurationAt(lyrics, index, songEnd) ?? Duration.zero;
    if (available > Duration.zero &&
        (duration <= Duration.zero || duration > available)) {
      duration = available;
    }
    if (duration <= Duration.zero) duration = const Duration(seconds: 5);
    Widget scrollingText(String text, TextStyle style) => Flow(
      delegate: _PreviewScroll(_positionNotifier, current.time, duration),
      children: [
        Text(
          text,
          textAlign: TextAlign.left,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: style,
        ),
      ],
    );

    // 歌词预览每帧更新位置，用 ExcludeSemantics 防止 Windows AXTree 竞态崩溃
    return ExcludeSemantics(
      child: SizedBox(
        height: previewHeight,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeOutCubic,
          child: Column(
            key: ValueKey(current.time.inMilliseconds),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: compact ? 22 : 36,
                child: current.words.isEmpty
                    ? scrollingText(current.text, currentStyle)
                    : RepaintBoundary(
                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _LyricText(
                              line: current,
                              active: true,
                              positionListenable: _positionNotifier,
                              styleOverride: currentStyle,
                              textAlign: TextAlign.left,
                              singleLine: true,
                            ),
                          ),
                        ),
                      ),
              ),
              SizedBox(height: compact ? 3 : 8),
              SizedBox(
                height: compact ? 16 : 25,
                child: scrollingText(
                  current.translation?.isNotEmpty == true
                      ? current.translation!
                      : (next?.text ?? ''),
                  nextStyle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 用歌词时钟定位，不另起计时器。约束变化时直接使用本帧排版后的宽度。
class _PreviewScroll extends FlowDelegate {
  _PreviewScroll(this.position, this.start, this.duration)
    : super(repaint: position);

  final ValueListenable<Duration> position;
  final Duration start;
  final Duration duration;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints(maxHeight: constraints.maxHeight);

  @override
  void paintChildren(FlowPaintingContext context) {
    final size = context.getChildSize(0)!;
    final overflow = size.width - context.size.width;
    var offset = 0.0;
    if (overflow > 0) {
      final elapsed = (position.value - start).inMicroseconds;
      final total = duration.inMicroseconds;
      // 留出读句首和句尾的时间，短句按比例缩短停留。
      final hold = math.min(300000, total ~/ 10);
      final progress = ((elapsed - hold) / (total - hold * 2)).clamp(0.0, 1.0);
      offset = overflow * progress;
    }
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        -offset,
        (context.size.height - size.height) / 2,
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_PreviewScroll oldDelegate) =>
      position != oldDelegate.position ||
      start != oldDelegate.start ||
      duration != oldDelegate.duration;
}

const _lyricPageInset = 20.0;

class _LyricPlayerPage extends StatefulWidget {
  const _LyricPlayerPage({
    super.key,
    required this.player,
    required this.song,
    required this.isPageVisible,
    this.isWatch = false,
    this.lightPl = false,
  });

  final PlayerController player;
  final Song song;
  final bool isPageVisible;
  final bool lightPl;

  /// 手表等极小屏：压缩内边距、字号与悬浮按钮尺寸。
  final bool isWatch;

  @override
  State<_LyricPlayerPage> createState() => _LyricPlayerPageState();
}

class _LyricPlayerPageState extends State<_LyricPlayerPage>
    with AutomaticKeepAliveClientMixin {
  _LyricDisplayMode _preferredDisplayMode =
      _LyricDisplayMode.lyricsWithTranslation;
  bool _userChangedScale = false;
  bool _userChangedDisplayMode = false;
  List<LyricLine> _lastLyrics = const [];

  /// 歌词字体缩放倍率（持久化）。
  static const _lyricScaleKey = 'settings.lyric_scale';
  double _lyricScale = 1.0;
  bool _showBottomControls = true;
  late bool _playing;

  bool _lastLyricBlurEnabled = false;
  bool _lastIsPreparing = false;

  @override
  void initState() {
    super.initState();
    _playing = widget.player.isPlaying;
    _lastLyrics = widget.player.lyrics;
    _lastLyricBlurEnabled = widget.player.lyricBlurEnabled;
    _lastIsPreparing = widget.player.isPreparing;
    _loadLyricPreferences();
    widget.player.addListener(_onPlayerLyricsChanged);
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayerLyricsChanged);
    super.dispose();
  }

  void _onPlayerLyricsChanged() {
    final blurChanged = widget.player.lyricBlurEnabled != _lastLyricBlurEnabled;
    final preparingChanged = widget.player.isPreparing != _lastIsPreparing;
    if (widget.player.lyrics != _lastLyrics ||
        blurChanged ||
        _playing != widget.player.isPlaying ||
        preparingChanged) {
      _playing = widget.player.isPlaying;
      _lastLyrics = widget.player.lyrics;
      _lastLyricBlurEnabled = widget.player.lyricBlurEnabled;
      _lastIsPreparing = widget.player.isPreparing;
      setState(() {});
    }
  }

  Future<void> _loadLyricPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      if (!_userChangedScale) {
        _lyricScale = prefs.getDouble(_lyricScaleKey) ?? 1.0;
      }
      if (!_userChangedDisplayMode) {
        _preferredDisplayMode = _parseLyricDisplayMode(
          prefs.getString(_lyricDisplayModeKey),
        );
      }
    });
  }

  Future<void> _setLyricScale(double scale) async {
    _userChangedScale = true;
    final clamped = scale.clamp(0.7, 1.6);
    setState(() => _lyricScale = clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_lyricScaleKey, clamped);
  }

  Future<void> _setPreferredDisplayMode(_LyricDisplayMode mode) async {
    _userChangedDisplayMode = true;
    setState(() => _preferredDisplayMode = mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lyricDisplayModeKey, mode.name);
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(covariant _LyricPlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_onPlayerLyricsChanged);
      widget.player.addListener(_onPlayerLyricsChanged);
    }
  }

  void _toggleLyricDisplayMode() {
    final availableModes = _availableLyricDisplayModes(widget.player.lyrics);
    if (availableModes.length <= 1) {
      return;
    }

    final effective = _resolveLyricDisplayMode(
      widget.player.lyrics,
      _preferredDisplayMode,
    );
    final currentIndex = availableModes.indexOf(effective);
    final nextIndex = currentIndex >= 0
        ? (currentIndex + 1) % availableModes.length
        : 0;
    unawaited(_setPreferredDisplayMode(availableModes[nextIndex]));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final availableModes = _availableLyricDisplayModes(widget.player.lyrics);
    final canToggleLyricDisplayMode = availableModes.length > 1;
    final displayMode = _resolveLyricDisplayMode(
      widget.player.lyrics,
      _preferredDisplayMode,
    );

    return Padding(
      padding: widget.isWatch
          ? const EdgeInsets.fromLTRB(6, 2, 6, 6)
          : const EdgeInsets.fromLTRB(_lyricPageInset, 8, _lyricPageInset, 18),
      child: Stack(
        children: [
          Positioned.fill(
            child: _LyricViewport(
              player: widget.player,
              lyrics: widget.player.lyrics,
              isPreparing: widget.player.isPreparing,
              displayMode: displayMode,
              isPageVisible: widget.isPageVisible,
              lyricScale: _lyricScale,
              compact: widget.isWatch,
              lightPl: widget.lightPl,
              onEmptyTap: () =>
                  setState(() => _showBottomControls = !_showBottomControls),
            ),
          ),
          // 字体大小调节与评论按钮（严格保持原版左下角位置与紧凑排布）
          Positioned(
            left: 0,
            bottom: widget.isWatch ? 2 : 16,
            child: AnimatedOpacity(
              opacity: _showBottomControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_showBottomControls,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _GlassIconButton(
                      tooltip: '缩小歌词',
                      size: widget.isWatch ? 30 : null,
                      onPressed: () => _setLyricScale(_lyricScale - 0.1),
                      icon: Icons.text_decrease_rounded,
                      lightSurface: widget.lightPl,
                    ),
                    SizedBox(width: widget.isWatch ? 4 : 8),
                    _GlassIconButton(
                      tooltip: '放大歌词',
                      size: widget.isWatch ? 30 : null,
                      onPressed: () => _setLyricScale(_lyricScale + 0.1),
                      icon: Icons.text_increase_rounded,
                      lightSurface: widget.lightPl,
                    ),
                    // 歌词页也放一个评论入口，避免必须滑回封面页才能看评论。
                    if (supportsComments(widget.song)) ...[
                      SizedBox(width: widget.isWatch ? 4 : 8),
                      _GlassIconButton(
                        tooltip: '查看评论',
                        size: widget.isWatch ? 30 : null,
                        onPressed: () => openCommentPage(context, widget.song),
                        icon: Icons.comment_outlined,
                        lightSurface: widget.lightPl,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // 右下角：歌词模式切换 + 轻量化播放/暂停按钮（同款毛玻璃，不挤压歌词画幅）
          Positioned(
            right: 0,
            bottom: widget.isWatch ? 2 : 16,
            child: AnimatedOpacity(
              opacity: _showBottomControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(
                ignoring: !_showBottomControls,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canToggleLyricDisplayMode) ...[
                      _GlassIconButton(
                        tooltip:
                            '切换歌词模式（当前：${_lyricDisplayModeLabel(displayMode)}）',
                        size: widget.isWatch ? 30 : null,
                        onPressed: _toggleLyricDisplayMode,
                        lightSurface: widget.lightPl,
                        icon: switch (displayMode) {
                          _LyricDisplayMode.lyricsWithTranslation =>
                            Icons.translate_rounded,
                          _LyricDisplayMode.lyricsWithRomanization =>
                            Icons.record_voice_over_rounded,
                          _LyricDisplayMode.lyricsOnly => Icons.lyrics_rounded,
                        },
                      ),
                      SizedBox(width: widget.isWatch ? 4 : 8),
                    ],
                    _GlassIconButton(
                      tooltip: _playing ? '暂停播放' : '继续播放',
                      size: widget.isWatch ? 30 : null,
                      onPressed: widget.player.togglePlay,
                      lightSurface: widget.lightPl,
                      icon: _playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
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

class _LyricViewport extends StatefulWidget {
  const _LyricViewport({
    required this.onEmptyTap,
    required this.player,
    required this.lyrics,
    required this.isPreparing,
    required this.displayMode,
    required this.isPageVisible,
    required this.lyricScale,
    this.compact = false,
    this.lightPl = false,
  });

  final VoidCallback onEmptyTap;
  final PlayerController player;
  final List<LyricLine> lyrics;
  final bool isPreparing;
  final _LyricDisplayMode displayMode;
  final bool isPageVisible;
  final double lyricScale;
  final bool lightPl;

  /// 手表等极小屏：整体缩小歌词字号与行距。
  final bool compact;

  @override
  State<_LyricViewport> createState() => _LyricViewportState();
}

const double _lyricAnchorFraction = 0.43;

class _LyricViewportState extends State<_LyricViewport>
    with SingleTickerProviderStateMixin {
  static const double _lyricBlurSigma = 2.2;
  static const double _lyricBlurStep = 0.45;

  late final _PlayerLyricController _lyricController;
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _lyricController = _PlayerLyricController();
    _lyricController.setOnTapLineCallback(_jumpToLine);

    _syncLyrics();
    _ticker = createTicker(_onTick);
    widget.player.addListener(_syncTicker);
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _LyricViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_syncTicker);
      widget.player.addListener(_syncTicker);
    }
    if (widget.lyrics.isEmpty) {
      _lyricController.resetForEmptyLyrics();
    } else if (oldWidget.isPageVisible && !widget.isPageVisible) {
      _lyricController.stopSelection();
    }
    if (oldWidget.lyrics != widget.lyrics ||
        oldWidget.displayMode != widget.displayMode) {
      _syncLyrics();
    }
    _syncTicker();
  }

  @override
  void dispose() {
    widget.player.removeListener(_syncTicker);
    _ticker.dispose();
    _lyricController.dispose();
    super.dispose();
  }

  void _jumpToLine(Duration time) {
    unawaited(widget.player.seek(widget.player.lyricSeekTarget(time)));
    _lyricController.stopSelection();
  }

  void _syncLyrics() {
    final lyrics = widget.lyrics;
    if (lyrics.isEmpty) return;
    final showTranslation =
        widget.displayMode == _LyricDisplayMode.lyricsWithTranslation;
    final showRomanization =
        widget.displayMode == _LyricDisplayMode.lyricsWithRomanization;
    _lyricController.loadLyricModel(
      convertToFlutterLyricModel(
        lyrics,
        showTranslation: showTranslation,
        showRomanization: showRomanization,
      ),
    );
  }

  void _syncTicker() {
    final visible =
        widget.isPageVisible &&
        widget.lyrics.isNotEmpty &&
        !widget.player.isScrubbing;
    // 同步离散的进度变化（切页、暂停、seek、歌词加载），无需启动帧循环。
    if (visible) _lyricController.syncPosition(widget.player);
    final shouldTick = visible && widget.player.isPlaying;
    if (shouldTick && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldTick && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || widget.player.isScrubbing) {
      return;
    }
    _lyricController.setProgress(widget.player.lyricPosition);
  }

  @override
  Widget build(BuildContext context) {
    final lyrics = widget.lyrics;
    final fg = widget.lightPl ? const Color(0xFF191B29) : Colors.white;
    if (lyrics.isEmpty) {
      return Center(
        child: Text(
          widget.isPreparing ? '正在准备音乐...' : '暂无歌词',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: fg,
            fontWeight: FontWeight.w800,
            fontSize: widget.compact ? 15 : null,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // 手机两侧各留 7.5%，扣除页面外层边距。其他布局保留原内边距。
        var inset = widget.compact ? 8.0 : 20.0;
        if (_isPhonePortrait(context)) {
          final pageWidth = constraints.maxWidth + 2 * _lyricPageInset;
          inset = math.max(0.0, pageWidth * .075 - _lyricPageInset);
        }
        return _buildLyrics(context, lyrics, inset);
      },
    );
  }

  Widget _buildLyrics(
    BuildContext context,
    List<LyricLine> lyrics,
    double inset,
  ) {
    final scale = widget.lyricScale;
    // 手表等极小屏上再乘一个基础缩小系数，避免一行歌词占满整屏。
    final baseScale = widget.compact ? .58 : 1.0;
    final mainFontSize = 38.0 * scale * baseScale;
    final inactiveFontSize = 30.0 * scale * baseScale;
    final subtitleFontSize = 20.0 * scale * baseScale;
    final fg = widget.lightPl ? const Color(0xFF191B29) : Colors.white;

    final lyricStyle = LyricStyles.default1.copyWith(
      textStyle: Theme.of(context).textTheme.headlineSmall!.copyWith(
        color: fg.withValues(alpha: widget.lightPl ? .36 : .42),
        fontSize: inactiveFontSize,
        height: 1.24,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      activeStyle: Theme.of(context).textTheme.headlineMedium!.copyWith(
        color: fg.withValues(alpha: widget.lightPl ? .52 : .55),
        fontSize: mainFontSize,
        height: 1.24,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      translationStyle: Theme.of(context).textTheme.titleLarge!.copyWith(
        color: fg.withValues(alpha: .40),
        fontSize: subtitleFontSize,
        height: 1.3,
        fontWeight: FontWeight.w400,
      ),
      translationActiveColor: fg.withValues(alpha: .95),
      lineGap: 16 * scale * baseScale,
      translationLineGap: 6 * scale * baseScale,
      contentPadding: EdgeInsets.symmetric(
        horizontal: inset,
        vertical: 40 * scale * baseScale,
      ),
      activeLineResumeDuration: const Duration(milliseconds: 3500),
      anchorPosition: _lyricAnchorFraction,
      activeAnchorPosition: _lyricAnchorFraction,
      fadeRange: FadeRange(top: 40, bottom: 40),
      textAlign: TextAlign.left,
      contentAlignment: CrossAxisAlignment.start,
      activeHighlightColor: fg,
      // 开启行切换动画：上一句缩小淡出、下一句放大淡入并平滑过渡颜色。
      enableSwitchAnimation: true,
      switchEnterDuration: const Duration(milliseconds: 320),
      switchExitDuration: const Duration(milliseconds: 280),
      switchEnterCurve: Curves.easeOutCubic,
      switchExitCurve: Curves.easeOutCubic,
      scrollDuration: const Duration(milliseconds: 480),
      scrollCurve: const Cubic(0.16, 1.0, 0.3, 1.0),
    );

    final blurEnabled = widget.player.lyricBlurEnabled;
    final maxBlurSigma = blurEnabled ? _lyricBlurSigma : 0.0;
    final blurStep = blurEnabled ? _lyricBlurStep : 0.0;

    final lyricView = BlurredLyricView(
      controller: _lyricController,
      playing: widget.player.isPlaying,
      onEmptyTap: widget.onEmptyTap,
      style: _playbackLyricStyle(lyricStyle),
      maxBlurSigma: maxBlurSigma,
      blurStep: blurStep,
    );

    return _withLyricSelection(
      controller: _lyricController,
      player: widget.player,
      lyrics: lyrics,
      compact: widget.compact,
      jumpToLine: _jumpToLine,
      lightPl: widget.lightPl,
      child: lyricView,
    );
  }
}

Widget _lyricSemantics(
  LyricController controller,
  List<LyricLine> lyrics,
  Widget lyricView,
) {
  return ListenableBuilder(
    listenable: Listenable.merge([
      controller.activeIndexNotifiter,
      controller.selectedIndexNotifier,
      controller.isSelectingNotifier,
    ]),
    builder: (context, child) {
      final isSelecting = controller.isSelectingNotifier.value;
      final index = isSelecting
          ? controller.selectedIndexNotifier.value
          : controller.activeIndexNotifiter.value;
      final text = index >= 0 && index < lyrics.length
          ? lyrics[index].text
          : '';
      final label = text.isEmpty
          ? '歌词区域'
          : (isSelecting ? '已定位歌词：$text' : '当前歌词：$text');
      return Semantics(
        container: true,
        label: label,
        hint: '上下滑动浏览歌词，点击歌词文字可跳转播放',
        child: child,
      );
    },
    child: ExcludeSemantics(child: lyricView),
  );
}

Widget _withLyricSelection({
  required LyricController controller,
  required PlayerController player,
  required List<LyricLine> lyrics,
  required bool compact,
  ValueListenable<double?>? selectedCenter,
  required ValueChanged<Duration> jumpToLine,
  required Widget child,
  bool lightPl = false,
}) {
  final pillBg = lightPl
      ? Colors.white.withValues(alpha: .88)
      : Colors.white.withValues(alpha: .14);
  final pillBorder = lightPl
      ? Colors.white
      : Colors.white.withValues(alpha: .22);
  final pillFg = lightPl ? const Color(0xFF191B29) : Colors.white;
  return LayoutBuilder(
    builder: (context, constraints) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _lyricSemantics(controller, lyrics, child),
          // 无痕线浏览选句：在目标行右侧浮现轻量化时间与跳转按钮，不画横贯全屏的线。
          ListenableBuilder(
            listenable: Listenable.merge([
              controller.isSelectingNotifier,
              controller.selectedIndexNotifier,
              controller.anchorPositionNotifier,
              ?selectedCenter,
            ]),
            builder: (context, _) {
              final index = controller.selectedIndexNotifier.value;
              if (!controller.isSelectingNotifier.value ||
                  index < 0 ||
                  index >= lyrics.length) {
                return const SizedBox.shrink();
              }
              final line = lyrics[index];
              final time = formatDuration(player.lyricSeekTarget(line.time));
              final anchorY = controller.anchorPositionNotifier.value > 0
                  ? controller.anchorPositionNotifier.value
                  : constraints.maxHeight * _lyricAnchorFraction;
              final maxTop = math.max(
                8.0,
                constraints.maxHeight - (compact ? 44.0 : 118.0),
              );
              final pillTop = (anchorY - (compact ? 16.0 : 20.0)).clamp(
                8.0,
                maxTop,
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: selectedCenter == null
                        ? pillTop
                        : (selectedCenter.value ?? anchorY).clamp(
                            18.0,
                            math.max(18.0, constraints.maxHeight - 56),
                          ),
                    right: 0,
                    child: FractionalTranslation(
                      translation: Offset(0, selectedCenter == null ? 0 : -0.5),
                      child: Semantics(
                        button: true,
                        label: '跳转到 $time ${line.text}',
                        child: Tooltip(
                          message: '跳转到 $time',
                          child: Material(
                            color: pillBg,
                            shape: StadiumBorder(
                              side: BorderSide(color: pillBorder),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => jumpToLine(line.time),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: compact ? 8 : 11,
                                  vertical: compact ? 5 : 7,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      time,
                                      style: TextStyle(
                                        color: pillFg.withValues(alpha: .94),
                                        fontSize: compact ? 11 : 12,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    AppIcon(
                                      Icons.play_arrow_rounded,
                                      size: compact ? 15 : 17,
                                      color: pillFg,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (selectedCenter == null)
                    Positioned(
                      right: 0,
                      bottom: compact ? 38 : 66,
                      child: _GlassIconButton(
                        tooltip: '回到当前歌词',
                        size: compact ? 30 : null,
                        lightSurface: lightPl,
                        iconColor: pillFg,
                        onPressed: controller.stopSelection,
                        icon: Icons.my_location_rounded,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
    },
  );
}

class _LyricText extends StatelessWidget {
  const _LyricText({
    required this.line,
    required this.active,
    this.positionListenable,
    this.styleOverride,
    this.textAlign = TextAlign.start,
    this.singleLine = false,
  });

  final LyricLine line;
  final bool active;
  final ValueListenable<Duration>? positionListenable;
  final TextStyle? styleOverride;
  final TextAlign textAlign;
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final style =
        styleOverride ??
        Theme.of(context).textTheme.headlineMedium!.copyWith(
          color: Colors.white,
          fontSize: active ? 34 : 27,
          height: 1.24,
          fontWeight: active ? FontWeight.w900 : FontWeight.w800,
        );

    if (!active || line.words.isEmpty) {
      if (singleLine) {
        return Text(
          line.text,
          textAlign: textAlign,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: style,
        );
      }
      return Text(line.text, textAlign: textAlign, style: style);
    }

    if (singleLine) {
      final baseColor = style.color ?? Colors.white;
      return _KaraokeLineView(
        line: line,
        positionListenable: positionListenable,
        style: style,
        baseColor: baseColor.withValues(alpha: .34),
        activeColor: baseColor,
        textDirection: Directionality.of(context),
        textAlign: textAlign,
        maxLines: 1,
        maxWidth: double.infinity,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final baseColor = style.color ?? Colors.white;
        return _KaraokeLineView(
          line: line,
          positionListenable: positionListenable,
          style: style,
          baseColor: baseColor.withValues(alpha: .34),
          activeColor: baseColor,
          textDirection: Directionality.of(context),
          textAlign: textAlign,
          maxLines: null,
          maxWidth: constraints.maxWidth,
        );
      },
    );
  }
}

/// 持有并释放 [TextPainter]，同时在排版时预计算每个词的几何框，
/// 避免每帧逐词调用 native `getBoxesForSelection` 与多次全段重绘。
class _KaraokeLineView extends StatefulWidget {
  const _KaraokeLineView({
    required this.line,
    this.positionListenable,
    required this.style,
    required this.baseColor,
    required this.activeColor,
    required this.textDirection,
    required this.textAlign,
    required this.maxLines,
    required this.maxWidth,
  });

  final LyricLine line;
  final ValueListenable<Duration>? positionListenable;
  final TextStyle style;
  final Color baseColor;
  final Color activeColor;
  final TextDirection textDirection;
  final TextAlign textAlign;
  final int? maxLines;
  final double maxWidth;

  @override
  State<_KaraokeLineView> createState() => _KaraokeLineViewState();
}

class _KaraokeLineViewState extends State<_KaraokeLineView> {
  TextPainter? _textPainter;
  TextPainter? _highlightPainter;
  List<List<Rect>> _wordRects = const [];
  int _layoutVersion = 0;

  @override
  void initState() {
    super.initState();
    _rebuildLayout();
  }

  @override
  void didUpdateWidget(covariant _KaraokeLineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.line != widget.line ||
        oldWidget.style != widget.style ||
        oldWidget.baseColor != widget.baseColor ||
        oldWidget.activeColor != widget.activeColor ||
        oldWidget.textDirection != widget.textDirection ||
        oldWidget.textAlign != widget.textAlign ||
        oldWidget.maxLines != widget.maxLines ||
        oldWidget.maxWidth != widget.maxWidth) {
      _rebuildLayout();
    }
  }

  void _rebuildLayout() {
    _textPainter?.dispose();
    _highlightPainter?.dispose();
    final layoutWidth = widget.maxLines == 1
        ? double.infinity
        : widget.maxWidth;
    final basePainter = TextPainter(
      text: TextSpan(
        text: widget.line.text,
        style: widget.style.copyWith(color: widget.baseColor),
      ),
      textDirection: widget.textDirection,
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
    )..layout(maxWidth: layoutWidth);

    final highlightPainter = TextPainter(
      text: TextSpan(
        text: widget.line.text,
        style: widget.style.copyWith(color: widget.activeColor),
      ),
      textDirection: widget.textDirection,
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
    )..layout(maxWidth: layoutWidth);

    final rects = <List<Rect>>[];
    var start = 0;
    for (final word in widget.line.words) {
      final end = start + word.text.length;
      final boxes = basePainter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      rects.add([for (final box in boxes) box.toRect()]);
      start = end;
    }

    _textPainter = basePainter;
    _highlightPainter = highlightPainter;
    _wordRects = rects;
    _layoutVersion++;
  }

  @override
  void dispose() {
    _textPainter?.dispose();
    _highlightPainter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textPainter = _textPainter!;
    final highlightPainter = _highlightPainter!;
    final width = widget.maxLines == 1 ? textPainter.width : widget.maxWidth;
    return CustomPaint(
      size: Size(width, textPainter.height),
      painter: _KaraokeLinePainter(
        line: widget.line,
        positionListenable: widget.positionListenable,
        textPainter: textPainter,
        highlightPainter: highlightPainter,
        wordRects: _wordRects,
        singleLine: widget.maxLines == 1,
        layoutVersion: _layoutVersion,
      ),
    );
  }
}

class _KaraokeLinePainter extends CustomPainter {
  _KaraokeLinePainter({
    required this.line,
    required this.positionListenable,
    required this.textPainter,
    required this.highlightPainter,
    required this.wordRects,
    required this.singleLine,
    required this.layoutVersion,
  }) : super(repaint: positionListenable);

  final LyricLine line;
  final ValueListenable<Duration>? positionListenable;
  final TextPainter textPainter;
  final TextPainter highlightPainter;
  final List<List<Rect>> wordRects;
  final bool singleLine;
  final int layoutVersion;

  Duration get _currentPosition => positionListenable?.value ?? Duration.zero;

  @override
  void paint(Canvas canvas, Size size) {
    final currentPos = _currentPosition;
    final words = line.words;
    if (singleLine) {
      // 单行卡拉OK只需计算最右高亮边界，单次 clipRect + 单次 paint 完成整行高亮。
      var minLeft = double.infinity;
      var maxRight = 0.0;
      for (var i = 0; i < words.length && i < wordRects.length; i++) {
        final progress = _wordProgress(words[i], currentPos);
        if (progress <= 0) continue;
        for (final rect in wordRects[i]) {
          final right = rect.left + rect.width * progress;
          if (rect.left < minLeft) minLeft = rect.left;
          if (right > maxRight) maxRight = right;
        }
      }
      // 直接跟随逐字高亮的实际像素边界，变速和长停顿时仍能看到当前词。
      final overflow = math.max(0.0, textPainter.width - size.width);
      final offset = (maxRight - size.width / 2).clamp(0.0, overflow);
      canvas.save();
      canvas.translate(-offset, 0);
      textPainter.paint(canvas, Offset.zero);
      if (minLeft < maxRight) {
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(minLeft, 0, maxRight, size.height));
        highlightPainter.paint(canvas, Offset.zero);
        canvas.restore();
      }
      canvas.restore();
      return;
    }

    textPainter.paint(canvas, Offset.zero);
    for (var i = 0; i < words.length && i < wordRects.length; i++) {
      final progress = _wordProgress(words[i], currentPos);
      if (progress <= 0) continue;
      for (final rect in wordRects[i]) {
        final clipWidth = rect.width * progress;
        if (clipWidth <= 0) continue;
        canvas.save();
        canvas.clipRect(
          Rect.fromLTWH(rect.left, rect.top, clipWidth, rect.height),
        );
        highlightPainter.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
  }

  double _wordProgress(LyricWord word, Duration currentPos) {
    if (currentPos < word.time) return 0;
    final durationMs = word.duration.inMilliseconds;
    if (durationMs <= 0) return 1;
    final elapsed = currentPos.inMilliseconds - word.time.inMilliseconds;
    return (elapsed / durationMs).clamp(0, 1).toDouble();
  }

  @override
  bool shouldRepaint(covariant _KaraokeLinePainter oldDelegate) {
    return oldDelegate.positionListenable != positionListenable ||
        oldDelegate.layoutVersion != layoutVersion ||
        oldDelegate.line != line;
  }
}

/// 只改变手指下面的白点，轨道、命中范围和高潮标记的坐标保持不变。
class _SeekThumb extends RoundSliderThumbShape {
  const _SeekThumb({required super.enabledThumbRadius});

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final radius = enabledThumbRadius - .5 + 3 * activationAnimation.value;
    context.canvas.drawCircle(
      center,
      radius,
      Paint()..color = sliderTheme.thumbColor!,
    );
  }
}

class _Progress extends StatefulWidget {
  const _Progress({
    required this.player,
    this.bright = false,
    this.compact = false,
    this.lightPl = false,
  });

  final PlayerController player;
  final bool bright;
  final bool compact;
  final bool lightPl;

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  Song? _draggingSong;
  int? _draggingRequestSerial;

  bool _sameTrack(Song? a, Song? b) {
    if (a == null || b == null) return false;
    return a.source == b.source && a.id == b.id && a.hash == b.hash;
  }

  bool _isDragValid() {
    return _draggingSong != null &&
        _sameTrack(_draggingSong, widget.player.currentSong) &&
        _draggingRequestSerial == widget.player.playRequestSerial;
  }

  void _clearDrag() {
    _draggingSong = null;
    _draggingRequestSerial = null;
  }

  void _onSliderChangeStart(double _) {
    _draggingSong = widget.player.currentSong;
    _draggingRequestSerial = widget.player.playRequestSerial;
  }

  void _onSliderChanged(double value) {
    if (_draggingSong == null) {
      _draggingSong = widget.player.currentSong;
      _draggingRequestSerial = widget.player.playRequestSerial;
    }
    if (!_isDragValid()) return;
    widget.player.previewSeek(Duration(milliseconds: value.round()));
  }

  void _onSliderChangeEnd(double value) {
    final dragSong = _draggingSong;
    final dragSerial = _draggingRequestSerial;
    final valid = _isDragValid();
    _clearDrag();
    if (!valid) return;
    unawaited(
      widget.player.seek(
        Duration(milliseconds: value.round()),
        expectedSong: dragSong,
        expectedPlayRequest: dragSerial,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final bright = widget.bright;
    final compact = widget.compact;
    final trackFg = widget.lightPl ? const Color(0xFF191B29) : Colors.white;
    final textColor = bright
        ? trackFg.withValues(alpha: widget.lightPl ? .62 : .82)
        : Theme.of(context).colorScheme.onSurfaceVariant;
    final timeStyle = TextStyle(
      color: textColor,
      fontSize: compact ? 10 : 11,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final sliderThemeData = SliderTheme.of(context).copyWith(
      trackHeight: compact ? 2 : 3,
      thumbShape: _SeekThumb(
        enabledThumbRadius: compact ? 3 : (widget.lightPl ? 5.5 : 4),
      ),
      overlayShape: RoundSliderOverlayShape(overlayRadius: compact ? 9 : 12),
      activeTrackColor: bright
          ? trackFg.withValues(alpha: widget.lightPl ? 1 : .92)
          : Theme.of(context).colorScheme.primary,
      inactiveTrackColor: bright
          ? trackFg.withValues(alpha: widget.lightPl ? .22 : .20)
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      thumbColor: bright ? trackFg : Theme.of(context).colorScheme.onSurface,
    );

    // 外层仅订阅歌曲时长与高潮点（每首歌变化一次），避免 5Hz 进度推进反复触发
    // LayoutBuilder、Overlay.wrap 与总时长文本重建；内层仅更新 Slider 与按秒变化的当前时间。
    return RepaintBoundary(
      child: ListenableSelector<({Duration duration, int? climaxMs})>(
        listenable: player,
        selector: () {
          final climax = player.climax;
          return (
            duration: player.duration,
            climaxMs: climax != null && climax.isValid
                ? climax.startTime.inMilliseconds
                : null,
          );
        },
        builder: (context, meta, _) {
          final max = meta.duration.inMilliseconds <= 0
              ? 1.0
              : meta.duration.inMilliseconds.toDouble();
          final climaxFraction =
              meta.climaxMs != null && max > 0 && meta.climaxMs! <= max.toInt()
              ? meta.climaxMs! / max
              : null;

          Widget sliderChild = TickerAwareListenableBuilder(
            listenable: player.positionNotifier,
            builder: (context, _) {
              final value = player.positionNotifier.value.inMilliseconds
                  .clamp(0, max.toInt())
                  .toDouble();
              return Slider(
                value: value,
                max: max,
                onChangeStart: _onSliderChangeStart,
                onChanged: _onSliderChanged,
                onChangeEnd: _onSliderChangeEnd,
              );
            },
          );
          final slider = LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final trackInset = compact ? 3.0 : 4.0;
              final dotSize = compact ? 5.0 : 6.0;
              return Stack(
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.none,
                children: [
                  SliderTheme(data: sliderThemeData, child: sliderChild),
                  if (climaxFraction != null)
                    // 用 Stack 的 Alignment 定位垂直方向，而不是写死 top 值：
                    // Slider 的实际高度随主题 / 紧凑档变化，硬编码会错位（手表上会跑到轨道下方）。
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(
                          left:
                              trackInset +
                              climaxFraction * (width - 2 * trackInset) -
                              dotSize / 2,
                        ),
                        child: IgnorePointer(
                          child: Container(
                            width: dotSize,
                            height: dotSize,
                            decoration: BoxDecoration(
                              color: bright
                                  ? trackFg
                                  : Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: widget.lightPl
                                    ? const Color(0xFFECEBFA)
                                    : (bright
                                          ? Colors.black.withValues(alpha: .4)
                                          : Colors.white),
                                width: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
          final elapsed = ListenableSelector<String>(
            listenable: player.positionNotifier,
            selector: () => formatDuration(player.positionNotifier.value),
            builder: (context, elapsed, _) => Text(elapsed, style: timeStyle),
          );
          final duration = Text(
            formatDuration(meta.duration),
            style: timeStyle,
          );
          return Column(
            children: [
              slider,
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
                child: Row(children: [elapsed, const Spacer(), duration]),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Controls extends StatefulWidget {
  const _Controls({
    required this.player,
    required this.onQueue,
    this.bright = false,
    this.compactOverride = false,
    this.denseOverride = false,
    this.lightPl = false,
    this.spreadOut = false,
  });

  final PlayerController player;
  final VoidCallback onQueue;
  final bool bright;
  final bool compactOverride;
  final bool denseOverride;
  final bool lightPl;
  final bool spreadOut;

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  late bool _isPlaying;
  late String _playbackModeLabel;
  late bool _isBuffering;

  @override
  void initState() {
    super.initState();
    _isPlaying = widget.player.isPlaying;
    _playbackModeLabel = widget.player.playbackModeLabel;
    _isBuffering = widget.player.isBuffering;
    widget.player.addListener(_onPlayerChanged);
  }

  @override
  void didUpdateWidget(covariant _Controls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.player != widget.player) {
      oldWidget.player.removeListener(_onPlayerChanged);
      _isPlaying = widget.player.isPlaying;
      _playbackModeLabel = widget.player.playbackModeLabel;
      _isBuffering = widget.player.isBuffering;
      widget.player.addListener(_onPlayerChanged);
    }
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayerChanged);
    super.dispose();
  }

  void _onPlayerChanged() {
    final newIsPlaying = widget.player.isPlaying;
    final newPlaybackMode = widget.player.playbackModeLabel;
    final newIsBuffering = widget.player.isBuffering;

    if (newIsPlaying != _isPlaying ||
        newPlaybackMode != _playbackModeLabel ||
        newIsBuffering != _isBuffering) {
      setState(() {
        _isPlaying = newIsPlaying;
        _playbackModeLabel = newPlaybackMode;
        _isBuffering = newIsBuffering;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.bright
        ? Colors.white
        : Theme.of(context).colorScheme.onSurface;
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = widget.compactOverride || constraints.maxWidth < 360;
        final dense = widget.denseOverride;
        // 超大按钮仅在车机模式开启时使用，普通横屏用标准尺寸。
        final isCar = isLandscape && ThemeController.instance.carModeEnabled;
        final edgeButtonSize = dense
            ? 34.0
            : (isCar ? 52.0 : (compact ? 38.0 : 42.0));
        final edgeIconSize = dense
            ? 20.0
            : (isCar ? 30.0 : (compact ? 22.0 : 24.0));
        final skipButtonSize = dense
            ? 42.0
            : (isCar ? 64.0 : (compact ? 46.0 : 50.0));
        final skipIconSize = dense
            ? 31.0
            : (isCar ? 44.0 : (compact ? 35.0 : 39.0));
        final playButtonSize = dense
            ? 56.0
            : (isCar ? 86.0 : (compact ? 64.0 : 72.0));
        final playIconSize = dense
            ? 42.0
            : (isCar ? 58.0 : (compact ? 46.0 : 52.0));
        final gap = dense ? 3.0 : (isCar ? 18.0 : (compact ? 6.0 : 10.0));
        final usePurplePlay = widget.lightPl || widget.bright;
        final playFill = usePurplePlay
            ? UdPalette.primary
            : (widget.bright
                  ? Colors.white
                  : Theme.of(context).colorScheme.onSurface);
        final playInk = usePurplePlay
            ? Colors.white
            : (widget.bright
                  ? const Color(0xFF111216)
                  : Theme.of(context).colorScheme.surface);
        final sideIconColor = widget.lightPl ? const Color(0xFF191B29) : color;

        return Row(
          mainAxisAlignment: widget.spreadOut
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: edgeButtonSize,
              child: PlaybackModeButton(
                player: widget.player,
                color: color,
                iconSize: edgeIconSize,
              ),
            ),
            SizedBox(width: gap),
            SizedBox.square(
              dimension: skipButtonSize,
              child: IconButton(
                tooltip: '上一首',
                color: sideIconColor,
                iconSize: skipIconSize,
                padding: EdgeInsets.zero,
                onPressed: widget.player.previous,
                icon: AppIcon(
                  Icons.skip_previous_rounded,
                  size: skipIconSize * .84,
                ),
              ),
            ),
            SizedBox(width: gap),
            SizedBox.square(
              dimension: playButtonSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: playFill,
                  boxShadow: [
                    BoxShadow(
                      color: usePurplePlay
                          ? const Color(0x556C63FF)
                          : Colors.black.withValues(alpha: .28),
                      blurRadius: 24,
                      spreadRadius: -6,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.player.togglePlay,
                    child: Tooltip(
                      message: _isPlaying ? '暂停' : '播放',
                      child: Center(
                        child: _isBuffering
                            ? SizedBox.square(
                                dimension: playIconSize * .46,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: playInk,
                                ),
                              )
                            : AppIcon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: playIconSize * .64,
                                color: playInk,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: gap),
            SizedBox.square(
              dimension: skipButtonSize,
              child: IconButton(
                tooltip: '下一首',
                color: sideIconColor,
                iconSize: skipIconSize,
                padding: EdgeInsets.zero,
                onPressed: widget.player.next,
                icon: AppIcon(
                  Icons.skip_next_rounded,
                  size: skipIconSize * .84,
                ),
              ),
            ),
            SizedBox(width: gap),
            SizedBox.square(
              dimension: edgeButtonSize,
              child: IconButton(
                tooltip: '播放列表',
                color: sideIconColor,
                iconSize: edgeIconSize,
                padding: EdgeInsets.zero,
                onPressed: widget.onQueue,
                icon: AppIcon(Icons.queue_music_rounded, size: edgeIconSize),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    this.size,
    this.iconColor,
    this.lightSurface = false,
    this.liked,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;
  final Color? iconColor;
  final bool lightSurface;
  final bool? liked;

  /// 传入后按钮按此边长渲染（手表等极小屏使用）；
  /// 为空时保持 IconButton 的默认尺寸与点击热区。
  final double? size;

  @override
  Widget build(BuildContext context) {
    final buttonSize = size ?? 40.0;
    final effectiveIconColor =
        iconColor ?? (lightSurface ? const Color(0xFF191B29) : Colors.white);
    final color = onPressed == null
        ? effectiveIconColor.withValues(alpha: .4)
        : effectiveIconColor;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: lightSurface
            ? const Color(0xA8FFFFFF)
            : Colors.white.withValues(alpha: .075),
        shape: CircleBorder(
          side: BorderSide(
            color: lightSurface
                ? Colors.white.withValues(alpha: .72)
                : Colors.white.withValues(alpha: .13),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: buttonSize,
            child: Center(
              child: AppIcon(
                icon,
                size: buttonSize * .56,
                color: color,
                liked: liked,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentEntry extends StatelessWidget {
  const _CommentEntry({
    required this.player,
    required this.song,
    this.lightPl = false,
  });

  final PlayerController player;
  final Song song;
  final bool lightPl;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final showComments = supportsComments(song);
        final timerActive = player.isSleepTimerActive;
        final timerFinishSong = player.isSleepFinishCurrentSong;
        final timerRemaining = player.sleepTimerRemaining;
        final timerTip = timerActive && timerRemaining != null
            ? '定时关闭（剩余 ${_formatSleepRemaining(timerRemaining)}）'
            : timerFinishSong
            ? '定时关闭（播完当前歌曲）'
            : '定时关闭';
        return Align(
          alignment: Alignment.centerRight,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 评论按钮（与进度条右缘对齐）
              if (showComments) ...[
                Tooltip(
                  message: '查看评论',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      onTap: () => openCommentPage(context, song),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: AppIcon(
                          Icons.comment_outlined,
                          size: 24,
                          color: lightPl
                              ? const Color(0xFF191B29).withValues(alpha: .62)
                              : Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // 定时关闭入口（原音乐游戏入口已移除）
              Tooltip(
                message: timerTip,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: () =>
                        showSleepTimerSheet(context: context, player: player),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 6,
                      ),
                      child: AppIcon(
                        timerActive || timerFinishSong
                            ? Icons.bedtime_rounded
                            : Icons.bedtime_outlined,
                        size: 24,
                        color: timerActive || timerFinishSong
                            ? (lightPl
                                  ? UdPalette.lilacFg(context)
                                  : Colors.white)
                            : (lightPl
                                  ? const Color(
                                      0xFF191B29,
                                    ).withValues(alpha: .62)
                                  : Colors.white70),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 方案 D 黑胶唱盘：黑胶外圈纹理旋转、中心封面随盘转动、右上唱臂随播放摆动。
/// 外层 Hero 由调用方提供，保证大小与位置不随歌词状态变化。
class _TurntableArtwork extends StatefulWidget {
  const _TurntableArtwork({required this.song, required this.isPlaying});

  final Song song;
  final bool isPlaying;

  @override
  State<_TurntableArtwork> createState() => _TurntableArtworkState();
}

class _TurntableArtworkState extends State<_TurntableArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    if (widget.isPlaying) _spinController.repeat();
  }

  @override
  void didUpdateWidget(covariant _TurntableArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_spinController.isAnimating) {
      _spinController.repeat();
    } else if (!widget.isPlaying && _spinController.isAnimating) {
      _spinController.stop();
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        if (side <= 0) return const SizedBox.shrink();
        final discSize = side * .96;
        final labelSize = discSize * .62;
        final armBaseSize = side * .16;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // 黑胶唱片本体（外圈开槽纹理 + 柔光扫掠 + 中心标签）
            Container(
              width: discSize,
              height: discSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF191840).withValues(alpha: .38),
                    blurRadius: 44,
                    spreadRadius: -14,
                    offset: const Offset(0, 26),
                  ),
                  BoxShadow(
                    color: const Color(0xFF141628).withValues(alpha: .14),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: RotationTransition(
                turns: _spinController,
                child: CustomPaint(
                  painter: const _VinylGroovePainter(),
                  child: Center(
                    child: Container(
                      width: labelSize,
                      height: labelSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .12),
                          width: 4,
                        ),
                      ),
                      child: ClipOval(
                        child: CrossfadeArtwork(
                          song: widget.song,
                          size: double.infinity,
                          previewPixels: _coverPreviewPixels,
                          borderRadius: 0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 中心轴点
            IgnorePointer(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F5FB),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .35),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ],
                ),
              ),
            ),
            // 唱臂旋转部（支点在唱臂根部）
            Positioned(
              right: side * .065,
              top: side * .055,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: widget.isPlaying ? 1 : -24),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (context, deg, child) {
                  return Transform.rotate(
                    angle: deg * math.pi / 180,
                    alignment: Alignment.topCenter,
                    child: child,
                  );
                },
                child: SizedBox(
                  width: side * .02,
                  height: side * .63,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFD9DCEB),
                                Color(0xFFF5F6FC),
                                Color(0xFFAEB4CC),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF0F1123,
                                ).withValues(alpha: .2),
                                blurRadius: 8,
                                offset: const Offset(3, 4),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -side * .02,
                        left: -side * .026,
                        child: Transform.rotate(
                          angle: 12 * math.pi / 180,
                          child: Container(
                            width: side * .072,
                            height: side * .098,
                            decoration: BoxDecoration(
                              color: const Color(0xFF26293A),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // 唱臂底座（盖在唱臂根部上方）
            Positioned(
              right: side * .02,
              top: side * .01,
              child: Container(
                width: armBaseSize,
                height: armBaseSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE6E8F5), Color(0xFFBFC4DA)],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: .55),
                    width: 4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF141632).withValues(alpha: .22),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: armBaseSize * .36,
                    height: armBaseSize * .36,
                    decoration: const BoxDecoration(
                      color: Color(0xFF3A3E52),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _VinylGroovePainter extends CustomPainter {
  const _VinylGroovePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final basePaint = Paint()..color = const Color(0xFF1B1D29);
    canvas.drawCircle(center, radius, basePaint);

    // 细密的黑胶开槽同心圆
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * .007
      ..color = const Color(0xFF2C2F3E);
    for (var r = radius * .67; r < radius - 2; r += radius * .017) {
      canvas.drawCircle(center, r, groovePaint);
    }

    // 锥形高光扫掠
    final sheenPaint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        startAngle: -.5,
        colors: [
          Colors.white.withValues(alpha: .16),
          Colors.transparent,
          Colors.transparent,
          Colors.white.withValues(alpha: .14),
          Colors.transparent,
          Colors.white.withValues(alpha: .16),
        ],
        stops: const [0, .12, .39, .5, .64, 1],
      ).createShader(rect);
    canvas.drawCircle(center, radius, sheenPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylGroovePainter oldDelegate) => false;
}
