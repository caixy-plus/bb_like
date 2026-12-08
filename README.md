# BiliPure · 轻享 B站

一个基于 Flutter 构建的极简、纯净、跨平台哔哩哔哩（Bilibili）第三方客户端。无广告卡片、无冗余弹窗，专注视频浏览、弹幕互动与沉浸式播放体验。

## 特性亮点

- **极简双主题设计**：内置「浅色 Editorial Alabaster」与「深色 Cinema Obsidian」主题，支持跟随系统切换。
- **实时直连 B站接口**：完整接入 `buvid` 指纹初始化与 WBI 签名机制（`wts` + `w_rid`），游客免登即可流畅浏览与播放。
- **沉浸式视频播放**：基于 `media_kit`（libmpv）驱动，支持实时 XML 弹幕叠加（滚动/顶部/底部）、倍速调节、清晰度切换、多 P 选集、全屏播放与快捷键操控。
- **全站发现与检索**：首页推荐、综合热门 / 入站必刷、14 分区排行榜、热搜榜、搜索联想与多维排序。
- **UP 主空间与个人中心**：查看 UP 主主页与投稿列表；支持 B站 App 扫码登录解锁 1080P 高画质与完整评论区；本地持久化收藏夹、观看历史与弹幕偏好。
- **跨平台自适应布局**：桌面端（Windows / macOS）采用左侧边栏 + 2~5 列自适应网格与双栏影院播放页；移动端（Android）自动切换底部导航与横屏沉浸全屏。

## 平台支持

| 平台 | 状态 | 说明 |
| --- | --- | --- |
| **Windows** | ✅ 已支持 | 支持键盘快捷键与自适应大屏布局 |
| **macOS** | ✅ 已适配 | 已配置 App Sandbox 网络权限、ATS 媒体放行与原生窗口尺寸 |
| **Android** | ✅ 已适配 | minSdk 21+，支持明文媒体节点放行与横屏沉浸全屏 |

## 桌面端快捷键（播放页）

| 按键 | 功能 |
| --- | --- |
| `Space` | 播放 / 暂停 |
| `←` / `→` | 快退 / 快进 5 秒 |
| `↑` / `↓` | 音量 +10% / -10% |
| `D` | 开启 / 关闭弹幕 |
| `F` | 进入 / 退出全屏 |
| `Esc` | 退出全屏 |

## 本地开发与构建

### 环境要求

- Flutter `3.41+`（Dart SDK `^3.11.5`）
- Windows：Visual Studio（Desktop development with C++）
- macOS：Xcode + CocoaPods
- Android：Android SDK（API 21+）+ JDK 17

### 运行命令

```bash
# 安装依赖
flutter pub get

# 静态分析与单元测试
flutter analyze
flutter test

# 运行对应平台
flutter run -d windows
flutter run -d macos
flutter run -d android

# 构建发布包
flutter build windows --release
flutter build macos --release
flutter build apk --release
```

## 技术栈

- **UI 框架**：Flutter Material 3
- **网络与签名**：`dio`、`crypto`（WBI 签名）
- **视频引擎**：`media_kit`、`media_kit_video`、`media_kit_libs_video`
- **本地存储与扫码**：`shared_preferences`、`qr_flutter`

## 免责声明

本项目仅用于学习与技术研究，所有视频与图文内容均来自哔哩哔哩官方公开网页端接口，版权归原作者及哔哩哔哩所有。请勿用于任何商业或违反平台服务条款的用途。

## License

基于 [MIT License](LICENSE) 开源。
