import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'ud_icon.dart';

import '../design_tokens.dart';
import '../../models/app_version.dart';
import '../../services/app_update_service.dart';
import 'toast.dart';

bool _manualCheckInFlight = false;

/// 手动检查更新入口：只在用户点击「检查更新」时调用，带 loading 弹窗与结果反馈。
Future<void> checkAppUpdateManually({
  required BuildContext context,
  AppUpdateService? service,
}) async {
  if (_manualCheckInFlight) return;
  if (!AppUpdateService.isSupportedPlatform) {
    Toast.info('当前平台不支持应用内安装更新，请前往 GitHub 仓库下载');
    return;
  }

  _manualCheckInFlight = true;
  final effectiveService = service ?? AppUpdateService();
  var loadingDialogOpen = true;

  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('正在从 GitHub 检查更新…')),
          ],
        ),
      ),
    ).then((_) {
      loadingDialogOpen = false;
    }),
  );

  try {
    final result = await effectiveService.checkForUpdate();
    if (!context.mounted) return;
    if (loadingDialogOpen) {
      Navigator.of(context).pop();
      loadingDialogOpen = false;
    }

    switch (result.status) {
      case AppUpdateStatus.updateAvailable:
        final version = result.version;
        if (version == null) return;
        await showAppUpdateDialog(
          context: context,
          service: effectiveService,
          version: version,
          force: version.forceUpdate,
        );
      case AppUpdateStatus.upToDate:
        Toast.success('当前已是最新版本（v${result.currentVersionName}）');
      case AppUpdateStatus.noRelease:
        if (!context.mounted) return;
        await _showNoReleaseDialog(context, effectiveService);
    }
  } on AppUpdateException catch (error) {
    if (!context.mounted) return;
    if (loadingDialogOpen) {
      Navigator.of(context).pop();
      loadingDialogOpen = false;
    }
    Toast.error(error.message);
  } catch (error) {
    if (!context.mounted) return;
    if (loadingDialogOpen) {
      Navigator.of(context).pop();
      loadingDialogOpen = false;
    }
    Toast.error('检查更新失败：$error');
  } finally {
    _manualCheckInFlight = false;
  }
}

Future<void> _showNoReleaseDialog(
  BuildContext context,
  AppUpdateService service,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('暂未发布正式版安装包'),
      content: const Text(
        '仓库目前还没有 GitHub Release 正式版本，因此暂无应用内可下载的新版 APK。\n\n'
        '你可以前往 GitHub 仓库的 Releases 或 Actions 页面获取构建产物，或稍后再手动检查。',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('知道了'),
        ),
        FilledButton(
          onPressed: () async {
            try {
              await service.openReleasePage(
                '${AppUpdateService.repositoryUri}/releases',
              );
            } on AppUpdateException catch (e) {
              Toast.error(e.message);
            }
            if (dialogContext.mounted) Navigator.of(dialogContext).pop();
          },
          child: const Text('前往 GitHub'),
        ),
      ],
    ),
  );
}

