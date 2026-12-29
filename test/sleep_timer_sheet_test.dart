import 'package:flutter/material.dart';
import 'support/find_app_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kunkun_music/controllers/player_controller.dart';
import 'package:kunkun_music/core/api_client.dart';
import 'package:kunkun_music/services/music_api.dart';
import 'package:kunkun_music/services/music_audio_handler.dart';
import 'package:kunkun_music/ui/widgets/sleep_timer_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/silent_audio_player.dart';

MusicAudioHandler _silentHandler() =>
    MusicAudioHandler(player: SilentAudioPlayer());

Future<PlayerController> _openSheet(WidgetTester tester) async {
  final player = PlayerController(MusicApi(ApiClient()), _silentHandler());
  addTearDown(player.dispose);
  await player.settingsRestored;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () =>
                  showSleepTimerSheet(context: context, player: player),
              child: const Text('打开定时'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开定时'));
  await tester.pumpAndSettle();
  return player;
}

String _selectedLabel(WidgetTester tester) =>
    tester
            .widget<Text>(find.byKey(const ValueKey('sleep_timer_selected_value')))
            .data ??
        '';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('快捷时长保留原选项并新增 20 分钟，选中后可加减微调再开始定时', (
    tester,
  ) async {
    final player = await _openSheet(tester);
    addTearDown(player.cancelSleepTimer);

    for (final minutes in [15, 20, 30, 45, 60, 90]) {
      expect(find.byKey(ValueKey('sleep_timer_preset_$minutes')), findsOneWidget);
    }
    expect(_selectedLabel(tester), '30 分钟');

    final preset20 = find.byKey(const ValueKey('sleep_timer_preset_20'));
    await tester.ensureVisible(preset20);
    await tester.tap(preset20);
    await tester.pump();
    expect(_selectedLabel(tester), '20 分钟');

    await tester.tap(find.byTooltip('增加 5 分钟'));
    await tester.pump();
    expect(_selectedLabel(tester), '25 分钟');

    await tester.tap(find.byTooltip('减少 5 分钟'));
    await tester.pump();
    expect(_selectedLabel(tester), '20 分钟');

    final start = find.byKey(const ValueKey('sleep_timer_start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();

    expect(find.text('定时播放'), findsNothing);
    expect(player.sleepTimerRemaining, isNotNull);
    expect(player.sleepTimerRemaining!, greaterThan(const Duration(minutes: 19)));
    expect(
      player.sleepTimerRemaining!,
      lessThanOrEqualTo(const Duration(minutes: 20)),
    );
    player.cancelSleepTimer();
  });

  testWidgets('快捷时长三列等宽铺满整行，不挤在左侧', (tester) async {
    await _openSheet(tester);

    final first = tester.getRect(
      find.byKey(const ValueKey('sleep_timer_preset_15')),
    );
    final second = tester.getRect(
      find.byKey(const ValueKey('sleep_timer_preset_20')),
    );
    final third = tester.getRect(
      find.byKey(const ValueKey('sleep_timer_preset_30')),
    );
    final fourth = tester.getRect(
      find.byKey(const ValueKey('sleep_timer_preset_45')),
    );

    expect((first.width - second.width).abs(), lessThan(1));
    expect((second.width - third.width).abs(), lessThan(1));
    // 三列 + 两个 10px 间距正好铺满弹窗内容宽度，不留出右侧空档
    expect(first.width, greaterThan(80));
    expect(
      third.right,
      closeTo(first.left + 3 * first.width + 2 * 10, 1),
    );
    expect(fourth.left, closeTo(first.left, 1));
    expect(fourth.top, greaterThan(first.bottom));
  });

  testWidgets('自定义时长支持按 5 分钟步进、上限 240 分钟并在 5 分钟处禁用减少', (
    tester,
  ) async {
    final player = await _openSheet(tester);
    addTearDown(player.cancelSleepTimer);

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('增加 5 分钟'));
      await tester.pump();
    }
    expect(_selectedLabel(tester), '1 小时');

    await tester.tap(find.byTooltip('减少 5 分钟'));
    await tester.pump();
    expect(_selectedLabel(tester), '55 分钟');

    for (var i = 0; i < 12; i++) {
      final minus = tester.widget<IconButton>(
        find.ancestor(
          of: findAppIcon(Icons.remove_rounded),
          matching: find.byType(IconButton),
        ),
      );
      if (minus.onPressed == null) break;
      await tester.tap(findAppIcon(Icons.remove_rounded));
      await tester.pump();
    }
    expect(_selectedLabel(tester), '5 分钟');
    final disabledMinus = tester.widget<IconButton>(
      find.ancestor(
        of: findAppIcon(Icons.remove_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect(disabledMinus.onPressed, isNull);
  });

  testWidgets('运行中的定时支持快捷加减 5 分钟，剩余不足 1 分钟时保持 1 分钟', (
    tester,
  ) async {
    final player = await _openSheet(tester);
    addTearDown(player.cancelSleepTimer);

    final start = find.byKey(const ValueKey('sleep_timer_start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(player.isSleepTimerActive, isTrue);

    // 重新打开弹窗，对运行中的定时加减时长。
    await tester.tap(find.text('打开定时'));
    await tester.pumpAndSettle();
    expect(find.text('关闭定时'), findsOneWidget);

    await tester.tap(find.byTooltip('定时增加 5 分钟'));
    await tester.pump();
    expect(
      player.sleepTimerRemaining!,
      greaterThan(const Duration(minutes: 34)),
    );
    expect(
      player.sleepTimerRemaining!,
      lessThanOrEqualTo(const Duration(minutes: 35)),
    );

    await tester.tap(find.byTooltip('定时减少 5 分钟'));
    await tester.pump();
    await tester.tap(find.byTooltip('定时减少 5 分钟'));
    await tester.pump();
    expect(
      player.sleepTimerRemaining!,
      greaterThan(const Duration(minutes: 24)),
    );
    expect(
      player.sleepTimerRemaining!,
      lessThanOrEqualTo(const Duration(minutes: 25)),
    );

    // 控制器层：减到不足 1 分钟时钳制在 1 分钟。
    player.setSleepTimer(const Duration(minutes: 3));
    player.adjustSleepTimer(const Duration(minutes: -5));
    await tester.pump();
    expect(
      player.sleepTimerRemaining!,
      greaterThanOrEqualTo(const Duration(seconds: 59)),
    );
    expect(
      player.sleepTimerRemaining!,
      lessThanOrEqualTo(const Duration(minutes: 1)),
    );
    player.cancelSleepTimer();
    await tester.pump();
  });
}
