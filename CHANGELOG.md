# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), with versions numbered
`<major>.<minor>` and a two-digit minor (v1.00, v1.01 ... v1.10) to match the release folder names.

## [Unreleased]

## [1.03] - 2026-12-27

### Changed
- **Help** has a new look, like Download Queue Board's: buttons along the top for each topic (Getting started, Finding and keeping and More), a big title for the page, headings in the app's colour, and lists with bullets and numbers so the steps are easier to follow. The wording is the same, just grouped into pages.

## [1.02] - 2026-12-26

### Changed
- Tidied the code: the few places where the app deliberately lets a small problem pass (for example when Windows has no light/dark setting to read) now say why. Nothing you see changes.
- Easier-to-see scrollbars in the light look: the scrollbar handle is darker, so it stands out from the page. The dark look is unchanged.

## [1.01] - 2026-12-25
### Changed
- **Help** now names every button: Add to string, Copy code, Copy HTML and Empty the Recent list.

## [1.00] - 2026-12-08
First release.

### Added
- Sets of characters that aren't on a UK keyboard: Popular, Currency, Maths, Arrows, Punctuation, Legal and marks, Accented letters (Welsh ŵ and ŷ included), Greek, Music, Shapes and ticks, Numbers (circled and Roman), Weather and more, Box drawing, Super and subscript, and Emoji (drawn with Segoe UI Emoji).
- All characters: every named Unicode character the fonts on the PC can draw (about 22,000 on Windows 11), with a block list. Characters the fonts can't draw are left out of every set, worked out in the background as the app starts.
- Click a character to copy it ("Copied £" at the bottom); double-click to add it to the Build a string box, which has Copy and Clear.
- The character on the right, large, with its Unicode name, block, code (U+00A3), HTML entity (&pound; and &#163;) and Alt code (Alt+0163, and the older Alt+156), shown as you point at characters.
- Right-click: Copy, Copy the code, Copy the HTML entity, Add to the string, Add to or Remove from Favourites.
- Find (with a Clear button, Ctrl+F) by name, code (00A3, U+2192), HTML entity, Alt code (alt 0163) or the character itself.
- Favourites, and Recent (the last 40 copied), kept in %APPDATA%\Symbol Picker\settings.json with the window's size and place.
- Keep on top, so the window stays above the program you're typing in.
- Light, dark or the same as Windows (the start setting), slim scroll bars, Help (F1) and About.
- Unicode names and blocks from the Unicode Character Database built in (Unicode License v3), made by tools\Make-UnicodeData.ps1, so no internet is needed.
