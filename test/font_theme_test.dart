import 'package:flutter_test/flutter_test.dart';
import 'package:kgka_music_hl/ui/app_theme.dart';

void main() {
  test('浅色与深色主题不打包内置字体，使用平台默认字体', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (final style in [
        theme.textTheme.bodySmall,
        theme.textTheme.bodyMedium,
        theme.textTheme.bodyLarge,
        theme.textTheme.labelMedium,
        theme.textTheme.labelLarge,
        theme.textTheme.titleSmall,
        theme.textTheme.titleMedium,
        theme.textTheme.titleLarge,
        theme.textTheme.headlineSmall,
        theme.textTheme.headlineMedium,
        theme.textTheme.displaySmall,
        theme.textTheme.displayLarge,
        theme.primaryTextTheme.bodyMedium,
        theme.primaryTextTheme.titleMedium,
      ]) {
        expect(
          style?.fontFamily,
          anyOf(isNull, 'Roboto'),
          reason: '不打包内置字体，跟随平台默认字体（Android 走系统字体，桌面为 Roboto）',
        );
      }
    }
  });
}
