<p align="center">
  <picture>
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner-light.svg">
    <img src="docs/images/banner-dark.svg" width="100%" alt="Claude Deck: Claude Code on your iPad, no computer needed">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/MasserCapper67/Claude-Deck/releases/latest"><img src="https://img.shields.io/github/v/release/MasserCapper67/Claude-Deck?style=flat-square&labelColor=1F1E1C&color=D97757" alt="Latest release"></a>
  <a href="https://github.com/MasserCapper67/Claude-Deck/releases"><img src="https://img.shields.io/github/downloads/MasserCapper67/Claude-Deck/total?style=flat-square&labelColor=1F1E1C&color=D97757" alt="Downloads"></a>
  <a href="https://github.com/MasserCapper67/Claude-Deck/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/MasserCapper67/Claude-Deck/release.yml?branch=main&style=flat-square&labelColor=1F1E1C" alt="Build status"></a>
  <img src="https://img.shields.io/badge/iOS%20%7C%20iPadOS-15%2B-D97757?style=flat-square&labelColor=1F1E1C" alt="iOS and iPadOS 15 or later">
  <img src="https://img.shields.io/badge/jailbreak-rootless-D97757?style=flat-square&labelColor=1F1E1C" alt="Needs a rootless jailbreak">
</p>

<p align="center">
  <a href="https://github.com/MasserCapper67/Claude-Deck/releases/latest"><b>Download</b></a> ·
  <a href="#install">Install</a> ·
  <a href="#questions">Questions</a> ·
  <a href="https://github.com/MasserCapper67/Claude-Deck/issues/new/choose">Report a problem</a>
</p>

Claude Deck is a native iPad app for using Claude Code on a jailbroken device. It mimics the style of Claude Code in the terminal, but is made for touch.

> [!IMPORTANT]
> **Unofficial.** This project is not made, endorsed or supported by Anthropic. Claude, Claude Code and the Claude Code mascot belong to Anthropic.

<p align="center">
  <img src="docs/images/screenshot.png" width="860" alt="Claude Deck on an iPad: Claude has fixed a bug, shows the changed line and the passing tests">
</p>

- **Runs on the iPad itself.** No computer, SSH or remote server in between.
- **You stay in control.** Claude can ask before it changes files or runs commands, and you answer with a tap. You choose how often it asks.
- **A real app, not a web page.** Written in Objective-C with UIKit, and less than half a megabyte to download.
- **Your setup, not a copy of it.** It uses the Claude Code on your device, with the same chats, settings and account as in the terminal.

## See it work

<p align="center">
  <img src="docs/images/demo.gif" width="760" alt="Claude finds a bug, edits the file, asks before running the tests and reports that they pass">
</p>

<p align="center"><sub>The real app with a shortened example conversation.</sub></p>

## Requirements

- iOS or iPadOS 15 or later with a **rootless jailbreak** (files under `/var/jb`), such as Dopamine
- The `zsh` and `uikittools` packages from your jailbreak's package manager
- A Claude account that can use Claude Code

So far it has only been used on one iPad Air 3 with iPadOS 15.3.1 and Dopamine.

## Before you install

> [!CAUTION]
> The app runs **outside the iOS sandbox**, as the `mobile` user. Claude Code can therefore read and change everything that user can. Read permission requests before you allow them, and be careful with modes that skip them.

## Install

### 1. Claude Deck

The [latest release](https://github.com/MasserCapper67/Claude-Deck/releases/latest) has two files with the same app. **Install only one of them.**

| File | Install it with | Good to know |
|---|---|---|
| `ClaudeDeck-VERSION.deb` | Sileo, or another package manager | Works on every supported version |
| `ClaudeDeck-VERSION.ipa` | [TrollStore](https://github.com/opa334/TrollStore) | No password needed, but only on iOS 15.0 to 16.6.1, 16.7 RC and 17.0 |

To update, install the newer file the same way. To switch from one kind to the other, uninstall the app first.

> [!NOTE]
> AltStore, Sideloadly and similar tools won't work, because Claude Deck has to run outside the iOS sandbox.

### 2. Claude Code

Claude Deck is only the app. It needs Claude Code on the same device, and Anthropic doesn't make a version for iOS. **Open Claude Deck and its Setup screen guides you**: it checks your device, opens the package you choose and signs you in.

The packages come from these separate, unofficial projects:

| Project | How to install it |
|---|---|
| [CCForiOS](https://github.com/realAndi/CCForiOS) | In Sileo, add the source `https://reallyitsandi.com/repo/` and install **Claude Code (native)**. It downloads Claude Code while installing. |
| [owngoal-dev/claude](https://github.com/owngoal-dev/claude) | Download the `iphoneos-arm64` package from its releases and open it in Sileo. |

Install only one of them. If you already use Claude Code in a terminal on the device, Claude Deck finds it by itself.

> [!WARNING]
> Neither project is part of Claude Deck, so check that they support your device and iOS version first. The iPad that Claude Deck is developed on (A12 chip, iPadOS 15.3.1) needed extra fixes that aren't in either package.

## Questions

<details>
<summary><b>Does it work without a jailbreak?</b></summary>
<br>

No. Claude Code has to start other programs, and iOS only allows that outside the sandbox.
</details>

<details>
<summary><b>What does it cost?</b></summary>
<br>

Claude Deck is free. You need a Claude account that can use Claude Code, and what you do here counts towards that account's limits.
</details>

<details>
<summary><b>Who gets to see my chats and my password?</b></summary>
<br>

Claude Deck has no server and no tracking. The only thing it asks the internet for by itself is the newest version number of Claude Code. Claude Code sends your chats to Anthropic, like on a computer, and does the sign-in itself.
</details>

<details>
<summary><b>Does it work on an iPhone?</b></summary>
<br>

It can be installed on one, but nobody has tested that yet. It is designed for the iPad.
</details>

<details>
<summary><b>Claude Code is installed, but it doesn't start</b></summary>
<br>

Open **Setup** in the sidebar, which shows the error. Then try `claude` in a terminal app such as NewTerm. If it fails there too, the problem is in the Claude Code package, so ask the project you installed it from. If it works there, [report it here](https://github.com/MasserCapper67/Claude-Deck/issues/new/choose).
</details>

## Thanks to

- [CCForiOS](https://github.com/realAndi/CCForiOS) and [owngoal-dev/claude](https://github.com/owngoal-dev/claude), which bring Claude Code to iOS
- [Theos](https://github.com/theos/theos), which builds the app
- [TrollStore](https://github.com/opa334/TrollStore) and [Dopamine](https://github.com/opa334/Dopamine), which make it possible to run it

### Third-party code

`Resources/term` contains [xterm.js](https://github.com/xtermjs/xterm.js) and its fit addon, under the MIT license in [LICENSE-xterm.txt](Resources/term/LICENSE-xterm.txt).

## License

Claude Deck has no open-source license: all rights are reserved. You can read the code here and use the released app, but please ask before you copy, change or redistribute it.

The Claude and Claude Code names and the mascot belong to Anthropic. xterm.js has its own license (see above).
