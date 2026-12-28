import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// 设置页分区标题（方案 B：小号灰字，弱化分组层级）。
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          height: 17 / 12.5,
          color: isDark ? const Color(0xFF8D94A4) : const Color(0xFF7C8390),
        ),
      ),
    );
  }
}

/// 设置页卡片容器（方案 B：14 圆角、轻阴影、无明显描边）。
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(14);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? .18 : .03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: isDark ? const Color(0xFF191C24) : Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }
}

Color _settingsSubColor(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return isDark ? const Color(0xFF8D94A4) : const Color(0xFF8D93A0);
}

Color _settingsChevronColor(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return isDark ? const Color(0xFF4D5260) : const Color(0xFFBFC4CE);
}

/// 设置页普通条目。
class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.iconColor,
    this.titleColor,
    this.subtitle,
    this.trailingText,
    this.loading = false,
    this.onTap,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final Color? titleColor;
  final String? subtitle;

  /// 右侧当前值文案（如音质、启动方式、歌词延迟），与 [subtitle] 可同时使用。
  final String? trailingText;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveIconColor = iconColor ?? colorScheme.primary;
    final trailingText = this.trailingText;
    final hasTrailingText = trailingText != null && trailingText.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: subtitle != null ? 64 : 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              children: [
                SettingsIcon(
                  icon: icon,
                  color: effectiveIconColor,
                  loading: loading,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontSize: 14.5,
                                color: titleColor ?? colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                                height: 1.3,
                              ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11.5,
                                  color: _settingsSubColor(context),
                                  height: 1.32,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (hasTrailingText) ...[
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: Text(
                      trailingText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: _settingsSubColor(context),
                      ),
                    ),
                  ),
                ],
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: _settingsChevronColor(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 设置页开关条目。
class SettingsSwitchTile extends StatelessWidget {
  const SettingsSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.iconColor,
    this.subtitle,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: subtitle != null ? 64 : 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          children: [
            SettingsIcon(icon: icon, color: iconColor ?? colorScheme.primary),
            const SizedBox(width: 11),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: _settingsSubColor(context),
                          height: 1.32,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF2B6DE5),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: isDark
                  ? const Color(0xFF2E3340)
                  : const Color(0xFFE3E6EC),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ),
      ),
    );
  }
}

/// 设置页滑块条目（数值型设置）。
///
/// 拖动时只在本地更新显示，松手（[onChangeEnd]）才写盘——避免每移动一个
/// 像素就触发一次 SharedPreferences 写入与全局重建。
class SettingsSliderTile extends StatefulWidget {
  const SettingsSliderTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.max,
    required this.onChanged,
    this.subtitle,
    this.iconColor,
    this.min = 0,
    this.step = 1,
    this.unit = '',
    this.valueLabel,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final double value;
  final double min;
  final double max;

  /// 每个刻度代表的数值跨度。滑条刻度数由 `(max - min) / step` 推出。
  final double step;
  final String unit;

  /// 自定义当前值的显示文案；为空时显示 `数值 + unit`。
  final String Function(double value)? valueLabel;
  final ValueChanged<double> onChanged;

  @override
  State<SettingsSliderTile> createState() => _SettingsSliderTileState();
}

class _SettingsSliderTileState extends State<SettingsSliderTile> {
  late double _current;

  @override
  void initState() {
    super.initState();
    _current = widget.value.clamp(widget.min, widget.max);
  }

  @override
  void didUpdateWidget(covariant SettingsSliderTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部值变化（例如别处改了设置）时同步显示；拖动过程中不会触发，
    // 因为拖动期间父组件不会把新值写回来。
    if (widget.value != oldWidget.value ||
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max) {
      _current = widget.value.clamp(widget.min, widget.max);
    }
  }

  int get _divisions {
    final span = widget.max - widget.min;
    if (widget.step <= 0 || span <= 0) return 1;
    return (span / widget.step).round().clamp(1, 1000);
  }

  String get _label {
    final custom = widget.valueLabel;
    if (custom != null) return custom(_current);
    final rounded = _current.round();
    return '$rounded${widget.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SettingsIcon(
              icon: widget.icon,
              color: widget.iconColor ?? colorScheme.primary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (widget.subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: _settingsSubColor(context),
                      height: 1.32,
                    ),
                  ),
                ],
                Slider(
                  value: _current,
                  min: widget.min,
                  max: widget.max,
                  divisions: _divisions,
                  label: _label,
                  onChanged: (v) => setState(() => _current = v),
                  onChangeEnd: widget.onChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 设置条目前的无底托线性图标。
class SettingsIcon extends StatelessWidget {
  const SettingsIcon({
    super.key,
    required this.icon,
    required this.color,
    this.loading = false,
  });

  final IconData icon;
  final Color color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: 22,
      child: Center(
        child: loading
            ? SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            : Icon(icon, size: 20, color: color),
      ),
    );
  }
}

/// 设置条目分隔线。
class SettingsDivider extends StatelessWidget {
  const SettingsDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Divider(
      height: 1,
      indent: 45,
      endIndent: 0,
      color: isDark ? const Color(0xFF252832) : const Color(0xFFEFEFF4),
    );
  }
}
