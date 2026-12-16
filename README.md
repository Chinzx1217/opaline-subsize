<div align="center">

# Opaline (modified)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="source/logo-dark.png">
  <img src="source/logo.png" width="128" alt="">
</picture>

**A modified build of [Opaline](https://github.com/verback2308/Opaline), the lightweight native YouTube client for iOS 12+**

[**Download IPA**](../../releases/latest) · [What's different](#whats-different-here) · [Features](#features) · [Install](#installation) · [中文](#中文说明)

[![Download](https://img.shields.io/github/v/release/Chinzx1217/opaline-subsize?label=download&color=brightgreen)](../../releases/latest)
![Based on 1.12.0](https://img.shields.io/badge/based_on-Opaline_1.12.0-blue)
![iOS 12+](https://img.shields.io/badge/iOS-12%2B-lightgrey?logo=apple)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

</div>

> [!NOTE]
> This is an unofficial fork, kept on top of upstream 1.12.0. Opaline itself is made by
> [verback2308](https://github.com/verback2308/Opaline): for the original app, its releases and its
> support, go there. Please report problems with this fork [here](../../issues), not upstream.

<div align="center">

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/iphone/dark/recommendations.jpeg">
  <img src="screenshots/app/iphone/light/recommendations.jpeg" width="24%" alt="Home feed">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/iphone/dark/player.jpeg">
  <img src="screenshots/app/iphone/light/player.jpeg" width="24%" alt="Video player with comments">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/iphone/dark/channel.jpeg">
  <img src="screenshots/app/iphone/light/channel.jpeg" width="24%" alt="Channel page">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/iphone/dark/subscriptions.jpeg">
  <img src="screenshots/app/iphone/light/subscriptions.jpeg" width="24%" alt="Subscriptions feed">
</picture>

<sub>Upstream's screenshots, following your GitHub theme. The additions below are not shown in them.</sub>

</div>

## What's different here

| | Added in this fork |
|---|---|
| **Subtitles** | Follow the system caption size, or your own size, colour, background and edge; auto-translated subtitles; transcript |
| **Gestures** | Hold for 2x (the speed is a setting), swipe up to fullscreen, double-tap seek ripple, open videos in fullscreen on iPad |
| **Chapters** | Marks on the progress bar and a chapter panel |
| **Fullscreen controls** | Clock and battery, title with a minimise arrow, adjustable control size, quality pill, tap the time to see time left |
| **Comments** | Write, reply, like / dislike, long-press your own comment to delete it, translation, side panel in fullscreen |
| **Live chat** | Scroll by hand, replay for finished streams, text size and styles, danmaku mode (long-press the chat button in fullscreen) |
| **Mini player** | Several styles, corner snapping |
| **Other** | Sleep timer, speed per channel, no-60-fps option, AirPlay picker, hide related videos, Shorts quality |

**Know before you install**

- Tried by hand only on an iPad mini 2 with iOS 12; other devices are untested, and some of the newest
  changes have only been compiled.
- Live chat is **read-only**: YouTube refuses messages sent with the TV sign-in this app uses.
- Deleting your own comment has not been confirmed on a device yet.

## Why

When Google dropped support for the official YouTube app on older devices, there was no way to watch videos properly. Browsers capped quality at 360p — and even that barely ran. Opaline was born to restore what was lost: high-quality playback on hardware that still works fine, just ignored by Google — a focused, lightweight client that does one thing well.

## Features

Everything upstream 1.12.0 does:

- **Video playback** — up to 1080p 60fps on every device; 2K/4K on hardware with AV1 decode (iPhone 15 Pro and newer, M3+ iPads)
- **Shorts** — a native full-screen viewer with vertical swiping, likes, comments and sharing; the next short is preloaded so it opens on video rather than a poster. Tapping a short anywhere carries that list into the viewer, and the whole tab can be switched off
- **Kids content** — plays videos the standard API sources refuse, via a dedicated playback source
- **Offline downloads** — save a video to the device and watch it with no network. Its page comes along: thumbnail, description, like counts and the comments as of the moment you saved it. Settings → Downloads picks the quality, how many comments and which subtitle languages travel with it, and a video that plays dubbed in your language is saved dubbed
- **Pinch to zoom** — fill the screen in fullscreen with a pinch, or turn on Zoom to Fill to do it automatically
- **Background audio** — continue listening with the screen off
- **Media controls** — play/pause and next/previous video from Control Center, the lock screen and headphones
- **Picture-in-Picture** — watch while using other apps
- **SponsorBlock** — skip sponsored segments automatically
- **Return YouTube Dislike** — see dislike counts again
- **Audio tracks** — switch dubbed audio on multi-language videos, or start videos dubbed in your language automatically; AI auto-dubs are marked "(AI)"
- **Subtitles** — full subtitle/caption support with VTT parsing
- **13 languages** — localized interface, with video titles/search/feeds following your language (see [Localization](#localization))
- **Search & browse** — live suggestions, recent-search history, filters (sort, upload date, type, duration), channel pages, playlists
- **Smart home feed** — endless recommendations with category chips read from your feed's shelves
- **Subscriptions** — follow channels with a local subscription feed
- **Notifications** — a bell in the top bar collects app news and new-version announcements, with the full release notes in the message; system notifications are optional and everything still collects in-app if you decline
- **Watch history** — progress indicators, synced across devices; a video resumes where you left it the moment you reopen it, without waiting for the server to catch up
- **Autoplay** — automatically play the next related video, with replay, previous and next offered when one ends
- **Auto theme** — follows system dark mode on iOS 13+, scheduled hours on iOS 12; manual override available
- **Made for old hardware** — thumbnails and channel details are fetched and decoded a few at a time rather than all at once, which is what keeps scrolling smooth on a dual-core A7
- **Your layout** — pick the tab the app opens on, force the icon light or dark, and browse settings as a nested menu instead of one long list

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/ipad/dark/player.jpeg">
  <img src="screenshots/app/ipad/light/player.jpeg" width="90%" alt="iPad player with related videos side by side">
</picture>

<sub>Native iPad layout — player and related videos side by side.</sub>

</div>

<details>
<summary><b>More screenshots</b></summary>
<br>
<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/iphone/dark/settings.jpeg">
  <img src="screenshots/app/iphone/light/settings.jpeg" width="32%" alt="Settings">
</picture>
<img src="screenshots/app/iphone/light/shorts.jpeg" width="32%" alt="Shorts viewer">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/ipad/dark/recommendations.jpeg">
  <img src="screenshots/app/ipad/light/recommendations.jpeg" width="63%" alt="iPad home feed">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/ipad/dark/channel.jpeg">
  <img src="screenshots/app/ipad/light/channel.jpeg" width="48%" alt="iPad channel page">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="screenshots/app/ipad/dark/subscriptions.jpeg">
  <img src="screenshots/app/ipad/light/subscriptions.jpeg" width="48%" alt="iPad subscriptions feed">
</picture>

</div>
</details>

## Installation

Opaline runs on devices with **iOS 12 and above**.

For older hardware — armv7 devices on iOS 9.3, such as the iPad 2, iPad 3, iPad mini and iPhone 4S — [Joeviocoe/Opaline](https://github.com/Joeviocoe/Opaline) is a downport by another developer, with hardware-keyboard support and account-free local subscriptions and history. It is a separate project: we do not build, test or support it.

### This fork

**[Download the IPA from Releases](../../releases/latest)** and install it with SideStore, AltStore, Sideloadly,
LiveContainer or Filza. `.deb` packages for jailbroken devices are there too (`arm` = rootful, `arm64` = rootless).

To build it yourself without a Mac:

1. Fork this repository and enable **Actions** in your fork.
2. Push to `main`, or run the release workflow by hand. GitHub builds the app on its own Mac.
3. Take the IPA (or the `.deb` for jailbroken devices) from the draft release it creates in your fork, and
   install it with SideStore, AltStore, LiveContainer, Filza or a similar tool.

On a Mac with Xcode:

```bash
git clone https://github.com/Chinzx1217/opaline-subsize.git
cd opaline-subsize
cp Config/Local.xcconfig.example Config/Local.xcconfig
./make_ipa.sh
```

### The original app

Ready-made IPAs, the AltStore source and the Cydia / Sileo repository are on the
[upstream page](https://github.com/verback2308/Opaline#installation). This fork uses the same bundle
identifier, so it **replaces** the original instead of sitting next to it. Remove a package installed from
the jailbreak repository before installing an IPA.

## Known Issues and Limitations

- Playback speeds above 2x may cause issues
- Notification delivery is scheduled by iOS, which grants background time at its own discretion — expect news to arrive within hours of publication, not minutes, and not at all while Background App Refresh or Low Power Mode says otherwise
- **Picture in Picture is limited by the system before iOS 15**, and no app can work around it: the window survives exactly one video, and switching to another one closes it and leaves audio playing — [the full findings are in issue #31](https://github.com/verback2308/Opaline/issues/31#issuecomment-5148224679)
  - Before iOS 14.2 the system only starts PiP by itself from **fullscreen**. Leaving the app while the video plays inline gives background audio instead — the PiP button works in both cases
  - Before iOS 15 background audio requires the player to give up its video layer, and the system then refuses to open PiP for that video at all. So once a video has played in the background, automatic PiP no longer starts for it — the PiP button still does, and the next video starts clean
  - On a **jailbroken device** PiP may not start at all — confirmed on an iPad mini 2 running iOS 12.5.8 with Chimera, and likely the same on checkra1n. The jailbreak denies it, not the app; installing [ForceInPicture](https://github.com/PoomSmart/ForceInPicture) restores it

## Localization

The interface follows your system language by default and can be overridden in **Settings → Language**. The content language (video titles, search, feeds — translated server-side by YouTube, like the official app) follows the app language; the region can be set separately.

> [!NOTE]
> Wording follows the official YouTube app's own translations wherever it has an equivalent string, but mistakes are still possible. If you spot a wrong or awkward translation — or want a language that isn't here — please [open an issue](../../issues) describing where it appears and what the correct wording should be.

<details>
<summary><b>Available in 13 languages</b></summary>
<br>

| | | | |
|---|---|---|---|
| `en` English | `ru` Русский | `uk` Українська | `de` Deutsch |
| `es` Español | `fr` Français | `it` Italiano | `ja` 日本語 |
| `pt` Português | `tr` Türkçe | `vi` Tiếng Việt | `zh-Hans` 简体中文 |
| `zh-Hant` 繁體中文 | | | |

</details>

## Playback Helper Server

Signed-in playback relies on a small companion service, and so does the Mobile Web source it falls back to. Preparing these streams requires evaluating JavaScript from YouTube's public player page — something iOS 12-era devices can't do on-device. The app delegates that single step to the helper server and receives the computed result back.

Since 14 August this covers more than it used to. Dubbed audio and videos made for kids are prepared this way, so if the service is unreachable, dubs quietly fall back to the original audio and kids videos won't play until it's back.

**What it sees:** no account data, no tokens, no cookies, no watch history — only the challenge strings taken from the public player code and the ID of the video being prepared. If you're inspecting traffic and wondering about requests to a non-YouTube host — that's this.

The server is run by the upstream author, who plans to publish its source code so you can host your own instance and point the app at it (**Settings → Debug → Solver Server**).

## Bug Reports

If you encounter a bug, you can export debug logs directly from the app:

**Settings → Debug → Share Debug Log**

This generates a log file you can attach to your GitHub issue. The log includes timestamped playback, API, and caching events that help diagnose problems.

<details>
<summary><b>For developers</b></summary>

## Building

```bash
git clone https://github.com/Chinzx1217/opaline-subsize.git
cd opaline-subsize
cp Config/Local.xcconfig.example Config/Local.xcconfig
open Opaline.xcodeproj
```

Edit `Config/Local.xcconfig` and set your own `PRODUCT_BUNDLE_IDENTIFIER`.
`APP_MANIFEST_URL` in the same file points the update check at a release
manifest — leave the default to follow this repository, or aim it at a file
served from your own machine to test notifications. Release builds get the
URL of whatever repository they are built from, written in by the workflow.

Select the **Opaline** scheme, choose your device or simulator, and build (⌘B).

## Architecture

```
Opaline/
├── App/              Composition root: AppDelegate, DI wiring, tab bar
├── Core/             Shared kernel (features depend on it, never on each other)
│   ├── API/          YouTube Innertube API client
│   ├── Auth/         OAuth device-code flow
│   ├── Config/       URLs, UserDefaults keys, constants
│   ├── Transport/    HTTP abstraction + decorators
│   ├── Playback/     VideoSource contracts, sources, HLS machinery
│   ├── Services/     Caching, SponsorBlock, RYD, subtitles, watchtime
│   └── Common/       Shared UI components & utilities
└── Features/         One vertical slice per feature
    ├── Channel/      Channel page with tabs
    ├── Home/         Home feed
    ├── Library/      Playlists & saved videos
    ├── Player/       Video player & watch page
    ├── Profile/      User profile
    ├── Search/       Search with suggestions
    └── Subscriptions/ Subscription feed
```

### Key Design Decisions

- **Zero external dependencies** — Networking via a custom `HTTPTransport` abstraction over `URLSession`, images via custom `ThumbnailImageView`, playback via `AVPlayer`
- **All UIKit, no SwiftUI** — Programmatic layout, no storyboards
- **iOS 12+ support** — No SF Symbols, no SwiftUI, no Combine
- **Manual JSON parsing** — `JSONSerialization` + dictionary traversal for YouTube Innertube API responses
- **Dependency injection** — `ServiceContainer` provides services; view controllers receive dependencies via initializers

### Playback Pipeline

Playback is built on a single `VideoSource` abstraction — each way of playing a video implements the same interface and owns both stream resolution and quality selection. `PlaybackFacade` just asks a factory for the configured source, calls `loadPlayback`, and hands the prepared `AVPlayerItem` to the player shell. The sources:

1. **Auto** *(default)* — Composite: tries Android VR first, transparently falls back to Mobile Web when a video fails to resolve or start.
2. **Android VR** — Streams via YouTube's Innertube API; adaptive formats (360p–1080p AVC, up to 4K AV1 on supported hardware) are converted from DASH SIDX byte ranges into an HLS playlist for native `AVPlayer`, with progressive/native-HLS fallbacks.
3. **Mobile Web** — Handles videos the Android VR client refuses (e.g. kids content). Stream URLs require solving JavaScript challenges from the player page; that step is delegated to the helper server (see above), everything else stays on-device.
4. **Progressive** — Direct 360p MP4 URL for the restricted case (e.g. server-side A/B experiments).

Quality selection is source-agnostic: the player UI simply renders whatever qualities the active source reports. Background audio is `AVAudioSession`-based and works across all sources.

### Authentication

OAuth device-code flow: the app requests a device code → user enters it at google.com/device → tokens are stored in Keychain. Anonymous browsing is supported.

## Project Structure

| Component | Purpose |
|-----------|---------|
| `InnertubeClient` | YouTube API: browse, search, player, comments, subscriptions |
| `PlaybackFacade` | Selects a `VideoSource` via factory, loads it, and drives player setup |
| `VideoPlayerView` | Custom player UI with controls, gestures, PiP |
| `WatchViewController` | Watch page: player + metadata + comments + related |
| `AppCache` | Dual-layer cache (memory + disk) with TTL |
| `SponsorBlockController` | SponsorBlock API integration |
| `ThemeManager` | App-wide theming (dark/light) |

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/my-feature`)
3. Commit your changes (`git commit -am 'Add my feature'`)
4. Push to the branch (`git push origin feature/my-feature`)
5. Open a Pull Request

Please follow the existing code style. SwiftLint is configured and runs as a build phase.

</details>

## Support

The app is upstream's work. If it keeps your old device alive, support its author:

<a href="https://buymeacoffee.com/verback2308" target="_blank" rel="noopener noreferrer"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-violet.png" alt="Buy me a coffee" height="45"></a>

## Credits

- [Opaline](https://github.com/verback2308/Opaline) by verback2308 — the app this fork is built on
- [SponsorBlock](https://github.com/ajayyy/SponsorBlock) — crowdsourced API for skipping sponsored segments
- [Return YouTube Dislike](https://github.com/Anarios/return-youtube-dislike) — community-maintained dislike count data
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — invaluable reference for understanding YouTube's playback infrastructure
- [YouTubeLegacy](https://github.com/PoomSmart/YouTubeLegacy) — inspiration for keeping YouTube alive on older devices

## Legal

This project is for educational and personal use. It is not affiliated with, endorsed by, or connected to Google or YouTube. Use at your own risk.

## License

[GNU General Public License v3.0](LICENSE) — any derivative work must also be released under GPLv3 with its full source code.

---

## 中文说明

这是 [Opaline](https://github.com/verback2308/Opaline)（iOS 12 以上的轻量原生 YouTube 客户端）的**非官方修改版**，基于 1.12.0。原作者是 verback2308，原版请到他的页面下载。

**加了什么**

- **字幕**：跟随系统大小，或自己设定大小、颜色、背景、描边；自动翻译字幕；文字稿
- **手势**：长按 2 倍速（速度可改）、上滑全屏、双击快进快退波纹、iPad 打开视频直接全屏
- **章节**：进度条上的章节分段和章节面板
- **全屏界面**：时钟和电量、标题、按钮大小可调、点时间看剩余
- **评论**：发表、回复、点赞、翻译，长按删除自己的评论，全屏侧边栏
- **直播聊天**：手动滚动、回放、字号和样式、弹幕模式（全屏时长按聊天按钮）
- **其他**：睡眠定时、每个频道各自的速度、不用 60 帧、AirPlay、隐藏相关视频、Shorts 画质、迷你播放器样式

**安装前要知道**

- 只在 iPad mini 2（iOS 12）上手动试过；最新的一些改动只确认能编译。
- 直播聊天只能看不能发：YouTube 不接受这种登录方式发送的消息。
- 到 [Releases](../../releases/latest) 下载 IPA，用 SideStore、AltStore、Sideloadly、Filza 等工具签名安装；越狱设备也可以用 `.deb`。
- 和原版使用同一个应用标识，安装后会**替换**原版。

许可沿用 GPLv3。
