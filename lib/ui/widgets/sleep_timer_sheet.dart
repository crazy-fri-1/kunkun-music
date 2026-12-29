import 'dart:async';

import 'package:flutter/material.dart';
import 'ud_icon.dart';
import '../design_tokens.dart';

import '../../controllers/player_controller.dart';

/// 快捷时长（分钟）：保留原有 15/30/45/60/90，并新增 20 分钟。
const List<int> _kQuickMinutes = [15, 20, 30, 45, 60, 90];

/// 自定义时长步进（分钟）与取值范围。
const int _kStepMinutes = 5;
const int _kMinMinutes = 5;
const int _kMaxMinutes = 240;
const int _kDefaultMinutes = 30;

Future<void> showSleepTimerSheet({
  required BuildContext context,
  required PlayerController player,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // 矮屏 / 手表上内容可能超出半屏，允许弹层长高并滚动
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (context) => _SleepTimerSheet(player: player),
  );
}

String _formatSelectedMinutes(int minutes) {
  if (minutes < 60) return '$minutes 分钟';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return '$hours 小时';
  return '$hours 小时 $rest 分钟';
}

class _SleepTimerSheet extends StatefulWidget {
  const _SleepTimerSheet({required this.player});

  final PlayerController player;

  @override
  State<_SleepTimerSheet> createState() => _SleepTimerSheetState();
}

class _SleepTimerSheetState extends State<_SleepTimerSheet> {
  bool _finishSong = false;
  int _selectedMinutes = _kDefaultMinutes;

  @override
  void initState() {
    super.initState();
    widget.player.addListener(_onPlayerUpdate);
    _finishSong =
        widget.player.isSleepFinishCurrentSong ||
        widget.player.sleepFinishCurrentSongOption;
  }

  @override
  void dispose() {
    widget.player.removeListener(_onPlayerUpdate);
    super.dispose();
  }

  void _onPlayerUpdate() {
    if (mounted) {
      setState(() {
        _finishSong =
            widget.player.isSleepFinishCurrentSong ||
            widget.player.sleepFinishCurrentSongOption;
      });
    }
  }

  void _selectMinutes(int minutes) {
    final next = minutes.clamp(_kMinMinutes, _kMaxMinutes);
    if (next == _selectedMinutes) return;
    setState(() => _selectedMinutes = next);
  }

  void _adjustSelected(int delta) => _selectMinutes(_selectedMinutes + delta);

  void _setTimer(Duration duration) {
    if (_finishSong) {
      widget.player.setSleepTimerFinishSong(duration);
    } else {
      widget.player.setSleepTimer(duration);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final player = widget.player;
    final isActive =
        player.isSleepTimerActive || player.isSleepFinishCurrentSong;
    final canDecrease = _selectedMinutes > _kMinMinutes;
    final canIncrease = _selectedMinutes < _kMaxMinutes;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIcon(Icons.bedtime_rounded, color: colorScheme.primary),
                  const SizedBox(width: 10),
                  Text(
                    '定时播放',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  if (isActive)
                    TextButton(
                      onPressed: () {
                        player.cancelSleepTimer();
                        Navigator.of(context).pop();
                      },
                      child: const Text('关闭定时'),
                    ),
                ],
              ),
              if (isActive) ...[
                const SizedBox(height: 8),
                _ActiveTimerDisplay(player: player),
              ],
              const SizedBox(height: 16),
              // 播完当前歌曲开关
              Material(
                color: colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  value: _finishSong,
                  onChanged: (v) {
                    setState(() => _finishSong = v);
                    widget.player.updateSleepTimerOption(v);
                  },
                  title: const Text('播完当前歌曲再停止'),
                  subtitle: const Text('定时结束后，等当前歌曲播完再暂停'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const _SectionLabel('快捷时长'),
              const SizedBox(height: 10),
              // 三列等宽铺满整行，避免内容全挤在左侧
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const columns = 3;
                    const gap = 10.0;
                    final chipWidth =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final minutes in _kQuickMinutes)
                          SizedBox(
                            width: chipWidth,
                            child: _TimerChip(
                              key: ValueKey('sleep_timer_preset_$minutes'),
                              label: '$minutes 分钟',
                              selected: _selectedMinutes == minutes,
                              onTap: () => _selectMinutes(minutes),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
              const _SectionLabel('自定义时长'),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: '减少 $_kStepMinutes 分钟',
                        onPressed: canDecrease
                            ? () => _adjustSelected(-_kStepMinutes)
                            : null,
                        icon: const AppIcon(Icons.remove_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              _formatSelectedMinutes(_selectedMinutes),
                              key: const ValueKey('sleep_timer_selected_value'),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '每次调整 $_kStepMinutes 分钟 · 最长 ${_kMaxMinutes ~/ 60} 小时',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: '增加 $_kStepMinutes 分钟',
                        onPressed: canIncrease
                            ? () => _adjustSelected(_kStepMinutes)
                            : null,
                        icon: const AppIcon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  key: const ValueKey('sleep_timer_start'),
                  onPressed: () =>
                      _setTimer(Duration(minutes: _selectedMinutes)),
                  icon: const AppIcon(Icons.timer_outlined),
                  label: Text(
                    '开始定时 · ${_formatSelectedMinutes(_selectedMinutes)}',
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _ActiveTimerDisplay extends StatelessWidget {
  const _ActiveTimerDisplay({required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Duration?>(
      valueListenable: player.sleepTimerRemainingNotifier,
      builder: (context, remaining, _) {
        final finishSong = player.isSleepFinishCurrentSong;
        final counting =
            !finishSong && remaining != null && remaining > Duration.zero;
        String text;
        if (finishSong) {
          if (remaining != null && remaining > Duration.zero) {
            final m = remaining.inMinutes;
            final s = remaining.inSeconds.remainder(60);
            text =
                '播完歌曲再停止  ${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
          } else {
            text = '播完当前歌曲后停止';
          }
        } else if (counting) {
          final m = remaining.inMinutes;
          final s = remaining.inSeconds.remainder(60);
          text = '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
        } else {
          text = '已关闭';
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(
                    Icons.timer_outlined,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      text,
                      style: TextStyle(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              if (counting) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ActiveAdjustButton(
                      label: '-5 分钟',
                      tooltip: '定时减少 5 分钟',
                      onTap: () => player.adjustSleepTimer(
                        const Duration(minutes: -5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ActiveAdjustButton(
                      label: '+5 分钟',
                      tooltip: '定时增加 5 分钟',
                      onTap: () => player.adjustSleepTimer(
                        const Duration(minutes: 5),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActiveAdjustButton extends StatelessWidget {
  const _ActiveAdjustButton({
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.onPrimaryContainer,
          backgroundColor: colorScheme.onPrimaryContainer.withValues(
            alpha: 0.10,
          ),
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
        ),
      ),
    );
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({
    super.key,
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
    return Material(
      color: selected
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerHighest,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.60)
              : colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          height: 42,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: selected
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
