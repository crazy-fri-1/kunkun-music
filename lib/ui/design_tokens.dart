import 'package:flutter/material.dart';

/// 全局设计规范 Token：圆角 / 间距 / 阴影。
/// 新代码请优先使用这里定义的常量，避免散落魔法数值。
abstract final class AppRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double pill = 999;
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

abstract final class AppShadow {
  /// 常规面板阴影：保持克制，避免卡片漂浮感。
  static const List<BoxShadow> card = [
    BoxShadow(color: Color(0x12000000), blurRadius: 18, offset: Offset(0, 6)),
  ];

  /// 悬浮导航、播放器等高层组件的深阴影。
  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x26000000),
      blurRadius: 36,
      spreadRadius: -8,
      offset: Offset(0, 16),
    ),
    BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 3)),
  ];
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);
}

/// 方案 D「黑胶雾紫极简」与 unDraw 官方色板衍生色。
/// 仅定义视觉 token，不持有任何业务状态。
abstract final class UdPalette {
  static const primary = Color(0xFF6C63FF);
  static const primarySoft = Color(0xFFA8A3FF);
  static const heart = Color(0xFFFF4D6D);
  static const danger = Color(0xFFE5484D);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color phoneBg(BuildContext context) =>
      _isDark(context) ? const Color(0xFF161721) : const Color(0xFFF6F7FB);
  static Color cardBg(BuildContext context) =>
      _isDark(context) ? const Color(0xFF212330) : const Color(0xFFFFFFFF);
  static Color ink(BuildContext context) =>
      _isDark(context) ? const Color(0xFFF2F3FA) : const Color(0xFF171925);
  static Color ink2(BuildContext context) =>
      _isDark(context) ? const Color(0xFFA6AABD) : const Color(0xFF626779);
  static Color ink3(BuildContext context) =>
      _isDark(context) ? const Color(0xFF9096AD) : const Color(0xFF7E849B);
  static Color hairline(BuildContext context) => _isDark(context)
      ? Colors.white.withValues(alpha: .055)
      : const Color(0x0E181A2C);
  static Color lilacSoft(BuildContext context) =>
      _isDark(context) ? const Color(0xFF2B2D47) : const Color(0xFFECEEFF);
  static Color lilacFg(BuildContext context) =>
      _isDark(context) ? const Color(0xFFA3A9FF) : const Color(0xFF5660D8);
  static Color switchOn(BuildContext context) =>
      _isDark(context) ? const Color(0xFF9AA2FF) : const Color(0xFF1E2130);
  static Color vinylBody(BuildContext context) =>
      _isDark(context) ? const Color(0xFF101119) : const Color(0xFF1D1F2B);

  static Color udPrimary(BuildContext context) =>
      _isDark(context) ? const Color(0xFF857EFF) : const Color(0xFF6C63FF);
  static Color udPrimarySoft(BuildContext context) =>
      _isDark(context) ? const Color(0xFF5E58D6) : const Color(0xFFA8A3FF);
  static Color udInk(BuildContext context) =>
      _isDark(context) ? const Color(0xFFD9D7F7) : const Color(0xFF3F3D56);
  static Color udSoft(BuildContext context) =>
      _isDark(context) ? const Color(0xFF353357) : const Color(0xFFE6E5FA);
  static Color udSoftBg(BuildContext context) =>
      _isDark(context) ? const Color(0xFF2B2948) : const Color(0xFFF3F2FF);
  static Color heartOff(BuildContext context) =>
      _isDark(context) ? const Color(0xFF67628F) : const Color(0xFFB9B5DC);

  static List<BoxShadow> cardShadow(BuildContext context) => [
    BoxShadow(
      color: _isDark(context)
          ? Colors.black.withValues(alpha: .42)
          : const Color(0x1F20245C),
      blurRadius: 30,
      spreadRadius: -12,
      offset: const Offset(0, 14),
    ),
    if (!_isDark(context))
      const BoxShadow(
        color: Color(0x0820245C),
        blurRadius: 6,
        offset: Offset(0, 2),
      ),
  ];
}

abstract final class AppLayout {
  static const double miniPlayerHeight = 68;
  static const double miniPlayerGap = 10;
  static const double detailBottomPadding = 96;
  static const double mobileDockHeight = 88;
  static const double mobileChromeHeight = 112;
}
