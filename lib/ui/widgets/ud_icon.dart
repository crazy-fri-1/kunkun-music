import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'ud_icon_data.dart';

/// unDraw 双色扁平图标组件（画布 32×32），直接复刻方案 D 设计稿 SVG。
///
/// 纯视觉组件：不绑定点击、不持有业务状态。
class UdIcon extends StatelessWidget {
  const UdIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.hideBlob = false,
    this.vars = const {},
  });

  final String name;
  final double size;

  /// 对应设计稿 CSS `.ud-blob { display: none }`：去掉浅紫底块，只留主体图形。
  final bool hideBlob;

  /// 覆盖 SVG 中的 CSS 变量（如 `--h-c`、`--icon-fg`、`--ud-ink`）。
  final Map<String, Color> vars;

  @override
  Widget build(BuildContext context) {
    if (!kUdIconSvgMap.containsKey(name)) {
      return SizedBox.square(dimension: size);
    }
    final resolvedVars = <String, Color>{
      '--ud-primary': UdPalette.udPrimary(context),
      '--ud-primary-soft': UdPalette.udPrimarySoft(context),
      '--ud-ink': UdPalette.udInk(context),
      '--ud-soft': UdPalette.udSoft(context),
      '--ud-soft-bg': UdPalette.udSoftBg(context),
      '--ud-heart-off': UdPalette.heartOff(context),
      '--card-bg': UdPalette.cardBg(context),
      ...vars,
    };
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _UdSvgPainter(
          root: _SvgNodeCache.forName(name),
          hideBlob: hideBlob,
          vars: resolvedVars,
        ),
      ),
    );
  }
}

