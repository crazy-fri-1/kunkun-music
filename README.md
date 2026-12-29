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

坤坤动听是一个仅支持 **Android 端** 的音乐播放器，数据来自第三方音乐 API，支持音乐搜索与推荐、在线播放、多音质、歌词、歌单管理、跨平台歌单导入、下载与本地音乐、云盘等功能。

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
- **快捷入口**：收藏、最近（播放历史）、本地音乐、已下载。
- **四个折叠分组**：我创建的歌单、我收藏的歌单、收藏的专辑、我的云盘。
  - 支持新建歌单、按默认/名称/歌曲数排序、长按或进入多选批量删除（「我喜欢」锁定保护不可删）。
  - 支持粘贴 **QQ 音乐 / 网易云音乐歌单链接** 解析并导入自建歌单（显示新增、重复、未匹配明细）。

### 🎵 播放与歌词
- **底部 Dock**：首页 / 我的 切换 + 中央黑胶圆盘（带实时播放进度环），点击展开全屏播放页。
- **全屏播放页**：封面页与歌词页左右滑动切换；顶部可收藏歌曲、打开完整更多菜单；底部五键播控（播放模式按「歌单循环 → 随机播放 → 单曲循环」切换）。
- **音质与音效**：标准 / 高品质 / 无损多音质切换与智能降级、倍速播放（0.5x~3.0x）、均衡器预设音效、音量均衡、多高潮试听、睡眠定时（按时间或听完当前曲）。
- **歌词能力**：逐字高亮、翻译与罗马音切换、字号缩放、歌词延迟偏移、歌词内点击跳转、Android 悬浮窗**桌面歌词**（含样式设置）与**车载蓝牙歌词**（同步到蓝牙标题）。

### 🎨 设置与个性化
- **分组管理**：账号（VIP / 退出登录）、播放（音质、智能音质、移动网络省流、蓝牙音质限制、启动与自动播放、车载蓝牙歌词、音效、音量均衡、保持屏幕常亮、增加听歌时长、与其他应用同时播放）、歌词（桌面歌词、歌词设置、歌词延迟等）、外观（主题与特效，含 Material You 动态取色与横屏车机布局）、存储与高级（缓存上限与清理、下载目录与文件名格式、API 地址、运行日志、恢复上次播放列表）、关于与更新（手动检查更新、关于页）。
- **检查更新与关于**：不做启动自动检查；仅在设置页（或关于页内）手动点击「检查更新」时请求本仓库 [GitHub Releases](https://github.com/crazy-fri-1/kunkun-music/releases) 的最新正式版，支持展示 Release 更新日志、应用内下载 APK（进度/取消/大小与 SHA-256 校验）并调起系统安装器，也保留浏览器前往 GitHub 下载的兜底。关于页展示版本、作者 `crazy-fri-1`、项目仓库、API 服务地址与本地 `update.md` 更新日志。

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
| 图标与字体 | unDraw 双色矢量图标（SVG 子集自绘）+ Material Icons；系统默认字体 |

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
```

### 编译环境变量
| 变量 | 说明 | 默认值 |
|---|---|---|
| `KUNKUN_MUSIC_API_BASE_URL` | 默认 API 地址 | `https://music.api.hoilai.cn` |
| `KUNKUN_MUSIC_DEBUG_LYRICS` | 启用歌词调试日志 | `true` |

```bash
flutter run --dart-define=KUNKUN_MUSIC_API_BASE_URL=https://your-api.com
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

- **自动版本号发版（默认方式）**：日常只需正常提交代码并 `git push origin main`，CI 会自动完成：
  1. 根据远端最新 `v*` 标签把补丁版本号 `+1`（例如 `5.0.0` → `5.0.1`；若仓库还没有 `v*` 标签，则首发为 `5.0.1`），并把 `versionCode` 设为 `10000 + run_number`（单调递增，可直接覆盖安装旧包）。
  2. 自动同步改写 `pubspec.yaml` 的 `version:` 和 `lib/config/app_config.dart` 里的 `appVersion` / `appVersionCode`，打包出的 APK 与关于页、设置页、更新日志高亮版本号完全一致。
  3. 自动打 `v*` 标签、推送标签并创建 **GitHub Release**，上传 APK 附件（更新说明由 GitHub 按提交记录自动生成）。**无需再手动改版本号、手动打 tag**。
- **想手动指定版本**：
  - 升大/次版本：把 `pubspec.yaml` 的 `version:` 改成如 `5.1.0` 后推送 `main`，CI 会以它为起点继续自动递增；`lib/config/app_config.dart` 不用手改，CI 会自动同步。
  - 或手动推标签：`git tag v5.2.0 && git push origin v5.2.0`，CI 会直接按 `v5.2.0` 打包发布。
- **产物位置**：非 PR 构建都会发布到仓库右侧 **Releases**（供 App 内检查更新使用），同时在该次 Actions 运行详情页底部保留 **Artifacts**（`kunkun-music-release-apk`，30 天）；发起 PR 只做检查与打包，不发版。
- **正式签名**：在仓库 Secrets 配置 `ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`（可选 `ANDROID_KEYSTORE_BASE64`）；未配置时自动回退 debug 签名。**要让 App 内「检查更新」下载的 APK 能直接覆盖安装**，必须保证 CI 与旧安装包签名一致（签名不同安卓会拒绝覆盖安装，需先卸载旧包）；若 Release 说明里包含 `<!-- force-update -->` 注释，App 会弹不可跳过的强制更新框。

## 📁 项目结构

```
lib/
├── main.dart                 # 应用入口与全局装配
├── assets/                   # Logo、默认头像池（default_avatars/）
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

### 开源引用与致谢

本项目「坤坤动听」现已独立演进，早期版本基于开源项目 [kgka_Music_hl（KA Music）](https://github.com/umr-xiaomai/kgka_Music_hl) 二次开发，并参考了该仓库在音频焦点、播放打断恢复与防意外外放方面的设计（[PR #175](https://github.com/umr-xiaomai/kgka_Music_hl/pull/175)、[PR #190](https://github.com/umr-xiaomai/kgka_Music_hl/pull/190)）。感谢原作者 `umr-xiaomai` 及社区贡献者提供的代码基础与设计参考。

上游仓库未附带开源许可证；本项目保留上述来源说明，界面、图标与交互已独立设计与实现。
