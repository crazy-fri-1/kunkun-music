import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/netease_daily_service.dart';
import 'toast.dart';

/// 网易云日推 Cookie 配置弹窗。
///
/// 设置页与首页「日推」入口共用：支持手机网易云 App 扫码登录自动写入 Cookie，
/// 也保留手动粘贴 MUSIC_U 的方式。Cookie 仅存本机，验证通过才保存。
Future<void> showNeteaseCookieDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const NeteaseCookieDialog(),
  );
}

class NeteaseCookieDialog extends StatefulWidget {
  const NeteaseCookieDialog({super.key});

  @override
  State<NeteaseCookieDialog> createState() => _NeteaseCookieDialogState();
}

class _NeteaseCookieDialogState extends State<NeteaseCookieDialog> {
  Timer? _pollTimer;
  bool _checking = false;
  String? _qrKey;
  Uint8List? _qrImage;
  String _qrStatus = 'loading'; // loading / ready / expired / error
  String _qrMessage = '';

  @override
  void initState() {
    super.initState();
    _startQr();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startQr() async {
    _pollTimer?.cancel();
    _qrKey = null;
    setState(() {
      _qrStatus = 'loading';
      _qrImage = null;
      _qrMessage = '';
    });
    final service = NeteaseDailyService.instance;
    try {
      final key = await service.requestQrKey();
      if (!mounted) return;
      final qrimg = await service.requestQrImage(key);
      if (!mounted) return;
      final raw = qrimg.contains(',') ? qrimg.split(',').last : qrimg;
      _qrKey = key;
      setState(() {
        _qrImage = base64Decode(raw);
        _qrStatus = 'ready';
      });
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _checkQr(),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _qrStatus = 'error';
        _qrMessage = e is NeteaseDailyException
            ? e.message
            : '二维码加载失败，请检查网络后重试';
      });
    }
  }

  Future<void> _checkQr() async {
    final key = _qrKey;
    if (_checking || key == null || !mounted) return;
    _checking = true;
    final service = NeteaseDailyService.instance;
    try {
      final result = await service.checkQr(key);
      if (!mounted) return;
      if (result.code == 803) {
        _pollTimer?.cancel();
        final cookie = NeteaseDailyService.extractMusicU(result.cookie ?? '');
        if (!cookie.contains('MUSIC_U=')) {
          setState(() {
            _qrStatus = 'error';
            _qrMessage = '未取到登录凭据，请改用「手动粘贴」';
          });
          return;
        }
        try {
          await service.fetchDailySongs(cookieOverride: cookie);
          await service.saveCookie(cookie);
          if (!mounted) return;
          Navigator.of(context).pop();
          Toast.show('扫码登录成功，已保存网易云 Cookie');
        } on NeteaseDailyException catch (e) {
          if (!mounted) return;
          setState(() {
            _qrStatus = 'error';
            _qrMessage = e.message;
          });
        } catch (_) {
          if (!mounted) return;
          setState(() {
            _qrStatus = 'error';
            _qrMessage = '验证失败，请检查网络后重试';
          });
        }
        return;
      }
      if (result.code == 800) {
        _pollTimer?.cancel();
        setState(() {
          _qrStatus = 'expired';
          _qrMessage = '二维码已过期，点「刷新二维码」重试';
        });
        return;
      }
      setState(() {
        _qrMessage = result.code == 802
            ? '已扫码，请在手机网易云 App 中点「授权登录」'
            : '';
      });
    } catch (_) {
      // 单次网络抖动不打断轮询，等下一次继续检查。
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 2,
      child: AlertDialog(
        title: const Text('网易云日推登录'),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '日推是网易云免费功能，登录凭据仅保存在本机，不会上传，也不涉及会员歌曲解锁。',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TabBar(
                labelColor: colorScheme.primary,
                unselectedLabelColor: colorScheme.onSurfaceVariant,
                indicatorColor: colorScheme.primary,
                tabs: const [
                  Tab(text: '手机扫码'),
                  Tab(text: '手动粘贴'),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 266,
                child: TabBarView(
                  children: [
                    _buildQrTab(context),
                    _ManualCookieForm(
                      onSaved: () {
                        if (mounted) Navigator.of(context).pop();
                        Toast.show('网易云 Cookie 已保存，首页可打开日推');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildQrTab(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 172,
          height: 172,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: _qrImage != null
              ? Image.memory(
                  _qrImage!,
                  width: 164,
                  height: 164,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.qr_code_2_rounded,
                    size: 120,
                    color: colorScheme.onSurfaceVariant,
                  ),
                )
              : _qrStatus == 'loading'
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Icon(
                      Icons.qr_code_2_rounded,
                      size: 120,
                      color: colorScheme.onSurfaceVariant,
                    ),
        ),
        const SizedBox(height: 8),
        Text(
          _qrMessage.isNotEmpty
              ? _qrMessage
              : '用手机网易云 App「扫一扫」扫描，然后在手机上点「授权登录」',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _qrStatus == 'error'
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        TextButton.icon(
          onPressed: _startQr,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(
            _qrStatus == 'expired' ? '刷新二维码' : '重新生成二维码',
          ),
        ),
      ],
    );
  }
}

class _ManualCookieForm extends StatefulWidget {
  const _ManualCookieForm({required this.onSaved});

  final VoidCallback onSaved;

  @override
  State<_ManualCookieForm> createState() => _ManualCookieFormState();
}

class _ManualCookieFormState extends State<_ManualCookieForm> {
  late final TextEditingController _controller;
  bool _obscure = true;
  bool _busy = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: NeteaseDailyService.instance.cookie ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _errorText = '请输入 Cookie');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final service = NeteaseDailyService.instance;
    try {
      await service.fetchDailySongs(cookieOverride: raw);
      await service.saveCookie(raw);
      if (!mounted) return;
      widget.onSaved();
    } on NeteaseDailyException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorText = '验证失败，请检查网络后重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final service = NeteaseDailyService.instance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '在浏览器登录 music.163.com 后，从开发者工具 Network 任一请求的 Request Headers 中复制 Cookie（通常只需 MUSIC_U 那一项）。',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          obscureText: _obscure,
          maxLines: _obscure ? 1 : 3,
          minLines: 1,
          onChanged: (_) {
            if (_errorText != null) {
              setState(() => _errorText = null);
            }
          },
          decoration: InputDecoration(
            labelText: 'Cookie',
            hintText: 'MUSIC_U=...',
            errorText: _errorText,
            suffixIcon: IconButton(
              tooltip: _obscure ? '显示' : '隐藏',
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (service.hasCookie)
              TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        await service.clearCookie();
                        if (mounted) {
                          _controller.clear();
                          Toast.show('已清除网易云 Cookie');
                        }
                      },
                child: Text(
                  '清除',
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
            const Spacer(),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('验证并保存'),
            ),
          ],
        ),
      ],
    );
  }
}
