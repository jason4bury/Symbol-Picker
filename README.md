<p align="center">
  <img src="assets/Symbol-Picker.png" alt="Symbol Picker icon" width="128">
</p>

# Symbol Picker

Find and copy the symbols and special characters that are hard to type on a UK keyboard.

![Version](https://img.shields.io/badge/version-v1.00-blue) ![Platform](https://img.shields.io/badge/platform-Windows-0078D6) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE) ![Licence](https://img.shields.io/badge/licence-MIT-green) ![Last commit](https://img.shields.io/github/last-commit/jason4bury/Symbol-Picker)

## ✨ Features

Symbol Picker is a PowerShell/WPF tool for finding and copying symbols and special characters: the euro sign, a degree sign, a tick, an arrow, an accented letter, a fraction, an em dash. Click one and it's on the clipboard, ready to paste anywhere with Ctrl+V. It works without the internet.

- **Sets of characters**: Popular, Currency, Maths, Arrows, Punctuation, Legal and marks, Accented letters (Welsh ŵ and ŷ too), Greek, Music, Shapes and ticks, Numbers (circled and Roman), Weather and more, Box drawing, Super and subscript, and Emoji.
- **All characters**: every named Unicode character the fonts on your PC can draw (about 22,000 on Windows 11), one block at a time if you like. Characters your fonts can't draw are left out everywhere, so you never get an empty box.
- **Click to copy, double-click to build a string**: the line at the bottom says *Copied £*. Double-click characters to add them to the **Build a string** box, then copy the lot.
- **Everything about a character**: point at one to see it large, with its Unicode name, block, code (`U+00A3`), HTML entity (`&pound;` and `&#163;`) and Alt code (`Alt+0163`, and the older `Alt+156`).
- **Right-click** for Copy, Copy the code, Copy the HTML entity, Add to the string and Add to Favourites.
- **Find** by name (*pound*, *arrow*, *e acute*), code (*00A3*, *U+2192*), HTML entity (*&pound;*), Alt code (*alt 0163*) or paste the character itself to see what it is. There's a Clear button beside it.
- **Favourites and Recent**: keep the ones you use; Recent holds the last 40 you copied.
- **Keep on top**, so it stays above the program you're typing in.
- **Light, dark or the same as Windows**, slim scroll bars, Help (F1) and About.

## 🖼️ Screenshots

![Symbol Picker main window](docs/screenshots/main-window.png)

## 📋 Requirements

- Windows 10 or 11.
- Windows PowerShell 5.1 (built into Windows) with .NET Framework 4.7.2 or later.
- No internet connection is needed.

## 📦 Installation

1. Download `Symbol-Picker-v1.00.zip` from the [latest release](../../releases/latest) and unzip it wherever you like to keep it.
2. Double-click **Symbol Picker.cmd** in the unzipped folder. It makes a **Symbol Picker** shortcut there and in the Start menu, and starts the tool. From then on, use the shortcut, the Start menu or a pinned taskbar button.

Nothing is installed and no Windows settings are changed. The shortcut runs the script with PowerShell's execution policy bypassed for that run only.

**From the repo:** clone it and double-click **Start Symbol Picker.cmd**.

### Why no exe

Home tools used to ship as PS2EXE exes, and antivirus programs (ESET among them) kept flagging those exes as generic trojans by mistake. A plain script and a shortcut give the same one-click start without the false alarms, and you can read exactly what runs.

### Build a release

Double-click **Build.cmd** in the repo folder. It reads `build.json`, checks every script for syntax errors and that `$script:AppVersion` matches the newest `CHANGELOG.md` entry, runs PSScriptAnalyzer if it's installed, copies the release files into `..\Builds\Symbol Picker v<version>\`, zips that folder for the GitHub release, refreshes `..\Builds\Symbol Picker.lnk` (what the Home Launcher starts) and scans the result with ESET's command-line scanner if it's installed.

`tools\` holds two scripts that aren't part of the release: `Make-UnicodeData.ps1` makes the Unicode data files (see [docs/unicode-data.md](docs/unicode-data.md)) and `Make-Icon.ps1 -Colour '#RRGGBB'` draws the icon in the app's colour.

## 🚀 Usage

1. Start Symbol Picker (the shortcut, the Start menu, or **Symbol Picker.cmd**).
2. Pick a set on the left, or type in **Find** (Ctrl+F).
3. Point at a character to see its name and codes on the right.
4. **Click** it to copy it, then paste it where you want it with Ctrl+V.
5. **Double-click** characters to add them to **Build a string**, then click **Copy** beside the box.
6. **Right-click** a character to copy its code or HTML entity, or to add it to **Favourites**.
7. Tick **Keep on top** (top right) to keep the window above the program you're typing in.

Keyboard: Ctrl+F goes to Find; Enter or the down arrow in Find goes to the first character found; the arrow keys move between characters; Enter or Space copies the one you're on; Ctrl+C copies it too; F1 opens Help.

**Alt codes** type a character in most Windows programs without this app: hold Alt, type the numbers on the number pad with Num Lock on, then let go of Alt.

## ⚙️ Configuration

**Where settings live:** everything Symbol Picker stores is in `%APPDATA%\Symbol Picker\`. It stays on your PC and is never inside the repo or the `Builds\` folder, so rebuilding or updating can't touch it.

- `settings.json`: your Favourites and Recent characters (as Unicode codes), the look, the set and block picked last, Keep on top, and where the window was.
- `Symbol Picker.log`: anything that went wrong.

**Settings** has the look (Light, Dark or the same as Windows, which is the start setting) and a button to empty the Recent list. Nothing is ever sent anywhere.

### Data credit

The character names and blocks are in `data\`, made from the **Unicode Character Database** (`UnicodeData.txt` and `Blocks.txt`), Copyright © 1991-2026 Unicode, Inc. They are redistributed under the [Unicode License v3](data/UNICODE-LICENSE.txt), which ships with every release.

- **They aren't covered by this repo's MIT licence.** The licence covers the app's own code and files only.
- Names are from Unicode 16.0.0 and blocks from Unicode 17.0.0. CJK ideographs, Hangul syllables and the other characters whose names are only a number are left out. See [docs/unicode-data.md](docs/unicode-data.md) for how the files are made.
- Emoji are shown in black and white, the way Windows draws them in this kind of window; they paste in colour wherever colour emoji are shown.

Symbol Picker isn't connected with or endorsed by Unicode, Inc.

## 📝 Changelog

See [CHANGELOG.md](CHANGELOG.md).

## 📄 Licence

[MIT](LICENSE) for the app. Copyright (c) 2026 Jason Rhodes. The Unicode data isn't covered by it: see [Data credit](#data-credit).

Created by Jason Rhodes, built with Claude (Anthropic).
