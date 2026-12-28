import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kgka_music_hl/ui/widgets/ud_icon.dart';
import 'package:kgka_music_hl/ui/widgets/ud_icon_data.dart';

void main() {
  testWidgets('所有 unDraw 图标与 AppIcon 映射均可正常解析绘制', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: [
                for (final name in kUdIconSvgMap.keys) UdIcon(name, size: 28),
                for (final name in kUdIconSvgMap.keys)
                  UdIcon(name, size: 24, hideBlob: true),
                const AppIcon(
                  Icons.play_arrow_rounded,
                  size: 24,
                  color: Colors.white,
                ),
                const AppIcon(
                  Icons.pause_rounded,
                  size: 24,
                  color: Colors.black,
                ),
                const AppIcon(Icons.favorite_rounded, liked: true),
                const AppIcon(Icons.favorite_border_rounded, liked: false),
                const AppIcon(Icons.chevron_left_rounded, color: Colors.white),
                const AppIcon(Icons.check_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test('设置页与库页替换后的 Material 图标均命中 unDraw 视觉映射', () {
    const mappedIcons = <IconData>[
      Icons.workspace_premium_rounded, // 我的 VIP
      Icons.logout_rounded, // 退出登录
      Icons.high_quality_rounded, // 音质
      Icons.auto_awesome_rounded, // 智能音质
      Icons.signal_cellular_alt_rounded, // 移动网络省流
      Icons.bluetooth, // 限制蓝牙音质
      Icons.power_settings_new_rounded, // 启动时
      Icons.headphones_rounded, // 自动播放
      Icons.directions_car_rounded, // 车载蓝牙歌词
      Icons.watch_rounded, // 蓝牙标题显示歌词
      Icons.tune_rounded, // 音效 / 歌词设置
      Icons.volume_up_rounded, // 音量均衡
      Icons.smartphone, // 与外部应用同时播放
      Icons.bar_chart_rounded, // 增加听歌时长
      Icons.layers_rounded, // 与其他应用同时播放
      Icons.lyrics_rounded, // 桌面歌词
      Icons.timer_outlined, // 歌词延迟
      Icons.palette_outlined, // 主题
      Icons.storage_rounded, // 缓存管理
      Icons.dns_rounded, // API 服务器地址
      Icons.description_outlined, // 运行日志
      Icons.download_rounded, // 检查更新
      Icons.info_outline_rounded, // 关于
      Icons.favorite_rounded, // 喜欢
      Icons.schedule_rounded, // 最近
      Icons.cloud_outlined, // 云盘
    ];
    for (final icon in mappedIcons) {
      expect(
        AppIcon.udIconNameFor(icon),
        isNotNull,
        reason: '图标 ${icon.codePoint} 应命中 unDraw 映射，避免回退为线框 Material 图标',
      );
    }
  });
}
