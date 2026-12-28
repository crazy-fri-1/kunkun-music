<p align="center">
  <img src="lib/assets/logo_app.png" alt="坤坤动听 Logo" width="112" height="112" />
</p>

<h1 align="center">坤坤动听</h1>

<p align="center">
  <strong>基于 Flutter 构建的 Android 第三方音乐客户端</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.47.2-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.11+-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Version-5.0.0-4CAF50" alt="Version" />
  <img src="https://img.shields.io/badge/Platform-Android%208.0%2B-3DDC84?logo=android&logoColor=white" alt="Android" />
</p>

---

## 📖 简介

坤坤动听是一个仅保留 **Android 端** 的音乐播放器（保留 `web/` 供浏览器调试预览），数据来自第三方音乐 API，支持音乐搜索与推荐、在线播放、多音质、歌词、歌单管理、跨平台歌单导入、下载与本地音乐、云盘等功能。

> 该项目通过第三方 API 获取音乐数据，仅供学习交流使用，请勿用于商业用途。

## ✨ 功能概览

### 🔐 登录与账号
- **酷狗账号登录**：手机号 + 短信验证码（11 位手机号校验、60 秒倒计时、验证码会话复用），支持同手机号多账号选择。
- **扫码登录**：酷狗音乐 App 扫码登录，支持二维码过期刷新、扫码状态提示与失败重试。
- **API 服务器地址**：登录页与设置页均可修改自定义 API Base URL，支持恢复默认并立即生效。
- **错误排查**：登录失败弹窗可一键复制完整错误信息。

### 🏠 首页（底部中央导航）
- 顶部 Logo 与 **排行榜 / 电台 / 搜索** 快捷入口。
- **红心 Radio**：随机封面横滑轮播 + Radio 播放卡；**潮流尝鲜**：每日精选前 3 首（支持收藏红心、播放全部、查看全部）。
- **新碟推荐横幅**、**推荐歌单**（默认展示部分，支持「展开全部 / 收起」）、**新歌速递**、**新碟上架**、**推荐歌曲**。
- 滚动后显示「回到顶部」悬浮按钮。

### 📚 我的（底部右侧导航）
- **个人信息**：黑胶外圈头像（内置 **12 张默认头像池**，每次冷启动随机一张、单次运行内保持不变）、昵称、VIP 胶囊（点击进 VIP 页查看状态与每日福利）、右侧一键同步个人信息。
- **快捷入口**：收藏、最近（播放历史）、本地音乐、已下载（Web 预览端自动隐藏本地与已下载）。
- **四个折叠分组**：我创建的歌单、我收藏的歌单、收藏的专辑、我的云盘。
  - 支持新建歌单、按默认/名称/歌曲数排序、长按或进入多选批量删除（「我喜欢」锁定保护不可删）。
  - 支持粘贴 **QQ 音乐 / 网易云音乐歌单链接** 解析并导入自建歌单（显示新增、重复、未匹配明细）。

### 🎵 播放与歌词
- **底部 Dock**：首页 / 我的 切换 + 中央黑胶圆盘（带实时播放进度环），点击展开全屏播放页。
- **全屏播放页**：封面页与歌词页左右滑动切换；顶部可收藏歌曲、打开完整更多菜单；底部五键播控（播放模式按「歌单循环 → 随机播放 → 单曲循环」切换）。
- **音质与音效**：标准 / 高品质 / 无损多音质切换与智能降级、倍速播放（0.5x~3.0x）、均衡器预设音效、音量均衡、多高潮试听、睡眠定时（按时间或听完当前曲）。
- **歌词能力**：逐字高亮、翻译与罗马音切换、字号缩放、歌词延迟偏移、歌词内点击跳转、Android 悬浮窗**桌面歌词**（含样式设置）与**车载蓝牙歌词**（同步到蓝牙标题）。

### 🎨 设置与个性化（22 项）
- **分组管理**：账号（VIP / 退出登录）、播放（音质、智能音质、移动网络省流、蓝牙音质限制、启动与自动播放、车载蓝牙歌词、音效、音量均衡、保持屏幕常亮、增加听歌时长、与其他应用同时播放）、歌词（桌面歌词、歌词设置、歌词延迟等）、外观（主题、字体与特效，含 Material You 动态取色与横屏车机布局）、存储与高级（缓存上限与清理、下载目录与文件名格式、API 地址、运行日志、恢复上次播放列表）。