/// 与 Material [Icon] 参数兼容的视觉适配器：命中映射时绘制 unDraw 图标，
/// 未命中时回退原生 [Icon]，保证语义尺寸与回退表现不变。
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.hideBlob = false,
    this.liked,
    this.vars = const {},
    this.semanticLabel,
    this.textDirection,
    this.shadows,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final bool hideBlob;
  final bool? liked;
  final Map<String, Color> vars;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final List<Shadow>? shadows;

  static const _filledHeart = Icons.favorite_rounded;
  static const _filledHeartPlain = Icons.favorite;

  @override
  Widget build(BuildContext context) {
    final mapping = udIconNameFor(icon);
    final effectiveSize = size ?? 24;
    if (mapping == null) {
      return Icon(
        icon,
        size: effectiveSize,
        color: color,
        semanticLabel: semanticLabel,
        textDirection: textDirection,
        shadows: shadows,
      );
    }
    final resolved = <String, Color>{...vars};
    // 单前景/线条图标允许沿用调用方 color（例如白底紫心播放钮、深色描边 chevron）。
    if (mapping == 'play' || mapping == 'pause') {
      if (color != null) resolved.putIfAbsent('--icon-fg', () => color!);
    }
    if (mapping == 'skipPrev' || mapping == 'skipNext') {
      if (color != null) {
        resolved.putIfAbsent('--ud-primary', () => color!);
        resolved.putIfAbsent('--ud-ink', () => color!);
      }
    }
    if (mapping == 'check') {
      if (color != null) resolved.putIfAbsent('--ud-check-fg', () => color!);
    }
    if (mapping.startsWith('chevron') ||
        mapping == 'closeX' ||
        mapping == 'arrowLeft' ||
        mapping == 'arrowRight') {
      if (color != null) resolved.putIfAbsent('--ud-ink', () => color!);
    }
    if (mapping == 'heart') {
      final isLiked =
          liked ?? (icon == _filledHeart || icon == _filledHeartPlain);
      if (isLiked) {
        resolved.putIfAbsent('--h-c', () => UdPalette.heart);
      }
    }
    final udIcon = UdIcon(
      mapping,
      size: effectiveSize,
      hideBlob: hideBlob,
      vars: resolved,
    );
    return semanticLabel == null
        ? udIcon
        : Semantics(label: semanticLabel!, child: udIcon);
  }

  static String? udIconNameFor(IconData icon) {
    return _iconDataMap[icon];
  }

  static final Map<IconData, String> _iconDataMap = {
    Icons.workspace_premium_rounded: 'crown',
    Icons.logout_rounded: 'logout',
    Icons.power_settings_new_rounded: 'power',
    Icons.watch_rounded: 'watch',
    Icons.layers_rounded: 'layers',
    Icons.add: 'plus',
    Icons.add_rounded: 'plus',
    Icons.add_circle_outline_rounded: 'plus',
    Icons.expand_more: 'chevronDown',
    Icons.expand_more_rounded: 'chevronDown',
    Icons.keyboard_arrow_down_rounded: 'chevronDown',
    Icons.expand_less: 'chevronUp',
    Icons.expand_less_rounded: 'chevronUp',
    Icons.keyboard_arrow_up_rounded: 'chevronUp',
    Icons.chevron_left: 'chevronLeft',
    Icons.chevron_left_rounded: 'chevronLeft',
    Icons.chevron_right: 'chevronRight',
    Icons.chevron_right_rounded: 'chevronRight',
    Icons.arrow_forward_ios_rounded: 'chevronRight',
    Icons.arrow_back: 'arrowLeft',
    Icons.arrow_back_rounded: 'arrowLeft',
    Icons.arrow_back_ios_rounded: 'arrowLeft',
    Icons.arrow_forward_rounded: 'arrowRight',
    Icons.close: 'closeX',
    Icons.close_rounded: 'closeX',
    Icons.check: 'check',
    Icons.check_rounded: 'check',
    Icons.favorite_rounded: 'heart',
    Icons.favorite: 'heart',
    Icons.favorite_border_rounded: 'heart',
    Icons.favorite_border: 'heart',
    Icons.settings: 'udSettings',
    Icons.settings_rounded: 'udSettings',
    Icons.settings_outlined: 'udSettings',
    Icons.bar_chart: 'udChart',
    Icons.bar_chart_rounded: 'udChart',
    Icons.leaderboard_rounded: 'udChart',
    Icons.home_outlined: 'udHome',
    Icons.home_rounded: 'udHome',
    Icons.home: 'udHome',
    Icons.library_music_outlined: 'udMusic',
    Icons.library_music_rounded: 'udMusic',
    Icons.music_note_rounded: 'udMusic',
    Icons.refresh_rounded: 'udRefresh',
    Icons.refresh: 'udRefresh',
    Icons.cached_rounded: 'udRefresh',
    Icons.play_arrow_rounded: 'play',
    Icons.play_arrow: 'play',
    Icons.play_arrow_outlined: 'play',
    Icons.pause_rounded: 'pause',
    Icons.pause: 'pause',
    Icons.skip_previous_rounded: 'skipPrev',
    Icons.skip_previous: 'skipPrev',
    Icons.skip_next_rounded: 'skipNext',
    Icons.skip_next: 'skipNext',
    Icons.repeat_rounded: 'repeat',
    Icons.repeat: 'repeat',
    Icons.repeat_one_rounded: 'repeatOne',
    Icons.repeat_one: 'repeatOne',
    Icons.shuffle_rounded: 'shuffle',
    Icons.shuffle: 'shuffle',
    Icons.queue_music_rounded: 'queue',
    Icons.queue_music: 'queue',
    Icons.more_horiz_rounded: 'more',
    Icons.more_horiz: 'more',
    Icons.search_rounded: 'search',
    Icons.search: 'search',
    Icons.radio_rounded: 'radio',
    Icons.radio: 'radio',
    Icons.dns_rounded: 'server',
    Icons.dns_outlined: 'server',
    Icons.dns: 'server',
    Icons.phone_iphone_rounded: 'smartphone',
    Icons.smartphone: 'smartphone',
    Icons.password_rounded: 'key',
    Icons.key_rounded: 'key',
    Icons.schedule_rounded: 'clock',
    Icons.access_time_rounded: 'clock',
    Icons.download_rounded: 'download',
    Icons.download: 'download',
    Icons.cloud_outlined: 'cloud',
    Icons.cloud: 'cloud',
    Icons.lock_outline_rounded: 'lock',
    Icons.lock: 'lock',
    Icons.album_rounded: 'disc',
    Icons.high_quality_rounded: 'disc',
    Icons.auto_awesome_rounded: 'sparkles',
    Icons.signal_cellular_alt_rounded: 'signal',
    Icons.graphic_eq_rounded: 'signal',
    Icons.bluetooth: 'bluetooth',
    Icons.headphones_rounded: 'headphones',
    Icons.directions_car_rounded: 'car',
    Icons.tune_rounded: 'sliders',
    Icons.volume_up_rounded: 'volume',
    Icons.lyrics_rounded: 'captions',
    Icons.lyrics_outlined: 'captions',
    Icons.timer_outlined: 'timer',
    Icons.bedtime_rounded: 'bedtime',
    Icons.bedtime_outlined: 'bedtime',
    Icons.palette_outlined: 'palette',
    Icons.storage_rounded: 'hardDrive',
    Icons.description_outlined: 'fileText',
    Icons.speed_rounded: 'speed',
    Icons.info_outline_rounded: 'info',
    Icons.info_rounded: 'info',
    Icons.comment_outlined: 'message',
    Icons.message_outlined: 'message',
    Icons.playlist_add_rounded: 'playlistAdd',
    Icons.playlist_add: 'playlistAdd',
    Icons.share_outlined: 'share',
    Icons.share: 'share',
    Icons.translate_rounded: 'languages',
    Icons.record_voice_over_rounded: 'mic',
    Icons.mic_rounded: 'mic',
    Icons.text_decrease_rounded: 'textMinus',
    Icons.text_increase_rounded: 'textPlus',
    Icons.person_rounded: 'person',
    Icons.person_outline_rounded: 'person',
    Icons.folder_open_rounded: 'folder',
    Icons.folder_rounded: 'folder',
    Icons.delete_outline_rounded: 'trash',
    Icons.delete_rounded: 'trash',
    Icons.sort_rounded: 'sort',
    Icons.arrow_upward_rounded: 'arrowUp',
    Icons.wb_sunny_outlined: 'sun',
    Icons.dark_mode_outlined: 'moon',
    Icons.link_rounded: 'link',
  };
}

