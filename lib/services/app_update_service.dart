import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../models/app_version.dart';

enum AppUpdateStatus { updateAvailable, upToDate, noRelease }

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.status,
    this.version,
    required this.currentVersionName,
  });

  final AppUpdateStatus status;
  final AppVersionInfo? version;
  final String currentVersionName;
}

class AppUpdateException implements Exception {
  AppUpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 尚未授予「安装未知来源应用」权限，需要去系统设置授权后重试。
class AppInstallPermissionException extends AppUpdateException {
  AppInstallPermissionException(super.message);
}

/// 坤坤动听应用内更新服务（仅手动触发，不做任何自动轮询或启动自检）。
///
/// 版本来源：GitHub 仓库 `crazy-fri-1/kunkun-music` 的最新正式 Release。
/// 下载安装：下载 APK 附件到应用私有缓存目录并校验大小/SHA-256，随后通过
/// 原生 MethodChannel + FileProvider 调起系统安装器；浏览器下载作为兜底。
class AppUpdateService {
  AppUpdateService({
    http.Client? httpClient,
    Dio? dio,
    MethodChannel? channel,
    Future<Directory> Function()? cacheDirectoryProvider,
  }) :        _externalHttpClient = httpClient,
       _ownedHttpClient = httpClient ?? http.Client(),
       _dio = dio ?? Dio(
         BaseOptions(
           connectTimeout: const Duration(seconds: 15),
           receiveTimeout: const Duration(seconds: 30),
           followRedirects: true,
           maxRedirects: 5,
         ),
       ),
       _channel = channel ?? const MethodChannel(channelName),
       _cacheDirectoryProvider =
           cacheDirectoryProvider ?? getApplicationCacheDirectory;

  static const channelName = 'kgka_music_hl/app_update';
  static const repositoryOwner = 'crazy-fri-1';
  static const repositoryName = 'kunkun-music';
  static final repositoryUri = Uri.parse(
    'https://github.com/$repositoryOwner/$repositoryName',
  );
  static final latestReleaseApiUri = Uri.parse(
    'https://api.github.com/repos/$repositoryOwner/$repositoryName/releases/latest',
  );

  bool get _ownsHttpClient => _externalHttpClient == null;

  http.Client get _httpClient => _externalHttpClient ?? _ownedHttpClient;

  final http.Client? _externalHttpClient;
  late final http.Client _ownedHttpClient;
  final Dio _dio;

  void dispose() {
    if (_ownsHttpClient) _httpClient.close();
  }
  final MethodChannel _channel;
  final Future<Directory> Function() _cacheDirectoryProvider;

  static bool get isSupportedPlatform {
    return defaultTargetPlatform == TargetPlatform.android;
  }

  /// 优先取系统 PackageManager 中真实已安装的 versionName（与 pubspec version 同步），
  /// 取不到时回退到 AppConfig.appVersion。
  Future<String> currentVersionName() async {
    try {
      final value = await _channel
          .invokeMethod<String>('getInstalledVersionName')
          .timeout(const Duration(seconds: 2));
      if (value != null && value.trim().isNotEmpty) return value.trim();
    } catch (_) {}
    return AppConfig.appVersion;
  }

  /// 手动检查 GitHub 最新正式 Release；只有用户点击入口时才会被调用。
  Future<AppUpdateCheckResult> checkForUpdate() async {
    if (!isSupportedPlatform) {
      throw AppUpdateException('当前平台暂不支持应用内安装更新，请前往 GitHub 仓库获取安装包');
    }

    http.Response response;
    try {
      response = await _httpClient
          .get(
            latestReleaseApiUri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
              'User-Agent': 'kunkun-music-updater',
            },
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw AppUpdateException('连接 GitHub 超时，请检查网络后重试');
    } catch (error) {
      throw AppUpdateException('网络请求失败：$error');
    }

    if (response.statusCode == 404) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.noRelease,
        currentVersionName: await currentVersionName(),
      );
    }
    if (response.statusCode == 403 || response.statusCode == 429) {
      throw AppUpdateException('GitHub 接口访问频率受限，请稍后再试或使用浏览器前往仓库下载');
    }
    if (response.statusCode != 200) {
      throw AppUpdateException('检查更新失败（HTTP ${response.statusCode}）');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw AppUpdateException('更新接口返回数据无法解析');
    }
    if (decoded is! Map<String, dynamic>) {
      throw AppUpdateException('更新接口返回数据格式异常');
    }