### 📥 下载、缓存与统计
- **下载管理**：并发下载、断点续传、文件校验与进度追踪，可选同时保存 LRC 歌词。
- **缓存策略**：接口数据 SWR（先显示缓存后台刷新）+ 播放缓存 LRU（默认上限 300MB，可调至无限制），支持分类查看与清理。
- **播放统计**：最近播放历史（500 首）、累计播放次数与时长、Top 10 歌手与歌曲榜单。

## 🛠️ 技术栈

| 类别 | 技术 |
|---|---|
| 框架 / 语言 | Flutter 3.47.2 · Dart ^3.11.5 |
| 音频播放 | `just_audio` + `audio_service` + `audio_session` |
| 网络与下载 | `http`（API）+ `dio`（下载） |
| 歌词解析 | `flutter_lyric` + 自研 KRC/逐字解析与缓存 |
| 本地存储 | `shared_preferences` + 文件缓存 |
| 状态管理 | `ChangeNotifier` + `AnimatedBuilder`（原生手动 DI） |
| 图标与字体 | Material Icons + `lucide_icons_flutter`；HarmonyOS Sans SC |

## 🚀 快速开始

### 环境要求
- Flutter **3.47.2**（与 CI 一致），Dart SDK `^3.11.5`
- JDK **17**、Android SDK（`minSdk 26` / Android 8.0+，`targetSdk` 跟随 Flutter）
- Git LFS（仓库部分 PNG 与 `.metadata` 使用 LFS 跟踪）

### 运行与构建
```bash
git clone https://github.com/crazy-fri-1/kunkun-music.git
cd kunkun-music
git lfs pull

flutter pub get --enforce-lockfile

# Android 运行 / 打包 Release APK
flutter run -d android
flutter build apk --release

# Web 调试预览（可选）
flutter run -d chrome
```

### 编译环境变量
| 变量 | 说明 | 默认值 |
|---|---|---|
| `KA_MUSIC_API_BASE_URL` | 默认 API 地址 | `https://music.api.hoilai.cn` |
| `KA_MUSIC_DEBUG_LYRICS` | 启用歌词调试日志 | `true` |

```bash
flutter run --dart-define=KA_MUSIC_API_BASE_URL=https://your-api.com
```

### 本地质量检查
```bash
# 依赖一致性 + flutter analyze + 全量测试
bash tool/check.sh

# 追加 Release APK 构建与验签/包名核对
bash tool/check.sh --apk
```

## ⚙️ CI 与发布说明

仓库 GitHub Actions 位于 `.github/workflows/flutter-ci.yml`（Analyze + 测试 + 构建 Release APK）：

- **推送到 `main` 分支**（或发起 PR、Actions 页手动触发）：自动执行检查、构建并验签 APK，产物上传到该次 workflow 运行详情页的 **Artifacts**（`kgka-music-release-apk`，保留 30 天）。普通分支推送**不会**出现在仓库右侧「发布 / Releases」里。
- **推送 `v*` 标签**（例如 `git tag v5.0.0 && git push origin v5.0.0`）：构建并自动创建 **GitHub Release**，把 APK 作为附件发布。
- **正式签名**：在仓库 Secrets 配置 `ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`（可选 `ANDROID_KEYSTORE_BASE64`）；未配置时自动回退使用缓存的稳定 debug 签名证书，保证后续构建可覆盖安装。

## 📁 项目结构

```
lib/
├── main.dart                 # 应用入口与全局装配
├── assets/                   # Logo、默认头像池（default_avatars/）、字体
├── config/                   # 全局配置与 API 地址（app_config.dart）
├── core/                     # HTTP 客户端、Session 与网络重试
├── controllers/              # Auth / Player / Download / LocalMusic / Theme（ChangeNotifier）
├── models/                   # 音乐领域模型、版本更新模型
├── services/                 # API 封装、缓存、下载、播放服务、歌词、更新与日志等
└── ui/
    ├── pages/                # 首页、我的、播放页、登录页、设置页、搜索、歌单详情、云盘等
    ├── widgets/              # 底栏 Dock、歌词视图、设置项组件等
    └── app_theme.dart        # Material You 主题定义
```

## 📄 许可证与声明

- 本项目仅供学习交流使用，请勿用于商业用途；音乐数据与版权归原平台及权利人所有。
- 界面字体使用 [HarmonyOS Sans SC](https://developer.harmonyos.com/cn/design/resource/)，版权归华为终端有限公司所有，依据 HarmonyOS Sans Fonts License Agreement 授权使用；许可文本见 `lib/assets/fonts/LICENSE_HarmonyOS_Sans.txt`。