/// 新版本更新弹窗：展示 Release 说明、应用内下载 APK 进度、安装与浏览器下载兜底。
Future<void> showAppUpdateDialog({
  required BuildContext context,
  required AppUpdateService service,
  required AppVersionInfo version,
  bool force = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !force,
    builder: (_) => _AppUpdateDialog(
      service: service,
      version: version,
      force: force,
    ),
  );
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({
    required this.service,
    required this.version,
    required this.force,
  });

  final AppUpdateService service;
  final AppVersionInfo version;
  final bool force;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  CancelToken? _cancelToken;
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  String? _downloadedPath;
  String? _errorText;
  String? _hintText;

  @override
  void dispose() {
    _cancelToken?.cancel('dialog_closed');
    super.dispose();
  }

  double? get _progressValue {
    if (_total <= 0) return null;
    return (_received / _total).clamp(0.0, 1.0);
  }

  Future<void> _startDownload() async {
    if (_downloading) return;
    final version = widget.version;
    if (!version.hasDirectApkDownload) {
      await _openInBrowser();
      return;
    }

    final cancelToken = CancelToken();
    setState(() {
      _cancelToken = cancelToken;
      _downloading = true;
      _received = 0;
      _total = version.assetSizeBytes ?? 0;
      _errorText = null;
      _hintText = null;
    });

    try {
      final file = await widget.service.downloadUpdatePackage(
        version,
        cancelToken: cancelToken,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadedPath = file.path;
        _hintText = '安装包已下载完成，点击「立即安装」进行覆盖安装。';
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (CancelToken.isCancel(e)) {
        setState(() {
          _downloading = false;
          _hintText = '已取消下载。';
        });
      } else {
        setState(() {
          _downloading = false;
          _errorText = '下载失败：${e.message ?? '网络异常'}';
        });
      }
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _errorText = '下载失败：$e';
      });
    }
  }

  Future<void> _installDownloaded() async {
    final path = _downloadedPath;
    if (path == null) return;
    setState(() {
      _errorText = null;
    });
    try {
      await widget.service.installApk(path);
      if (!mounted) return;
      setState(() {
        _hintText = '已打开系统安装界面，请按提示完成覆盖安装；若中断了安装，可再次点击「立即安装」。';
      });
    } on AppInstallPermissionException catch (e) {
      if (!mounted) return;
      setState(() {
        _hintText = '${e.message}\n请在系统设置里允许安装未知来源应用后返回本页，再点一次「立即安装」（不用重新下载）。';
      });
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.message;
      });
    }
  }

  Future<void> _openInBrowser() async {
    final target = widget.version.releasePageUrl.isNotEmpty
        ? widget.version.releasePageUrl
        : widget.version.apkDownloadUrl;
    try {
      await widget.service.openReleasePage(target);
    } on AppUpdateException catch (e) {
      if (mounted) Toast.error(e.message);
    }
  }

  String _statusText() {
    if (_downloadedPath != null && !_downloading) return '安装包已就绪';
    if (_total <= 0) return '正在下载安装包…';
    final percent = ((_received / _total) * 100).clamp(0, 100).toStringAsFixed(0);
    return '正在下载 $percent%（${_formatBytes(_received)} / ${_formatBytes(_total)}）';
  }

  static String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '$bytes B';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final version = widget.version;
    final canPop = !widget.force && !_downloading;

    return PopScope(
      canPop: canPop,
      child: AlertDialog(
        icon: const AppIcon(Icons.system_update_alt_rounded),
        title: Text(
          widget.force
              ? '发现重要更新 ${version.versionName}'
              : '发现新版本 ${version.versionName}',
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 380),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _MarkdownContent(
                  data: version.updateContent.trim().isEmpty
                      ? '暂无更新说明'
                      : version.updateContent,
                ),
                if (_downloading) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _progressValue),
                  const SizedBox(height: 8),
                  Text(
                    _statusText(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (_errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (_hintText != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _hintText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (_downloading)
            TextButton(
              onPressed: () {
                _cancelToken?.cancel('user_cancelled');
              },
              child: const Text('取消下载'),
            )
          else ...[
            TextButton(
              onPressed: _openInBrowser,
              child: const Text('浏览器下载'),
            ),
            if (!widget.force)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('以后再说'),
              ),
            if (_downloadedPath != null)
              FilledButton.icon(
                onPressed: _installDownloaded,
                icon: const AppIcon(Icons.install_mobile_rounded),
                label: const Text('立即安装'),
              )
            else
              FilledButton.icon(
                onPressed: _startDownload,
                icon: const AppIcon(Icons.download_rounded),
                label: Text(
                  _errorText != null
                      ? '重试'
                      : version.hasDirectApkDownload
                      ? '立即更新'
                      : '前往下载',
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MarkdownContent extends StatelessWidget {
  const _MarkdownContent({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final lines = data.replaceAll('\r\n', '\n').split('\n');
    final children = <Widget>[];
    var inCodeBlock = false;
    final codeLines = <String>[];

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      if (line.trimLeft().startsWith('```')) {
        if (inCodeBlock) {
          children.add(_CodeBlock(text: codeLines.join('\n')));
          codeLines.clear();
        }
        inCodeBlock = !inCodeBlock;
        continue;
      }

      if (inCodeBlock) {
        codeLines.add(line);
        continue;
      }

      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        children.add(const SizedBox(height: 8));
      } else if (trimmed.startsWith('#')) {
        children.add(_Heading(line: trimmed));
      } else if (RegExp(r'^[-*+]\s+').hasMatch(trimmed)) {
        children.add(_BulletLine(text: trimmed.substring(2).trim()));
      } else if (RegExp(r'^\d+\.\s+').hasMatch(trimmed)) {
        final text = trimmed.replaceFirst(RegExp(r'^\d+\.\s+'), '');
        children.add(_BulletLine(text: text, ordered: true));
      } else {
        children.add(_Paragraph(text: trimmed));
      }
    }

    if (codeLines.isNotEmpty) {
      children.add(_CodeBlock(text: codeLines.join('\n')));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    final level = RegExp(r'^#+').firstMatch(line)?.group(0)?.length ?? 1;
    final text = line.replaceFirst(RegExp(r'^#+\s*'), '');
    final fontSize = switch (level) {
      1 => 18.0,
      2 => 16.0,
      _ => 14.5,
    };

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 5),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: RichText(
        text: _inlineSpan(
          context,
          text,
          Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine({required this.text, this.ordered = false});

  final String text;
  final bool ordered;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Text(
              ordered ? '1.' : '•',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: RichText(
              text: _inlineSpan(
                context,
                text,
                Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontFamily: 'monospace',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

TextSpan _inlineSpan(BuildContext context, String text, TextStyle? baseStyle) {
  final colorScheme = Theme.of(context).colorScheme;
  final spans = <TextSpan>[];
  final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
  var cursor = 0;

  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start)));
    }

    final token = match.group(0) ?? '';
    if (token.startsWith('**')) {
      spans.add(
        TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      );
    } else {
      spans.add(
        TextSpan(
          text: token.substring(1, token.length - 1),
          style: TextStyle(
            color: colorScheme.primary,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    cursor = match.end;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor)));
  }

  return TextSpan(
    style: baseStyle?.copyWith(color: colorScheme.onSurface, height: 1.45),
    children: spans,
  );
}
