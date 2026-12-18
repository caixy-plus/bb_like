<div align="center">

<h1>BiliPure</h1>

<p><strong>Minimalist, Ad-Free Cross-Platform Bilibili Client Built with Flutter</strong></p>

<p>Browse recommendations, rankings, search, and creator spaces with zero ad cards or pop-ups — powered by direct WBI-signed API access and libmpv playback with live XML danmaku.</p>

<p>
  <a href="https://github.com/caixy-plus/bb_like/releases/latest"><img src="https://img.shields.io/github/v/release/caixy-plus/bb_like?style=flat-square&label=Release&color=blue" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Android-555555?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/Stack-Flutter_%2B_libmpv-02569B?style=flat-square" alt="Flutter + libmpv" />
  <a href="LICENSE"><img src="https://img.shields.io/github/license/caixy-plus/bb_like?style=flat-square&label=License" alt="MIT License" /></a>
</p>

<p>
  <strong>English</strong> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

<p>
  <a href="#highlights">Highlights</a> ·
  <a href="#download--install">Download</a> ·
  <a href="#quick-start">Quick Start</a> ·
  <a href="#disclaimer">Disclaimer</a> ·
  <a href="#for-developers">For Developers</a>
</p>

</div>

---

## Highlights

- **Minimalist Dual Themes** — Features curated **Editorial Alabaster (Light)** and **Cinema Obsidian (Dark)** themes with automatic system theme switching.
- **Direct WBI-Signed API Access** — Integrates `buvid` fingerprint initialization and WBI request signing (`wts` + `w_rid`) so guests can browse and stream smoothly without mandatory login.
- **Immersive `media_kit` (libmpv) Playback** — Renders real-time XML danmaku overlays (scrolling, top, bottom) alongside playback speed, stream quality selection, multi-part episodes, fullscreen mode, and desktop keyboard shortcuts.
- **Full Discovery & Search** — Supports home feed recommendations, popular & must-watch charts, 14-category rankings, trending searches, autocomplete suggestions, and multi-sort filtering.
- **Creator Spaces & QR Login** — Browse creator profiles and uploads, sign in via Bilibili App QR code to unlock 1080P streams and full comment threads, and persist favorites, watch history, and danmaku preferences locally.
- **Adaptive Desktop & Mobile Layouts** — Uses a sidebar rail, 2–5 column adaptive grid, and two-column theater view on desktop (`Windows / macOS`), switching seamlessly to bottom navigation and landscape fullscreen on `Android`.

---

## Download & Install

Prebuilt packages are published on [GitHub Releases](https://github.com/caixy-plus/bb_like/releases):

| Platform | Package | Download |
| :--- | :--- | :--- |
| **Windows** (x64) | `.zip` (`BiliPure-v1.0.0-windows.zip`) | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |
| **macOS** | `.zip` (`BiliPure-v1.0.0-macos.zip`) | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |
| **Android** (API 21+) | `.apk` (`BiliPure-v1.0.0-android.apk`) | [Latest Release](https://github.com/caixy-plus/bb_like/releases/latest) |

---

## Quick Start

### Run or Build from Source (`Flutter 3.41+`, `Dart ^3.11.5`)

```bash
# 1. Clone the repository and install dependencies
git clone https://github.com/caixy-plus/bb_like.git
cd bb_like
flutter pub get

# 2. Run on your target platform
flutter run -d windows
flutter run -d macos
flutter run -d android

# 3. Build release artifacts
flutter build windows --release
flutter build macos --release
flutter build apk --release
```

> [!TIP]
> Platform build prerequisites: **Windows** requires Visual Studio (Desktop development with C++), **macOS** requires Xcode + CocoaPods, and **Android** requires Android SDK (API 21+) + JDK 17.

---

## Disclaimer

This project is intended solely for **educational and technical research** purposes. All video streams, metadata, and images originate from Bilibili's public web endpoints, and all copyrights remain with the original creators and Bilibili. Do not use this software for commercial purposes or in violation of platform terms of service.

---

## For Developers

<details>
<summary><b>Desktop Player Keyboard Shortcuts</b></summary>

| Key | Action |
| :--- | :--- |
| `Space` | Play / Pause |
| `←` / `→` | Seek backward / forward 5 seconds |
| `↑` / `↓` | Volume `+10%` / `-10%` |
| `D` | Toggle danmaku overlay |
| `F` | Enter / Exit fullscreen |
| `Esc` | Exit fullscreen |

</details>

<details>
<summary><b>Tech Stack &amp; Project Structure</b></summary>

- **UI Framework**: Flutter Material 3
- **Networking & Signing**: `dio`, `crypto` (WBI signing)
- **Video Engine**: `media_kit`, `media_kit_video`, `media_kit_libs_video`
- **Local Persistence & QR**: `shared_preferences`, `qr_flutter`

```text
lib/
├── main.dart                          # Application entry point
├── models/bili_models.dart            # Video, danmaku, user & ranking models
├── screens/                           # Feed, Popular, Ranking, Search, UpSpace, Player & Library
├── services/                          # app_controller, bili_api, wbi_signer
├── theme/app_theme.dart               # Editorial Alabaster & Cinema Obsidian themes
└── widgets/                           # Danmaku overlay, QR login, responsive video grid & cards
```

</details>

<details>
<summary><b>Verification Commands</b></summary>

```bash
flutter analyze --no-fatal-infos
flutter test
```

</details>

---

## Community & License

- Feedback and bug reports: [GitHub Issues](https://github.com/caixy-plus/bb_like/issues) · [Releases](https://github.com/caixy-plus/bb_like/releases)
- Pull requests are welcome! Please run `flutter analyze --no-fatal-infos` and `flutter test` before submitting.

Licensed under the [MIT License](LICENSE).