// ============================================================================
// 轻量 SVG 子集解析与绘制（支持 path / rect / circle / ellipse / g transform）
// ============================================================================

class _SvgNode {
  _SvgNode(this.tag, this.attrs, this.selfClosing);

  final String tag;
  final Map<String, String> attrs;
  final bool selfClosing;
  final List<_SvgNode> children = [];

  String? get transform => attrs['transform'];
  String? get fill => attrs['fill'];
  String? get stroke => attrs['stroke'];
  double get strokeWidth => _parseDouble(attrs['stroke-width'], 1);
  double get opacity => _parseDouble(attrs['opacity'], 1).clamp(0.0, 1.0);
  bool get isBlob => (attrs['class'] ?? '').contains('ud-blob');
  String? get pathData => attrs['d'];

  static double _parseDouble(String? raw, double fallback) {
    if (raw == null) return fallback;
    return double.tryParse(raw.trim()) ?? fallback;
  }
}

class _SvgNodeCache {
  static final Map<String, _SvgNode> _cache = {};

  static _SvgNode forName(String name) {
    return _cache.putIfAbsent(name, () => _parseTree(kUdIconSvgMap[name]!));
  }

  static final _tagRe = RegExp(r'<(\/?)([a-zA-Z]+)([^>]*?)(\/?)>');
  static final _attrRe = RegExp(r'([a-zA-Z-]+)="([^"]*)"');

