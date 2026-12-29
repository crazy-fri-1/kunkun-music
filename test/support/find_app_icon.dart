import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kunkun_music/ui/widgets/ud_icon.dart';

/// 查找最初的 [AppIcon] 本体；未命中 unDraw 映射时兼容其原生 [Icon] 回退。
Finder findAppIcon(IconData icon) => find.byWidgetPredicate((w) {
  if (w is AppIcon) {
    if (w.icon == icon) return true;
    if (icon == Icons.favorite_rounded && w.liked == true) return true;
  }
  return w is Icon && w.icon == icon;
});
