import '../config/app_config.dart';
import 'music_models.dart';

enum AppUpdatePlatform {
  android('android'),
  ios('ios'),
  hm('hm');

  const AppUpdatePlatform(this.apiValue);

  final String apiValue;
}

class AppVersionInfo {
  const AppVersionInfo({
    required this.platform,
    required this.versionName,
    required this.versionCode,
    required this.updateContent,
    required this.downloadUrl,
    required this.forceUpdate,
    this.releaseDate,
    this.tagName = '',
    this.releasePageUrl = '',
    this.apkDownloadUrl = '',
    this.assetName,
    this.assetSizeBytes,
    this.sha256,
  });

  final String platform;
  final String versionName;
  final int versionCode;
  final String updateContent;
  final String downloadUrl;
  final bool forceUpdate;
  final DateTime? releaseDate;

  /// GitHub Release 标签名（如 `v5.0.1`）。
  final String tagName;

  /// GitHub Release 网页地址，用于「浏览器打开」兜底。
  final String releasePageUrl;

  /// GitHub Release 中 APK 附件的直链地址；为空表示该 Release 未附带 APK。
  final String apkDownloadUrl;

  final String? assetName;
  final int? assetSizeBytes;
  final String? sha256;

  bool get hasDownloadUrl => downloadUrl.trim().isNotEmpty;

  /// 是否拿到了可直接下载安装的 APK 附件地址。
  bool get hasDirectApkDownload => apkDownloadUrl.trim().isNotEmpty;

  bool get isNewerThanCurrent {
    if (versionName.trim().isNotEmpty) {
      return compareAppVersions(versionName, AppConfig.appVersion) > 0;
    }
    final currentCode = normalizedVersionCode(AppConfig.appVersionCode);
    return versionCode > currentCode;
  }

  factory AppVersionInfo.fromJson(Map<String, dynamic> json) {
    return AppVersionInfo(
      platform: asString(json['platform']) ?? '',
      versionName: asString(json['versionName']) ?? '',
      versionCode: normalizedVersionCode(json['versionCode']),
      updateContent: asString(json['updateContent']) ?? '',
      downloadUrl: asString(json['downloadUrl']) ?? '',
      forceUpdate: _asBool(json['forceUpdate']),
      releaseDate: DateTime.tryParse(asString(json['releaseDate']) ?? ''),
    );
  }

  /// 从 GitHub Releases API 的单个 release JSON 构建版本信息。
  factory AppVersionInfo.fromGitHubRelease(Map<String, dynamic> json) {
    final tagName = (asString(json['tag_name']) ?? '').trim();
    final rawBody = asString(json['body']) ?? '';
    final forceUpdate = RegExp(
      r'<!--\s*force[-_]update\s*-->',
      caseSensitive: false,
    ).hasMatch(rawBody);
    final notes = rawBody.replaceAll(
      RegExp(r'<!--\s*force[-_]update\s*-->', caseSensitive: false),
      '',
    ).trim();

    final releasePageUrl = asString(json['html_url']) ?? '';
    String apkDownloadUrl = '';
    String? assetName;
    int? assetSizeBytes;
    String? sha256;

    final rawAssets = json['assets'];
    if (rawAssets is List) {
      final apkAssets = rawAssets
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .where((asset) {
            final name = asString(asset['name']) ?? '';
            return name.toLowerCase().endsWith('.apk');
          })
          .toList();
      if (apkAssets.isNotEmpty) {
        apkAssets.sort((a, b) {
          final an = (asString(a['name']) ?? '').toLowerCase();
          final bn = (asString(b['name']) ?? '').toLowerCase();
          final ar = an.contains('release') ? 0 : 1;
          final br = bn.contains('release') ? 0 : 1;
          return ar.compareTo(br);
        });
        final picked = apkAssets.first;
        assetName = asString(picked['name']);
        apkDownloadUrl = asString(picked['browser_download_url']) ?? '';
        final size = picked['size'];
        if (size is num) assetSizeBytes = size.toInt();
        final digest = asString(picked['digest']) ?? '';
        final match = RegExp(
          r'^sha256:([0-9a-fA-F]{64})$',
        ).firstMatch(digest.trim());
        if (match != null) sha256 = match.group(1)!.toLowerCase();
      }
    }

    return AppVersionInfo(
      platform: AppUpdatePlatform.android.apiValue,
      versionName: normalizeAppVersionName(tagName),
      versionCode: 0,
      updateContent: notes,
      downloadUrl: apkDownloadUrl.isNotEmpty ? apkDownloadUrl : releasePageUrl,
      forceUpdate: forceUpdate,
      releaseDate: DateTime.tryParse(asString(json['published_at']) ?? ''),
      tagName: tagName,
      releasePageUrl: releasePageUrl,
      apkDownloadUrl: apkDownloadUrl,
      assetName: assetName,
      assetSizeBytes: assetSizeBytes,
      sha256: sha256,
    );
  }
}

/// 去掉标签前缀 `v`/`V` 与 build 元数据（`+xxx`），得到用于展示的纯版本名。
String normalizeAppVersionName(String raw) {
  var text = raw.trim();
  if (RegExp(r'^[vV]\d').hasMatch(text)) {
    text = text.substring(1);
  }
  final plusIndex = text.indexOf('+');
  if (plusIndex >= 0) text = text.substring(0, plusIndex);
  return text;
}

/// 语义化版本比较：a > b 返回正数，相等返回 0，a < b 返回负数。
/// 支持 `5.0.0`、`v5.0.1`、`5.1` 与预发布后缀（无后缀正式版高于带后缀预发布版）。
int compareAppVersions(String a, String b) {
  final pa = _parseVersionParts(a);
  final pb = _parseVersionParts(b);
  final length = pa.numbers.length > pb.numbers.length
      ? pa.numbers.length
      : pb.numbers.length;
  for (var i = 0; i < length; i++) {
    final va = i < pa.numbers.length ? pa.numbers[i] : 0;
    final vb = i < pb.numbers.length ? pb.numbers[i] : 0;
    if (va != vb) return va.compareTo(vb);
  }
  if (pa.isPrerelease && !pb.isPrerelease) return -1;
  if (!pa.isPrerelease && pb.isPrerelease) return 1;
  return 0;
}

({List<int> numbers, bool isPrerelease}) _parseVersionParts(String raw) {
  var text = normalizeAppVersionName(raw).trim();
  final dashIndex = text.indexOf('-');
  final isPrerelease = dashIndex >= 0;
  if (dashIndex >= 0) text = text.substring(0, dashIndex);
  final numbers = text
      .split('.')
      .map((seg) => int.tryParse(seg.trim()) ?? 0)
      .toList();
  return (numbers: numbers, isPrerelease: isPrerelease);
}

int normalizedVersionCode(Object? value) {
  if (value == null) {
    return 0;
  }
  if (value is int) {
    return value < 0 ? 0 : value;
  }

  final digits = value.toString().replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) {
    return 0;
  }
  return int.tryParse(digits) ?? 0;
}

bool _asBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value == 1;
  }

  final text = value?.toString().trim().toLowerCase();
  return text == 'true' || text == '1';
}
