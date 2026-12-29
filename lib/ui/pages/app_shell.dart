import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../widgets/ud_icon.dart';

import '../design_tokens.dart';

import 'package:flutter/services.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/download_controller.dart';
import '../../controllers/player_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../controllers/local_music_controller.dart';
import '../../services/cache_service.dart';
import '../../services/app_events.dart';
import '../../services/music_api.dart';
import '../widgets/liquid_glass_ui.dart';
import '../widgets/mini_player.dart';
import '../widgets/player_queue_view.dart';
import '../widgets/artwork.dart';
import '../widgets/car_left_player_panel.dart';
import '../widgets/state_selector.dart';
import '../widgets/toast.dart';
import '../adaptive_layout.dart';
import 'home_page.dart';
import 'library_page.dart';
import 'player_page.dart';
import 'radio_page.dart';
import 'rank_page.dart';
import 'search_page.dart';
import 'settings_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.api,
    required this.auth,
    required this.player,
    required this.cache,
    required this.downloads,
    required this.theme,
    required this.localMusic,
    this.playbackRestored,
  });

  final MusicApi api;
  final AuthController auth;
  final PlayerController player;
  final CacheService cache;
  final DownloadController downloads;
  final ThemeController theme;
  final LocalMusicController localMusic;
  final Future<void>? playbackRestored;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  var _index = 1; // 0=我的, 1=推荐(首页), 2=电台, 3=排行榜
  final _navigatorKey = GlobalKey<NavigatorState>();

  // 播放页覆盖层与桌面右侧队列抽屉
  final ValueNotifier<({bool visible, bool occluded})> _playerOverlayState =
      ValueNotifier((visible: false, occluded: false));
  bool get _playerVisible => _playerOverlayState.value.visible;
  bool get _shellOccluded => _playerOverlayState.value.occluded;
  bool _waitingForPlayback = false;
  PlayerRoute? _linkedPlayerRoute;
  Route<void>? _settingsRoute;
  Route<void>? _searchRoute;
  late final AnimationController _playerController;
  double _playerDragStartValue = 1.0; // 手势开始时动画值
  double _playerDragDistance = 0; // 跟随手指的累计拖动距离
  double _playerScreenWidth = 1;
  late List<Widget> _portraitPages;
  late List<Widget> _carPages;

  void _switchToMyTab() => setState(() => _index = 0);

  void _rebuildCachedPages() {
    final homePage = HomePage(
      api: widget.api,
      auth: widget.auth,
      player: widget.player,
      cache: widget.cache,
      theme: widget.theme,
      downloads: widget.downloads,
      localMusic: widget.localMusic,
      onSwitchToMyTab: _switchToMyTab,
      onOpenRank: () => _setPortraitIndex(1),
      onOpenRadio: () => _setPortraitIndex(2),
    );
    final radioPage = RadioPage(api: widget.api, player: widget.player);
    final rankPage = RankPage(
      api: widget.api,
      auth: widget.auth,
      player: widget.player,
      embedded: true,
    );
    final libraryPage = LibraryPage(
      api: widget.api,
      auth: widget.auth,
      player: widget.player,
      downloads: widget.downloads,
      theme: widget.theme,
      localMusic: widget.localMusic,
    );
    _portraitPages = [homePage, rankPage, radioPage, libraryPage];
    _carPages = [homePage, libraryPage, radioPage, rankPage];
  }

  void _setOverlayState({bool? visible, bool? occluded}) {
    final next = (
      visible: visible ?? _playerVisible,
      occluded: occluded ?? _shellOccluded,
    );
    if (_playerOverlayState.value != next) {
      _playerOverlayState.value = next;
    }
  }

  @override
  void initState() {
    super.initState();
    _rebuildCachedPages();
    _playerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..addListener(_syncShellOccluded);
    AppEvents.pendingSearch.addListener(_onSearchRequest);
    widget.auth.addListener(_onSearchRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onSearchRequest());
    AppEvents.openPlayerRequest.addListener(_onOpenPlayerRequest);
    AppEvents.openSettingsRequest.addListener(_onOpenSettingsRequest);
    // 冷启动深链（如小部件点击或外部链接）可能早于本组件挂载：统一等待会话与队列恢复。
    widget.auth.addListener(_onOpenPlayerRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onOpenPlayerRequest());
  }

  NavigatorState _activeNavigator(BuildContext context) {
    return _navigatorKey.currentState ??
        Toast.navigatorKey.currentState ??
        Navigator.of(context);
  }

  void _openSearch(BuildContext context, {String initialKeyword = ''}) {
    final navigator = _activeNavigator(context);
    _closePlayer();
    if (_searchRoute?.isCurrent == true && initialKeyword.isEmpty) {
      return;
    }
    final route = MaterialPageRoute<void>(
      builder: (_) => SearchPage(
        api: widget.api,
        auth: widget.auth,
        player: widget.player,
        initialKeyword: initialKeyword,
      ),
    );
    final future = _searchRoute?.isCurrent == true
        ? navigator.pushReplacement(route)
        : navigator.push(route);
    _searchRoute = route;
    future.whenComplete(() {
      if (identical(_searchRoute, route)) _searchRoute = null;
    });
  }

  void _onSearchRequest() {
    final keyword = AppEvents.pendingSearch.value;
    if (!mounted ||
        keyword == null ||
        widget.auth.isRestoring ||
        !widget.auth.isLoggedIn) {
      return;
    }
    AppEvents.pendingSearch.value = null;
    _openSearch(context, initialKeyword: keyword);
  }

  void _onOpenPlayerRequest() {
    if (!mounted || !AppEvents.hasPendingOpenPlayer) return;
    if (widget.auth.isRestoring ||
        !widget.auth.isLoggedIn ||
        _waitingForPlayback) {
      return;
    }
    if (widget.player.currentSong == null && widget.playbackRestored != null) {
      _waitingForPlayback = true;
      unawaited(
        widget.playbackRestored!.whenComplete(() {
          _waitingForPlayback = false;
          _presentLinkedPlayer();
        }),
      );
      return;
    }
    _presentLinkedPlayer();
  }

  void _presentLinkedPlayer() {
    if (!mounted ||
        widget.auth.isRestoring ||
        !widget.auth.isLoggedIn ||
        !AppEvents.consumePendingOpenPlayer()) {
      return;
    }
    // 二级页在首页覆盖层之上，使用迷你播放器路由，返回时保留原页面。
    if (widget.player.currentSong != null &&
        ModalRoute.of(context)?.isCurrent == false) {
      if (_linkedPlayerRoute?.isCurrent == true) return;
      final route = PlayerRoute(widget.player, widget.auth);
      _linkedPlayerRoute = route;
      Navigator.of(context, rootNavigator: true).push(route).whenComplete(() {
        if (identical(_linkedPlayerRoute, route)) _linkedPlayerRoute = null;
      });
    } else if (!_playerVisible) {
      _openPlayer();
    }
  }

  void _onOpenSettingsRequest() {
    if (!mounted || widget.auth.isRestoring || !widget.auth.isLoggedIn) return;
    _closePlayer();
    _openSettings(context);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api ||
        oldWidget.auth != widget.auth ||
        oldWidget.player != widget.player ||
        oldWidget.cache != widget.cache ||
        oldWidget.downloads != widget.downloads ||
        oldWidget.theme != widget.theme ||
        oldWidget.localMusic != widget.localMusic) {
      if (oldWidget.auth != widget.auth) {
        oldWidget.auth.removeListener(_onSearchRequest);
        oldWidget.auth.removeListener(_onOpenPlayerRequest);
        widget.auth.addListener(_onSearchRequest);
        widget.auth.addListener(_onOpenPlayerRequest);
      }
      _rebuildCachedPages();
    }
  }

  @override
  void dispose() {
    widget.auth.removeListener(_onSearchRequest);
    widget.auth.removeListener(_onOpenPlayerRequest);
    AppEvents.pendingSearch.removeListener(_onSearchRequest);
    AppEvents.openPlayerRequest.removeListener(_onOpenPlayerRequest);
    AppEvents.openSettingsRequest.removeListener(_onOpenSettingsRequest);
    _playerController.removeListener(_syncShellOccluded);
    _playerController.dispose();
    _playerOverlayState.dispose();
    super.dispose();
  }

  void _syncShellOccluded() {
    final occluded = _playerVisible && _playerController.value >= 1.0;
    if (occluded != _shellOccluded && mounted) {
      _setOverlayState(occluded: occluded);
    }
  }

  void _openPlayer() {
    if (widget.player.currentSong == null) {
      Toast.info('当前暂无正在播放的歌曲');
      return;
    }
    _setOverlayState(visible: true, occluded: false);
    _playerController.forward(from: 0);
  }

  void _closePlayer() {
    if (!_playerVisible) return;
    if (_playerController.status == AnimationStatus.reverse ||
        _playerController.isDismissed) {
      return;
    }
    if (_shellOccluded) {
      _setOverlayState(occluded: false);
    }
    _playerController.reverse().then((_) {
      if (mounted && _playerController.isDismissed) {
        _setOverlayState(visible: false, occluded: false);
      }
    });
  }

  Widget _wrapPlayerOverlay(Widget shell) {
    return ValueListenableBuilder<({bool visible, bool occluded})>(
      valueListenable: _playerOverlayState,
      child: RepaintBoundary(child: shell),
      builder: (context, overlay, cachedShell) {
        return Stack(
          children: [
            // 底层页面单独隔离成合成层：播放页滑入/滑出时只重绘覆盖层；
            // 完全展开遮挡后关闭底层 Ticker 与 Offstage，避免黑胶旋转、进度环和模糊底栏空转。
            ExcludeSemantics(
              excluding: overlay.visible,
              child: TickerMode(
                enabled: !overlay.occluded,
                child: Offstage(offstage: overlay.occluded, child: cachedShell),
              ),
            ),
            if (overlay.visible)
              Positioned.fill(
                child: PlayerRouteSemantics(
                  animation: _playerController,
                  child: _buildPlayerOverlay(),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPlayerOverlay() {
    final size = MediaQuery.sizeOf(context);
    if (!AdaptiveLayout.isWatchSize(size) && size.height >= size.width) {
      return PlayerPage(
        player: widget.player,
        auth: widget.auth,
        onClose: _closePlayer,
        transition: _playerController,
      );
    }
    // 手表等极小屏上左缘手势条按比例收窄，否则 60dp 会吞掉近 1/3 屏宽的
    // 触摸事件，导致播放页中部竖滑失效（内容看着"滑不动"）。
    final isWatch = AdaptiveLayout.isWatch(context);
    // 左缘手势条起点：TopBar（SafeArea + 8 padding + 48 按钮）之下，
    // 避免 opaque 条遮挡播放页左上角返回按钮。
    final topBarBottom =
        MediaQuery.paddingOf(context).top + (isWatch ? 40 : 64);
    // 底部留出控制按钮与歌词缩放按钮区域，避免 opaque 条遮挡点击。
    final bottomControlsHeight =
        MediaQuery.paddingOf(context).bottom + (isWatch ? 48 : 96);
    return Stack(
      children: [
        SlideTransition(
          position: _playerController.drive(
            Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)),
          ),
          // ClipRect 必须放在 SlideTransition 内部、包着 PlayerPage：
          // 1) 播放页内的 _ArtworkBackground 使用 OverflowBox 把封面放大
          //    1.5 倍 + ImageFiltered(blur 34)，模糊层是 offscreen layer
          //    合成，会绕过外层 Stack 的 clip；ClipRect 作为 ImageFiltered
          //    的 RenderObject 祖先能约束其绘制边界；
          // 2) ClipRect 跟随 SlideTransition 移动，裁剪边界 = 移动后的
          //    播放页边界，关闭时放大溢出的模糊封面被裁掉，不再盖在底层
          //    首页上造成"模糊遮罩"。
          child: RepaintBoundary(
            child: ClipRect(
              child: PlayerPage(
                player: widget.player,
                auth: widget.auth,
                onClose: _closePlayer,
              ),
            ),
          ),
        ),
        // 左缘手势条：用于横屏/极小屏滑动收起播放页。
        Positioned(
          left: 0,
          top: topBarBottom,
          bottom: bottomControlsHeight,
          width: isWatch ? 24 : 60,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) {
              _playerDragStartValue = _playerController.value;
              _playerScreenWidth = MediaQuery.sizeOf(context).width;
              _playerDragDistance = 0;
            },
            onHorizontalDragUpdate: (details) {
              final delta = details.primaryDelta ?? 0;
              _playerDragDistance += delta;
              final maxDrag = _playerScreenWidth;
              final progress =
                  (_playerDragStartValue - (_playerDragDistance / maxDrag))
                      .clamp(0.0, 1.0);
              _playerController.value = progress;
            },
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              final shouldClose =
                  _playerDragDistance > _playerScreenWidth * 0.25 ||
                  (velocity > 200 && _playerDragDistance > 0);
              _playerDragDistance = 0;
              if (shouldClose) {
                _closePlayer();
              } else {
                _playerController.animateBack(1.0);
              }
            },
            onHorizontalDragCancel: () {
              _playerDragDistance = 0;
              if (_playerController.value < 1.0) {
                _playerController.animateBack(1.0);
              }
            },
          ),
        ),
      ],
    );
  }

  /// 竖屏/侧栏页面索引：0=首页(推荐)、1=排行榜、2=电台、3=我的。
  int _getPortraitIndex() {
    if (_index == 1) return 0;
    if (_index == 3) return 1;
    if (_index == 2) return 2;
    return 3;
  }

  void _setPortraitIndex(int index) {
    setState(() {
      _index = switch (index) {
        0 => 1,
        1 => 3,
        2 => 2,
        _ => 0,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return _buildShell(context);
  }

  Widget _buildShell(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final colorScheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;

    // 车机布局：仅在横屏且开启车机模式时启用（左侧播放面板 + 顶栏）。
    // 关闭时回到普通布局（宽屏用 NavigationRail），与原项目行为一致；
    // 平板横屏适配留给上游后续开发。
    if (isLandscape && widget.theme.carModeEnabled) {
      // 车机模式下文字相对放大（保留系统无障碍设置）。
      final baseTextScaler = MediaQuery.textScalerOf(context);
      final scaledTextScaler = _RelativeTextScaler(
        base: baseTextScaler,
        multiplier: widget.theme.carModeScale,
      );
      return _wrapPlayerOverlay(
        MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaledTextScaler),
          child: PopScope(
            // 拦截 Android 返回键：先尝试 pop 内层 Navigator（搜索/设置/歌单等
            // push 到内层 Navigator 的页面），内层无法 pop 时才退出应用。
            // 不加 PopScope 会导致返回键只 pop root Navigator（只有一个 AppShell
            // route），从歌单页面返回直接退出应用。
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_playerVisible) {
                _closePlayer();
                return;
              }
              final nav = _navigatorKey.currentState;
              if (nav != null && nav.canPop()) {
                nav.pop();
              } else {
                SystemNavigator.pop();
              }
            },
            child: Scaffold(
              body: Row(
                children: [
                  CarLeftPlayerPanel(
                    player: widget.player,
                    auth: widget.auth,
                    onOpenPlayer: _openPlayer,
                  ),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(
                    child: Navigator(
                      key: _navigatorKey,
                      onGenerateRoute: (settings) {
                        return MaterialPageRoute(
                          builder: (navContext) {
                            final activePageIndex = switch (_index) {
                              0 => 1,
                              2 => 2,
                              3 => 3,
                              _ => 0,
                            };

                            return Scaffold(
                              body: Column(
                                children: [
                                  _buildCarTopNavBar(navContext, colorScheme),
                                  const Divider(height: 1),
                                  Expanded(
                                    child: _LazyIndexedStack(
                                      index: activePageIndex,
                                      children: _carPages,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Original Portrait Layout
    final useNavRail = size.width >= 720;
    final portraitIndex = _getPortraitIndex();

    Widget pageArea = Stack(
      children: [
        Positioned.fill(
          child: _LazyIndexedStack(
            index: portraitIndex,
            children: _portraitPages,
          ),
        ),
        if (useNavRail)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset + 16,
            child: MiniPlayer(
              player: widget.player,
              auth: widget.auth,
              onOpenPlayer: _openPlayer,
            ),
          ),
      ],
    );

    Widget mainContent = pageArea;
    if (useNavRail) {
      final railAndContent = Row(
        children: [
          _KaNavigationRail(
            currentIndex: portraitIndex,
            auth: widget.auth,
            onTap: _setPortraitIndex,
            onSettings: () => _openSettings(context),
          ),
          Expanded(child: pageArea),
        ],
      );
      mainContent = railAndContent;
    }

    return _wrapPlayerOverlay(
      // 底层 Scaffold 会被缓存，返回拦截仍须随浮层开关同步更新。
      ValueListenableBuilder<({bool visible, bool occluded})>(
        valueListenable: _playerOverlayState,
        builder: (context, overlay, child) => PopScope(
          canPop: !overlay.visible,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _playerVisible) _closePlayer();
          },
          child: child!,
        ),
        child: Scaffold(
          extendBody: true,
          backgroundColor: Colors.transparent,
          body: LiquidGlassBackground(
            child: AdaptiveContentPadding(child: mainContent),
          ),
          bottomNavigationBar: useNavRail
              ? null
              : _KaBottomDock(
                  currentIndex: portraitIndex,
                  onTap: _setPortraitIndex,
                  player: widget.player,
                  auth: widget.auth,
                  onOpenPlayer: _openPlayer,
                ),
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    if (_settingsRoute?.isCurrent == true) return;
    final route = MaterialPageRoute<void>(
      builder: (_) => SettingsPage(
        api: widget.api,
        auth: widget.auth,
        player: widget.player,
        theme: widget.theme,
        downloads: widget.downloads,
        cache: widget.cache,
        localMusic: widget.localMusic,
      ),
    );
    _settingsRoute = route;
    _activeNavigator(context).push(route).whenComplete(() {
      if (identical(_settingsRoute, route)) _settingsRoute = null;
    });
  }

  Widget _buildCarTopNavBar(BuildContext context, ColorScheme colorScheme) {
    final tabs = ['我的', '推荐', '电台', '排行榜'];
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      // 顶部加上状态栏高度，避免导航栏内容被状态栏遮挡
      padding: EdgeInsets.fromLTRB(16, topInset, 16, 0),
      height: 72 + topInset, // Increased from 64
      child: Row(
        children: [
          // Search Pill Button
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SearchPage(
                  api: widget.api,
                  auth: widget.auth,
                  player: widget.player,
                ),
              ),
            ),
            child: Container(
              height: 46, // Increased from 38
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
              ), // Increased from 16
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: .54,
                ),
                borderRadius: BorderRadius.circular(
                  AppRadius.xxl,
                ), // Increased from 19 (height/2)
              ),
              child: Row(
                children: [
                  AppIcon(
                    Icons.search_rounded,
                    color: colorScheme.onSurfaceVariant,
                    size: 22, // Increased from 20
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '搜索',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 16, // Increased from default
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 32), // Increased from 24
          // Choice Chip Tabs
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in tabs.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ), // Increased from 6
                      child: ChoiceChip(
                        showCheckmark: false,
                        label: Text(
                          entry.$2,
                          style: TextStyle(
                            fontSize: 17, // Increased from default
                            fontWeight: _index == entry.$1
                                ? FontWeight.w900
                                : FontWeight.w600,
                          ),
                        ),
                        selected: _index == entry.$1,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _index = entry.$1;
                            });
                          }
                        },
                        selectedColor: colorScheme.primary.withValues(
                          alpha: 0.18,
                        ),
                        labelStyle: TextStyle(
                          color: _index == entry.$1
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        backgroundColor: Colors.transparent,
                        side: BorderSide.none,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ), // Added explicit padding
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.md,
                          ), // Added explicit shape for larger tap area
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Settings Icon
          IconButton(
            tooltip: '设置',
            iconSize: 28, // Increased iconSize from default (24)
            icon: const AppIcon(Icons.settings_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsPage(
                    api: widget.api,
                    auth: widget.auth,
                    player: widget.player,
                    theme: widget.theme,
                    downloads: widget.downloads,
                    cache: widget.cache,
                    localMusic: widget.localMusic,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 只在首次被选中时才构建对应 child 的 [IndexedStack]。
///
/// 普通 IndexedStack 会一次性构建全部 children，导致所有页面
/// 都在 initState 中发起网络请求。这里通过懒构建
/// 保证只有被访问过的 tab 才会真正初始化，避免重复请求与重复监听。
class _LazyIndexedStack extends StatefulWidget {
  const _LazyIndexedStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_LazyIndexedStack> createState() => _LazyIndexedStackState();
}

class _LazyIndexedStackState extends State<_LazyIndexedStack> {
  final _built = <int>{};

  @override
  void initState() {
    super.initState();
    _built.add(widget.index);
  }

  @override
  void didUpdateWidget(covariant _LazyIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _built.add(widget.index);
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _built.contains(i)
              ? TickerMode(
                  enabled: i == widget.index,
                  child: widget.children[i],
                )
              : const SizedBox.shrink(),
      ],
    );
  }
}

/// 在已有 [TextScaler] 基础上再乘固定倍数（Flutter 内置 TextScaler 无 `*` 运算符）。
class _RelativeTextScaler extends TextScaler {
  const _RelativeTextScaler({required this.base, required this.multiplier});

  final TextScaler base;
  final double multiplier;

  @override
  double scale(double fontSize) => base.scale(fontSize) * multiplier;

  @override
  double get textScaleFactor {
    // ignore: deprecated_member_use
    final baseFactor = base.textScaleFactor;
    return baseFactor * multiplier;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _RelativeTextScaler &&
          base == other.base &&
          multiplier == other.multiplier;

  @override
  int get hashCode => Object.hash(base, multiplier);

  @override
  String toString() => '$base × $multiplier';
}

/// 主导航：参考 Levyra 的窄侧栏结构，使用 BitChord 的中性选中态。
class _KaNavigationRail extends StatelessWidget {
  const _KaNavigationRail({
    required this.currentIndex,
    required this.auth,
    required this.onTap,
    required this.onSettings,
  });

  final int currentIndex;
  final AuthController auth;
  final ValueChanged<int> onTap;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final profile = auth.profile;
    return Container(
      width: 88,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Image.asset(
                    'lib/assets/logo_app.png',
                    width: 44,
                    height: 44,
                    cacheWidth: 128,
                    cacheHeight: 128,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _KaRailDestination(
                          label: '首页',
                          icon: Icons.home_outlined,
                          selectedIcon: Icons.home_rounded,
                          selected: currentIndex == 0,
                          onTap: () => onTap(0),
                        ),
                        const SizedBox(height: 4),
                        _KaRailDestination(
                          label: '排行榜',
                          icon: Icons.leaderboard_rounded,
                          selectedIcon: Icons.leaderboard_rounded,
                          selected: currentIndex == 1,
                          onTap: () => onTap(1),
                        ),
                        const SizedBox(height: 4),
                        _KaRailDestination(
                          label: '电台',
                          icon: Icons.radio_rounded,
                          selectedIcon: Icons.radio_rounded,
                          selected: currentIndex == 2,
                          onTap: () => onTap(2),
                        ),
                        const SizedBox(height: 4),
                        _KaRailDestination(
                          label: '我的',
                          icon: Icons.library_music_outlined,
                          selectedIcon: Icons.library_music_rounded,
                          selected: currentIndex == 3,
                          onTap: () => onTap(3),
                        ),
                        const SizedBox(height: 12),
                        _KaRailDestination(
                          label: '设置',
                          icon: Icons.settings_outlined,
                          selectedIcon: Icons.settings_rounded,
                          selected: false,
                          onTap: onSettings,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Tooltip(
                  message: profile?.nickname ?? 'Fono 用户',
                  child: Artwork(
                    url: profile?.avatarUrl,
                    size: 40,
                    borderRadius: AppRadius.pill,
                    icon: Icons.person_rounded,
                  ),
                ),
                const SizedBox(height: 14),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _KaRailDestination extends StatelessWidget {
  const _KaRailDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.ease,
            height: 58,
            decoration: BoxDecoration(
              color: selected
                  ? colorScheme.primary.withValues(alpha: .10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  selected ? selectedIcon : icon,
                  color: selected
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                  size: 22,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端分离悬浮底栏：左侧播放队列圆钮、中间迷你播放胶囊、右侧首页/我的切换圆钮。
/// 排行榜与电台入口已移到首页顶部搜索左侧。
class _KaBottomDock extends StatelessWidget {
  const _KaBottomDock({
    required this.currentIndex,
    required this.onTap,
    required this.player,
    required this.auth,
    required this.onOpenPlayer,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final PlayerController player;
  final AuthController auth;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final onMine = currentIndex == 3;
    final ink = UdPalette.ink(context);

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          bottomInset > 0 ? bottomInset + 8 : 16,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SizedBox(
              height: 58,
              child: Row(
                children: [
                  _DockCircleButton(
                    tooltip: '播放队列',
                    semanticLabel: '播放队列',
                    onTap: () =>
                        showPlayerQueue(context, player: player, auth: auth),
                    child: _DockGlyphIcon(
                      glyph: _DockGlyph.queue,
                      color: ink,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LiteMiniPlayerPill(
                      player: player,
                      onOpenPlayer: onOpenPlayer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _HomeMineSwitchButton(
                    showHome: onMine,
                    onTap: () => onTap(onMine ? 0 : 3),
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

/// QQ 音乐简洁版风格：分离悬浮白色圆钮。
class _DockCircleButton extends StatelessWidget {
  const _DockCircleButton({
    required this.tooltip,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final String semanticLabel;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: UdPalette.cardShadow(context),
          ),
          child: Material(
            color: UdPalette.cardBg(context),
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// 首页 / 我的创意切换钮：unDraw 授权插画裁切（向日葵花冠 ⇄ 戴耳机听歌的人），
/// 切换时做 3D 立体翻转 + 弹性缩放 + 品牌色扩散光环，保持无底栏文字标签。
class _HomeMineSwitchButton extends StatefulWidget {
  const _HomeMineSwitchButton({required this.showHome, required this.onTap});

  /// true 表示图标画「首页」（当前在「我的」页，点击回首页）；
  /// false 表示图标画「我的」（当前在首页，点击进「我的」）。
  final bool showHome;
  final VoidCallback onTap;

  @override
  State<_HomeMineSwitchButton> createState() => _HomeMineSwitchButtonState();
}

class _HomeMineSwitchButtonState extends State<_HomeMineSwitchButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late bool _previousShowHome;

  @override
  void initState() {
    super.initState();
    _previousShowHome = widget.showHome;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
  }

  @override
  void didUpdateWidget(covariant _HomeMineSwitchButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showHome != widget.showHome) {
      _previousShowHome = oldWidget.showHome;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    unawaited(HapticFeedback.selectionClick());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = widget.showHome ? '首页' : '我的';

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox(
          width: 58,
          height: 58,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _ctrl,
                    builder: (context, _) {
                      final t = _ctrl.value;
                      if (t <= 0 || t >= 1) return const SizedBox.shrink();
                      final fade = (1 - t) * (1 - t);
                      return Transform.scale(
                        scale: 0.94 + t * 0.6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: accent.withValues(alpha: .6 * fade),
                              width: 2.6 - 1.6 * t,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: UdPalette.cardShadow(context),
                ),
                child: Material(
                  // 浅色插画衬底托出花冠/耳机人物的紫与墨细节，深浅主题下一致清晰。
                  color: isDark ? const Color(0xFFF1EFFB) : Colors.white,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _handleTap,
                    customBorder: const CircleBorder(),
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _ctrl,
                        builder: (context, _) {
                          final raw = _ctrl.value;
                          final angle =
                              Curves.easeInOutCubic.transform(raw) * math.pi;
                          final isSecondHalf = angle >= math.pi / 2;
                          final faceShowHome = isSecondHalf
                              ? widget.showHome
                              : _previousShowHome;
                          final localAngle = isSecondHalf
                              ? angle - math.pi
                              : angle;
                          final pop = 1.0 + 0.14 * math.sin(raw * math.pi);
                          final matrix = Matrix4.identity()
                            ..setEntry(3, 0, 0.0018)
                            ..rotateY(localAngle);
                          return Transform(
                            alignment: Alignment.center,
                            transform: matrix,
                            child: Transform.scale(
                              scale: pop,
                              child: _DockGlyphIcon(
                                glyph: faceShowHome
                                    ? _DockGlyph.home
                                    : _DockGlyph.user,
                                color: UdPalette.ink(context),
                                size: 25,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DockGlyph { home, user, queue }

/// 最初的细线几何底栏图标：24 网格、1.85 描边，不叠色块。
class _DockGlyphIcon extends StatelessWidget {
  const _DockGlyphIcon({
    required this.glyph,
    required this.color,
    required this.size,
  });

  final _DockGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DockGlyphPainter(glyph: glyph, color: color),
    );
  }
}

class _DockGlyphPainter extends CustomPainter {
  const _DockGlyphPainter({required this.glyph, required this.color});

  final _DockGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.85
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (glyph) {
      case _DockGlyph.home:
        final roof = Path()
          ..moveTo(2.9, 10.8)
          ..lineTo(12, 3.3)
          ..lineTo(21.1, 10.8);
        final body = Path()
          ..moveTo(4.8, 9.4)
          ..lineTo(4.8, 19.1)
          ..quadraticBezierTo(4.8, 20.2, 5.9, 20.2)
          ..lineTo(9.3, 20.2)
          ..lineTo(9.3, 14.3)
          ..lineTo(14.7, 14.3)
          ..lineTo(14.7, 20.2)
          ..lineTo(18.1, 20.2)
          ..quadraticBezierTo(19.2, 20.2, 19.2, 19.1)
          ..lineTo(19.2, 9.4);
        canvas.drawPath(roof, paint);
        canvas.drawPath(body, paint);
      case _DockGlyph.user:
        canvas.drawCircle(const Offset(12, 7.8), 3.55, paint);
        final shoulders = Path()
          ..moveTo(5.4, 20)
          ..cubicTo(5.4, 16.3, 8.3, 14.2, 12, 14.2)
          ..cubicTo(15.7, 14.2, 18.6, 16.3, 18.6, 20);
        canvas.drawPath(shoulders, paint);
      case _DockGlyph.queue:
        final chevron = Path()
          ..moveTo(11.2, 8.2)
          ..lineTo(7.4, 12)
          ..lineTo(11.2, 15.8);
        final curve = Path()
          ..moveTo(16.2, 5.6)
          ..cubicTo(12.4, 8.1, 12.4, 15.9, 16.2, 18.4);
        canvas.drawPath(chevron, paint);
        canvas.drawPath(curve, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DockGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}

/// QQ 音乐简洁版中间独立迷你播放胶囊：封面 + 歌名/歌手 + 播放暂停。
class _LiteMiniPlayerPill extends StatelessWidget {
  const _LiteMiniPlayerPill({required this.player, required this.onOpenPlayer});

  final PlayerController player;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    final ink = UdPalette.ink(context);
    final ink3 = UdPalette.ink3(context);

    return ListenableSelector<
      ({String songKey, bool isPlaying, bool isPreparing})?
    >(
      listenable: player,
      selector: () {
        final song = player.currentSong;
        if (song == null) return null;
        return (
          songKey:
              '${song.source.name}|${song.id}|${song.title}|${song.artist}|${song.coverUrl}',
          isPlaying: player.isPlaying,
          isPreparing: player.isPreparing,
        );
      },
      builder: (context, _, _) {
        final song = player.currentSong;
        final isPlaying = song != null && player.isPlaying;
        final title = song?.title ?? '暂无播放';
        final artist = song?.artist ?? '点击播放音乐';

        return Container(
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: UdPalette.cardShadow(context),
          ),
          child: Material(
            color: UdPalette.cardBg(context),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenPlayer,
              onLongPress: song == null
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      unawaited(player.togglePlay());
                    },
              child: SizedBox(
                height: 58,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(5),
                      child: song != null
                          ? Artwork(
                              url: song.coverUrl,
                              size: 48,
                              borderRadius: 24,
                            )
                          : ClipOval(
                              child: Image.asset(
                                'lib/assets/logo_app.png',
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: ink,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: ink3,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (song != null) ...[
                      SizedBox.square(
                        dimension: 34,
                        child: IconButton(
                          tooltip: isPlaying ? '暂停' : '播放',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 34,
                            height: 34,
                          ),
                          onPressed: player.isPreparing
                              ? null
                              : () => unawaited(player.togglePlay()),
                          icon: AppIcon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 23,
                            color: ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ] else
                      const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