    final info = AppVersionInfo.fromGitHubRelease(decoded);
    if (info.versionName.isEmpty) {
      throw AppUpdateException('最新 Release 缺少有效的版本标签（tag）');
    }
    final currentVersion = await currentVersionName();
    if (compareAppVersions(info.versionName, currentVersion) <= 0) {
      return AppUpdateCheckResult(
        status: AppUpdateStatus.upToDate,
        version: info,
        currentVersionName: currentVersion,
      );
    }
    return AppUpdateCheckResult(
      status: AppUpdateStatus.updateAvailable,
      version: info,
      currentVersionName: currentVersion,
    );
  }

  /// 下载 APK 到应用缓存目录（带进度回调与取消支持）。
  ///
  /// 若已有下载完成且大小/SHA-256 匹配的本地文件，直接复用而不重复下载。
  Future<File> downloadUpdatePackage(
    AppVersionInfo version, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    if (!version.hasDirectApkDownload) {
      throw AppUpdateException('该 Release 未附带 APK 安装包，请使用浏览器前往 GitHub 下载');
    }
    final dir = await _cacheDirectoryProvider();
    final updateDir = Directory('${dir.path}/updates');
    if (!updateDir.existsSync()) {
      await updateDir.create(recursive: true);
    }

    final fileName = _safeApkFileName(version);
    final target = File('${updateDir.path}/$fileName');
    final expectedSize = version.assetSizeBytes;

    if (target.existsSync() && await _isExistingFileValid(target, expectedSize, version.sha256)) {
      return target;
    }

    final part = File('${target.path}.part');
    if (part.existsSync()) await part.delete();

    try {
      await _dio.download(
        version.apkDownloadUrl,
        part.path,
        deleteOnError: true,
        cancelToken: cancelToken,
        options: Options(headers: const {'User-Agent': 'kunkun-music-updater'}),
        onReceiveProgress: (received, total) {
          final effectiveTotal = total > 0 ? total : (expectedSize ?? 0);
          onProgress?.call(received, effectiveTotal);
        },
      );

      if (!part.existsSync()) {
        throw AppUpdateException('下载未完成，未生成安装包文件');
      }
      if (expectedSize != null && expectedSize > 0) {
        final actual = await part.length();
        if (actual != expectedSize) {
          await part.delete();
          throw AppUpdateException('安装包大小不完整（$actual / $expectedSize 字节），请重试');
        }
      }
      final expectedHash = version.sha256;
      if (expectedHash != null && expectedHash.isNotEmpty) {
        final actualHash = await _sha256Hex(part);
        if (actualHash != expectedHash.toLowerCase()) {
          await part.delete();
          throw AppUpdateException('安装包校验失败（SHA-256 不一致），请重试或使用浏览器下载');
        }
      }

      if (target.existsSync()) await target.delete();
      return await part.rename(target.path);
    } on DioException catch (e) {
      if (part.existsSync()) {
        try {
          await part.delete();
        } catch (_) {}
      }
      if (CancelToken.isCancel(e)) rethrow;
      throw AppUpdateException('下载安装包失败：${e.message ?? '网络异常'}');
    }
  }

  /// 调起系统安装器安装已下载完成的 APK。
  ///
  /// 若 Android 8+ 尚未授予「安装未知来源应用」权限，原生侧会跳转系统授权页，
  /// 这里抛出 [AppInstallPermissionException] 提示用户授权后回来再点安装。
  Future<void> installApk(String filePath) async {
    try {
      await _channel.invokeMethod<void>('installApk', {'path': filePath});
    } on PlatformException catch (e) {
      if (e.code == 'INSTALL_PERMISSION_REQUIRED') {
        throw AppInstallPermissionException(
          e.message ?? '请允许安装未知来源应用后返回重试',
        );
      }
      if (e.code == 'FILE_NOT_FOUND') {
        throw AppUpdateException('安装包文件已不存在，请重新下载');
      }
      throw AppUpdateException(e.message ?? '无法打开系统安装器（${e.code}）');
    } on MissingPluginException {
      throw AppUpdateException('当前环境不支持调用系统安装器');
    }
  }

  /// 主动打开本应用的「安装未知来源应用」系统授权设置页。
  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<void>('openInstallPermissionSettings');
    } catch (_) {
      throw AppUpdateException('无法打开安装权限设置页，请在系统设置中手动允许');
    }
  }

  Future<void> openReleasePage([String? url]) async {
    final target = (url == null || url.trim().isEmpty)
        ? repositoryUri
        : Uri.tryParse(url);
    if (target == null) {
      throw AppUpdateException('Release 链接无效');
    }
    final opened = await launchUrl(target, mode: LaunchMode.externalApplication);
    if (!opened) {
      throw AppUpdateException('无法打开浏览器，请手动访问 github.com/$repositoryOwner/$repositoryName');
    }
  }

  static String _safeApkFileName(AppVersionInfo version) {
    final raw = (version.assetName ?? '').trim();
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleaned.toLowerCase().endsWith('.apk') && cleaned.isNotEmpty) {
      return cleaned;
    }
    return 'kunkun-music-${version.versionName}.apk';
  }

  static Future<bool> _isExistingFileValid(
    File file,
    int? expectedSize,
    String? expectedHash,
  ) async {
    try {
      if (expectedSize != null && expectedSize > 0) {
        if (await file.length() != expectedSize) return false;
      }
      if (expectedHash != null && expectedHash.isNotEmpty) {
        if (await _sha256Hex(file) != expectedHash.toLowerCase()) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<String> _sha256Hex(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toLowerCase();
  }
}