  static _SvgNode _parseTree(String markup) {
    final root = _SvgNode('root', const {}, false);
    final stack = <_SvgNode>[root];
    for (final match in _tagRe.allMatches(markup)) {
      final closing = match.group(1) == '/';
      final tag = match.group(2)!;
      final attrsRaw = match.group(3) ?? '';
      final selfClosing = match.group(4) == '/';
      if (closing) {
        if (stack.length > 1) stack.removeLast();
        continue;
      }
      final attrs = <String, String>{};
      for (final m in _attrRe.allMatches(attrsRaw)) {
        attrs[m.group(1)!] = m.group(2)!;
      }
      final node = _SvgNode(tag, attrs, selfClosing);
      stack.last.children.add(node);
      if (tag == 'g' && !selfClosing) stack.add(node);
    }
    return root;
  }
}

class _UdSvgPainter extends CustomPainter {
  _UdSvgPainter({
    required this.root,
    required this.hideBlob,
    required this.vars,
  });

  final _SvgNode root;
  final bool hideBlob;
  final Map<String, Color> vars;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32.0, size.height / 32.0);
    for (final child in root.children) {
      _paintNode(canvas, child);
    }
    canvas.restore();
  }

  void _paintNode(Canvas canvas, _SvgNode node) {
    if (hideBlob && node.isBlob) return;
    final hasTransform = node.transform != null;
    if (hasTransform) {
      canvas.save();
      _applyTransform(canvas, node.transform!);
    }
    if (node.tag == 'g') {
      for (final child in node.children) {
        _paintNode(canvas, child);
      }
    } else {
      _drawShape(canvas, node);
    }
    if (hasTransform) canvas.restore();
  }

  void _applyTransform(Canvas canvas, String raw) {
    // 支持 rotate(angle cx cy) 与 scale(s)。
    final rotateRe = RegExp(r'rotate\(([^)]+)\)');
    final scaleRe = RegExp(r'scale\(([^)]+)\)');
    for (final m in rotateRe.allMatches(raw)) {
      final parts = m
          .group(1)!
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.parse)
          .toList();
      final angle = parts.first * math.pi / 180.0;
      final cx = parts.length > 1 ? parts[1] : 0.0;
      final cy = parts.length > 2 ? parts[2] : 0.0;
      canvas.translate(cx, cy);
      canvas.rotate(angle);
      canvas.translate(-cx, -cy);
    }
    for (final m in scaleRe.allMatches(raw)) {
      final parts = m
          .group(1)!
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.parse)
          .toList();
      if (parts.length >= 2) {
        canvas.scale(parts[0], parts[1]);
      } else {
        canvas.scale(parts.first, parts.first);
      }
    }
  }

  Paint? _fillPaint(_SvgNode node) {
    final color = _resolveColor(node.fill, node.opacity);
    if (color == null) return null;
    return Paint()
      ..style = PaintingStyle.fill
      ..color = color
      ..isAntiAlias = true;
  }

  Paint? _strokePaint(_SvgNode node) {
    final color = _resolveColor(node.stroke, node.opacity);
    if (color == null || node.strokeWidth <= 0) return null;
    return Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = node.strokeWidth
      ..strokeCap = node.attrs['stroke-linecap'] == 'round'
          ? StrokeCap.round
          : StrokeCap.butt
      ..strokeJoin = node.attrs['stroke-linejoin'] == 'round'
          ? StrokeJoin.round
          : StrokeJoin.miter
      ..isAntiAlias = true;
  }

  void _drawShape(Canvas canvas, _SvgNode node) {
    final fill = _fillPaint(node);
    final stroke = _strokePaint(node);
    final p = node.pathData != null
        ? _buildPath(node.pathData!)
        : _shapePath(node);
    if (p == null) return;
    if (fill != null) canvas.drawPath(p, fill);
    if (stroke != null) canvas.drawPath(p, stroke);
  }

  Path? _shapePath(_SvgNode node) {
    double n(String key, [double def = 0]) =>
        double.tryParse(node.attrs[key] ?? '') ?? def;
    final path = Path();
    switch (node.tag) {
      case 'rect':
        final x = n('x');
        final y = n('y');
        final w = n('width');
        final h = n('height');
        final rx = n('rx').clamp(0.0, math.min(w, h) / 2);
        path.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(rx),
          ),
        );
        return path;
      case 'circle':
        path.addOval(
          Rect.fromCircle(center: Offset(n('cx'), n('cy')), radius: n('r')),
        );
        return path;
      case 'ellipse':
        path.addOval(
          Rect.fromCenter(
            center: Offset(n('cx'), n('cy')),
            width: n('rx') * 2,
            height: n('ry') * 2,
          ),
        );
        return path;
      default:
        return null;
    }
  }

  Color? _resolveColor(String? raw, double opacity) {
    if (raw == null || raw.trim().isEmpty || raw.trim() == 'none') return null;
    var value = raw.trim();
    if (value.startsWith('var(')) {
      final inner = value.substring(4, value.lastIndexOf(')'));
      var depth = 0;
      var commaIndex = -1;
      for (var i = 0; i < inner.length; i++) {
        final ch = inner[i];
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (ch == ',' && depth == 0) {
          commaIndex = i;
          break;
        }
      }
      final name = (commaIndex >= 0 ? inner.substring(0, commaIndex) : inner)
          .trim();
      final fallback = commaIndex >= 0
          ? inner.substring(commaIndex + 1).trim()
          : null;
      final hit = vars[name];
      if (hit != null) {
        return opacity >= 1
            ? hit
            : hit.withValues(alpha: (hit.a * opacity).clamp(0.0, 1.0));
      }
      if (fallback != null && fallback.isNotEmpty) {
        return _resolveColor(fallback, opacity);
      }
      return vars['--ud-primary'];
    }

    Color? base;
    if (value.startsWith('#')) {
      final hex = value.substring(1);
      if (hex.length == 3) {
        final r = hex[0] * 2, g = hex[1] * 2, b = hex[2] * 2;
        base = Color(int.parse('ff$r$g$b', radix: 16));
      } else if (hex.length == 6 || hex.length == 8) {
        final argb = hex.length == 6 ? 'ff$hex' : hex;
        base = Color(int.parse(argb, radix: 16));
      }
    } else if (value.startsWith('rgba(') || value.startsWith('rgb(')) {
      final inner = value.substring(value.indexOf('(') + 1, value.length - 1);
      final parts = inner
          .split(',')
          .map((e) => double.parse(e.trim()))
          .toList();
      if (parts.length >= 3) {
        final a = parts.length >= 4
            ? (parts[3] <= 1.0 ? parts[3] * 255 : parts[3]).round()
            : 255;
        base = Color.fromARGB(
          a.clamp(0, 255),
          parts[0].round().clamp(0, 255),
          parts[1].round().clamp(0, 255),
          parts[2].round().clamp(0, 255),
        );
      }
    }
    if (base == null) return null;
    return opacity >= 1
        ? base
        : base.withValues(alpha: (base.a * opacity).clamp(0.0, 1.0));
  }

  @override
  bool shouldRepaint(covariant _UdSvgPainter oldDelegate) {
    return oldDelegate.root != root ||
        oldDelegate.hideBlob != hideBlob ||
        !_mapEquals(oldDelegate.vars, vars);
  }

  bool _mapEquals(Map<String, Color> a, Map<String, Color> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}

