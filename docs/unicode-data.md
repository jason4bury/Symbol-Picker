# Unicode data in Symbol Picker

Symbol Picker shows each character's Unicode name and block without needing the internet. Those come from the **Unicode Character Database** (UCD), published by Unicode, Inc. at <https://www.unicode.org/ucd/>.

## The files

| File | What it holds | Made from |
| --- | --- | --- |
| `data/unicode-names.txt` | Code (hex), a tab, and the character's name, one per line: 37,364 characters, Unicode 16.0.0 | `UnicodeData.txt` (through Python's built-in `unicodedata` module, which is made from it) |
| `data/unicode-blocks.txt` | First code, last code and name of each block: 346 blocks, Unicode 17.0.0 | `Blocks.txt` |
| `data/UNICODE-LICENSE.txt` | The Unicode License v3 | unicode.org |

Left out on purpose: control characters (they have no names), private-use characters and surrogates, and the characters whose names are only a number (CJK ideographs, Hangul syllables, Tangut, Khitan and Nushu). Those would make the file about five times bigger without helping anyone find a symbol.

## Licence

The data is **not** covered by this repo's MIT licence. It is Copyright © 1991-2026 Unicode, Inc. and is used and redistributed under the [Unicode License v3](../data/UNICODE-LICENSE.txt), which allows copying and redistribution as long as the copyright and permission notice goes with it. The licence file ships in every release, in `data\`.

Unicode and the Unicode Logo are registered trademarks of Unicode, Inc. Symbol Picker isn't connected with or endorsed by Unicode, Inc.

## Making the files again

Only needed to move to a newer Unicode version. From the repo folder:

```powershell
.\tools\Make-UnicodeData.ps1
```

With no options it uses the Python on the PC for the names and the `Blocks.txt` that comes with Git for Windows. To use the official files instead, download `UnicodeData.txt` and `Blocks.txt` from <https://www.unicode.org/Public/UCD/latest/ucd/> and run:

```powershell
.\tools\Make-UnicodeData.ps1 -UnicodeData C:\Temp\UnicodeData.txt -Blocks C:\Temp\Blocks.txt
```

## What else the app works out itself

- **Which characters can be shown**: from the fonts installed on the PC (Segoe UI, Segoe UI Symbol, Segoe UI Emoji and the other Windows fonts listed in the script), checked in the background each time the app starts.
- **HTML entities**: the HTML 4 named entities plus a few common HTML5 ones (such as `&check;` and `&starf;`), listed in the script; every character also gets its number form (`&#163;`).
- **Alt codes**: the Windows ones (Alt+0nnn, code page 1252) and the older DOS ones (Alt+nnn, code page 437), worked out from Windows' own code pages.
