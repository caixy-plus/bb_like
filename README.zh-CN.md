<div align="center">

<h1>BiliPure · 轻享 B站</h1>

<p><strong>基于 Flutter 构建的极简、纯净、跨平台哔哩哔哩第三方客户端</strong></p>

<p>零广告卡片、零冗余弹窗，直连 B站公开接口并支持 WBI 签名、libmpv 硬解播放与实时 XML 弹幕互动。</p>

<p>
  <a href="https://github.com/caixy-plus/bb_like/releases/latest"><img src="https://img.shields.io/github/v/release/caixy-plus/bb_like?style=flat-square&label=Release&color=blue" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Android-555555?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/Stack-Flutter_%2B_libmpv-02569B?style=flat-square" alt="Flutter + libmpv" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/caixy-plus/bb_like?style=flat-square&label=License" alt="MIT License" /></a>
</p>

<p>
  <a href="README.md">English</a> ·
  <strong>简体中文</strong>
</p>

<p>
  <a href="#核心亮点">核心亮点</a> ·
  <a href="#下载与安装">下载与安装</a> ·
  <a href="#快速上手">快速上手</a> ·
  <a href="#免责声明">免责声明</a> ·
  <a href="#开发者参考">开发者参考</a>
</p>

</div>

---

## 核心亮点

- **极简双主题设计** — 内置「浅色 Editorial Alabaster」与「深色 Cinema Obsidian」两套主题，支持跟随系统外观自动切换。
- **实时直连 B站接口** — 完整接入 `buvid` 指纹初始化与 WBI 请求签名（`wts` + `w_rid`），游客免登录即可流畅浏览与播放视频。
- **沉浸式 `media_kit`（libmpv）播放** — 支持实时 XML 弹幕叠加（滚动 / 顶部 / 底部）、倍速调节、清晰度切换、多 P 选集、全屏播放与桌面端键盘快捷键。
- **全站发现与多维检索** — 覆盖首页推荐、综合热门 / 入站必刷、14 分区排行榜、热搜榜、搜索联想与多维排序筛选。
- **UP 主空间与扫码登录** — 支持浏览 UP 主主页与投稿列表；通过 B站 App 扫码登录解锁 1080P 高画质与完整评论区，本地持久化收藏夹、观看历史与弹幕偏好。
- **跨平台自适应布局** — 桌面端（`Windows / macOS`）采用侧边栏 + 2~5 列自适应网格与双栏影院播放页；移动端（`Android`）自动切换底部导航与横屏沉浸全屏。

---

## 下载与安装

预编译安装包发布在 [GitHub Releases](https://github.com/caixy-plus/bb_like/releases)：

| 平台 | 安装包格式 | 下载入口 |
| :--- | :--- | :--- |
| **Windows**（x64） | `.zip`（`BiliPure-v1.0.0-windows.zip`） | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |
| **macOS** | `.zip`（`BiliPure-v1.0.0-macos.zip`） | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |
| **Android**（API 21+） | `.apk`（`BiliPure-v1.0.0-android.apk`） | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |

---

## 快速上手

### 从源码运行与构建（`Flutter 3.41+`、`Dart ^3.11.5`）

```bash
# 1. 克隆仓库并安装依赖
git clone https://github.com/caixy-plus/bb_like.git
cd bb_like
flutter pub get

# 2. 在目标平台运行
flutter run -d windows
flutter run -d macos
flutter run -d android

# 3. 构建发布包
flutter build windows --release
flutter build macos --release
flutter build apk --release
```

> [!TIP]
> 编译环境要求：**Windows** 需安装 Visual Studio（C++ 桌面开发）；**macOS** 需 Xcode 与 CocoaPods；**Android** 需 Android SDK（API 21+）与 JDK 17。

---

## 免责声明

本项目仅用于**学习与技术研究**，所有视频与图文内容均来自哔哩哔哩官方公开网页端接口，版权归原作者及哔哩哔哩所有。请勿用于任何商业或违反平台服务条款的用途。

---

## 开发者参考

<details>
<summary><b>桌面端播放页快捷键</b></summary>

| 按键 | 功能 |
| :--- | :--- |
| `Space` | 播放 / 暂停 |
| `←` / `→` | 快退 / 快进 5 秒 |
| `↑` / `↓` | 音量 `+10%` / `-10%` |
| `D` | 开启 / 关闭弹幕 |
| `F` | 进入 / 退出全屏 |
| `Esc` | 退出全屏 |

</details>

<details>
<summary><b>技术栈与目录结构</b></summary>

- **UI 框架**：Flutter Material 3
- **网络与签名**：`dio`、`crypto`（WBI 签名）
- **视频引擎**：`media_kit`、`media_kit_video`、`media_kit_libs_video`
- **本地存储与扫码**：`shared_preferences`、`qr_flutter`

```text
lib/
├── main.dart                          # 应用入口
├── models/bili_models.dart            # 视频、弹幕、用户与排行榜模型
├── screens/                           # 推荐、热门、排行榜、搜索、UP主空间、播放页与我的
├── services/                          # app_controller、bili_api、wbi_signer
├── theme/app_theme.dart               # Editorial Alabaster & Cinema Obsidian 主题
└── widgets/                           # 弹幕叠加层、扫码登录、自适应视频网格与卡片
```

</details>

<details>
<summary><b>代码分析与测试命令</b></summary>

```bash
flutter analyze --no-fatal-infos
flutter test
```

</details>

---

## 社区与开源协议

- 问题反馈与功能建议：[GitHub Issues](https://github.com/caixy-plus/bb_like/issues) · [Releases](https://github.com/caixy-plus/bb_like/releases)
- 欢迎通过 Issue 和 Pull Request 参与贡献；提交前请确认 `flutter analyze --no-fatal-infos` 与 `flutter test` 通过。

基于 [MIT License](LICENSE) 开源。
