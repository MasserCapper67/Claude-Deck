# Claude Deck

A native iPad app for using Claude Code on a jailbroken device. It mimics the style of Claude Code in the terminal, but is made for touch. Everything runs on the iPad itself, with no computer or SSH needed.

**Unofficial.** This project is not made, endorsed or supported by Anthropic. Claude, Claude Code and the Claude Code mascot belong to Anthropic.

## Requirements

- iOS or iPadOS 15 or later with a **rootless jailbreak** (files under `/var/jb`), such as Dopamine
- The `zsh` and `uikittools` packages from your jailbreak's package manager
- A Claude account that can use Claude Code

So far it has only been used on one iPad Air 3 with iPadOS 15.3.1 and Dopamine.

## Install

### 1. Claude Deck

The [latest release](https://github.com/MasserCapper67/Claude-Deck/releases/latest) has two files with the same app. **Install only one of them.**

| File | Install it with | Good to know |
|---|---|---|
| `ClaudeDeck-VERSION.deb` | Sileo, or another package manager | Works on every supported version |
| `ClaudeDeck-VERSION.ipa` | [TrollStore](https://github.com/opa334/TrollStore) | No password needed, but only on iOS 15.0 to 16.6.1, 16.7 RC and 17.0 |

To update, install the newer file the same way. To switch from one kind to the other, uninstall the app first.

AltStore, Sideloadly and similar tools won't work, because Claude Deck has to run outside the iOS sandbox.

### 2. Claude Code

Claude Deck is only the app. It needs Claude Code on the same device, and Anthropic doesn't make a version for iOS. **Open Claude Deck and its Setup screen guides you**: it checks your device, opens the package you choose and signs you in.

The packages come from these separate, unofficial projects:

| Project | How to install it |
|---|---|
| [CCForiOS](https://github.com/realAndi/CCForiOS) | In Sileo, add the source `https://reallyitsandi.com/repo/` and install **Claude Code (native)**. It downloads Claude Code while installing. |
| [owngoal-dev/claude](https://github.com/owngoal-dev/claude) | Download the `iphoneos-arm64` package from its releases and open it in Sileo. |

Install only one of them. If you already use Claude Code in a terminal on the device, Claude Deck finds it by itself.

Neither project is part of Claude Deck, so check that they support your device and iOS version first. The iPad that Claude Deck is developed on (A12 chip, iPadOS 15.3.1) needed extra fixes that aren't in either package.

## Before you install

The app runs **outside the iOS sandbox**, as the `mobile` user. Claude Code can therefore read and change everything that user can. Read permission requests before you allow them, and be careful with modes that skip them.

## Third-party code

`Resources/term` contains [xterm.js](https://github.com/xtermjs/xterm.js) and its fit addon, under the MIT license in [LICENSE-xterm.txt](Resources/term/LICENSE-xterm.txt).

## License

Claude Deck has no open-source license: all rights are reserved. You can read the code here and use the released app, but please ask before you copy, change or redistribute it.

The Claude and Claude Code names and the mascot belong to Anthropic. xterm.js has its own license (see above).