// ============================================================================
// SVG Path 解析（支持 M/L/H/V/C/S/Q/T/A/Z 绝对与相对指令）
// ============================================================================

final _pathTokenRe = RegExp(
  r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
);
final _parsedPathCache = <String, Path>{};

Path _buildPath(String d) {
  final cached = _parsedPathCache[d];
  if (cached != null) return cached;
  final tokens = _pathTokenRe.allMatches(d).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  String? cmd;
  var cx = 0.0, cy = 0.0, sx = 0.0, sy = 0.0;
  var lastCx = 0.0, lastCy = 0.0, lastQcx = 0.0, lastQcy = 0.0;
  var lastType = '';

  bool isLetter(String t) => t.length == 1 && RegExp(r'[A-Za-z]').hasMatch(t);

  double nextNum() {
    if (i >= tokens.length) return 0;
    return double.parse(tokens[i++]);
  }

  while (i < tokens.length) {
    if (isLetter(tokens[i])) {
      cmd = tokens[i++];
    } else if (cmd == null) {
      i++;
      continue;
    }
    final c = cmd;
    final upper = c.toUpperCase();
    final rel = c.toLowerCase() == c;

    switch (upper) {
      case 'M':
        var x = nextNum(), y = nextNum();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.moveTo(x, y);
        cx = sx = x;
        cy = sy = y;
        cmd = rel ? 'l' : 'L';
        lastType = 'M';
        break;
      case 'L':
        var x = nextNum(), y = nextNum();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.lineTo(x, y);
        cx = x;
        cy = y;
        lastType = 'L';
        break;
      case 'H':
        var x = nextNum();
        if (rel) x += cx;
        path.lineTo(x, cy);
        cx = x;
        lastType = 'H';
        break;
      case 'V':
        var y = nextNum();
        if (rel) y += cy;
        path.lineTo(cx, y);
        cy = y;
        lastType = 'V';
        break;
      case 'C':
        var x1 = nextNum(), y1 = nextNum();
        var x2 = nextNum(), y2 = nextNum();
        var x = nextNum(), y = nextNum();
        if (rel) {
          x1 += cx;
          y1 += cy;
          x2 += cx;
          y2 += cy;
          x += cx;
          y += cy;
        }
        path.cubicTo(x1, y1, x2, y2, x, y);
        lastCx = x2;
        lastCy = y2;
        cx = x;
        cy = y;
        lastType = 'C';
        break;
      case 'S':
        final reflect = lastType == 'C' || lastType == 'S';
        final x1 = reflect ? 2 * cx - lastCx : cx;
        final y1 = reflect ? 2 * cy - lastCy : cy;
        var x2 = nextNum(), y2 = nextNum();
        var x = nextNum(), y = nextNum();
        if (rel) {
          x2 += cx;
          y2 += cy;
          x += cx;
          y += cy;
        }
        path.cubicTo(x1, y1, x2, y2, x, y);
        lastCx = x2;
        lastCy = y2;
        cx = x;
        cy = y;
        lastType = 'S';
        break;
      case 'Q':
        var x1 = nextNum(), y1 = nextNum();
        var x = nextNum(), y = nextNum();
        if (rel) {
          x1 += cx;
          y1 += cy;
          x += cx;
          y += cy;
        }
        path.quadraticBezierTo(x1, y1, x, y);
        lastQcx = x1;
        lastQcy = y1;
        cx = x;
        cy = y;
        lastType = 'Q';
        break;
      case 'T':
        final reflect = lastType == 'Q' || lastType == 'T';
        final x1 = reflect ? 2 * cx - lastQcx : cx;
        final y1 = reflect ? 2 * cy - lastQcy : cy;
        var x = nextNum(), y = nextNum();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.quadraticBezierTo(x1, y1, x, y);
        lastQcx = x1;
        lastQcy = y1;
        cx = x;
        cy = y;
        lastType = 'T';
        break;
      case 'A':
        final rx = nextNum().abs(), ry = nextNum().abs();
        final rot = nextNum();
        final largeArc = nextNum() != 0;
        final sweep = nextNum() != 0;
        var x = nextNum(), y = nextNum();
        if (rel) {
          x += cx;
          y += cy;
        }
        if (rx > 0 && ry > 0) {
          path.arcToPoint(
            Offset(x, y),
            radius: Radius.elliptical(rx, ry),
            rotation: rot * math.pi / 180.0,
            largeArc: largeArc,
            clockwise: sweep,
          );
        } else {
          path.lineTo(x, y);
        }
        cx = x;
        cy = y;
        lastType = 'A';
        break;
      case 'Z':
        path.close();
        cx = sx;
        cy = sy;
        lastType = 'Z';
        break;
      default:
        i++;
    }
  }
  if (_parsedPathCache.length < 300) _parsedPathCache[d] = path;
  return path;
}
