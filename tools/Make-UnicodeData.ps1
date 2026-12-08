<#
.SYNOPSIS
    Makes the character data that Symbol Picker ships with, in data\:
    unicode-names.txt (code and name of every named character) and unicode-blocks.txt (the blocks).

.DESCRIPTION
    Not needed to run or build the app: the data files are committed. Run it again only to move
    to a newer Unicode version.

    Names come from the Unicode Character Database:
      - from UnicodeData.txt if you pass -UnicodeData (https://www.unicode.org/Public/UCD/latest/ucd/UnicodeData.txt), or
      - from Python's built-in unicodedata module (which is made from UnicodeData.txt), so nothing has to be downloaded.
    Blocks come from Blocks.txt (-Blocks; by default the copy that comes with Git for Windows' Perl).

    Left out: control characters (they have no names), private use and surrogates, and the characters
    whose names are only a number (CJK ideographs, Hangul syllables, Tangut, Khitan, Nushu), which would
    make the file five times bigger without helping anyone find a symbol.

    The data is the Unicode Consortium's, under the Unicode License v3 (data\UNICODE-LICENSE.txt),
    not this repo's MIT licence.

.EXAMPLE
    .\tools\Make-UnicodeData.ps1
.EXAMPLE
    .\tools\Make-UnicodeData.ps1 -UnicodeData C:\Temp\UnicodeData.txt -Blocks C:\Temp\Blocks.txt

.NOTES
    Copyright (c) 2026 Jason Rhodes - MIT licence (the script; see LICENSE)
#>

#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$UnicodeData,
    [string]$Blocks = 'C:\Program Files\Git\usr\share\perl5\core_perl\unicore\Blocks.txt',
    [string]$OutDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'data')
)

$ErrorActionPreference = 'Stop'
$skip = '^(CJK UNIFIED IDEOGRAPH|CJK COMPATIBILITY IDEOGRAPH|TANGUT IDEOGRAPH|TANGUT COMPONENT|KHITAN SMALL SCRIPT CHARACTER|NUSHU CHARACTER|HANGUL SYLLABLE)'
$utf8 = New-Object Text.UTF8Encoding $false
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir | Out-Null }

# --- Names -------------------------------------------------------------------
$rows = New-Object Collections.Generic.List[string]
if ($UnicodeData) {
    $version = if ((Split-Path -Leaf $UnicodeData) -match '(\d+\.\d+\.\d+)') { $Matches[1] } else { 'see unicode.org' }
    foreach ($line in [IO.File]::ReadAllLines($UnicodeData)) {
        $f = $line.Split(';')
        if ($f.Count -lt 3 -or $f[1].StartsWith('<')) { continue }   # controls, ranges, private use, surrogates
        if ($f[1] -match $skip) { continue }
        $rows.Add("$($f[0])`t$($f[1])")
    }
} else {
    $py = Get-Command python -ErrorAction SilentlyContinue
    if (-not $py) { throw 'Python not found. Install it, or pass -UnicodeData with a copy of UnicodeData.txt.' }
    $tmp = Join-Path $env:TEMP 'symbol-picker-names.py'
    @'
import sys, unicodedata, re
skip = re.compile(sys.argv[1])
out = open(sys.argv[2], 'w', encoding='utf-8', newline='\n')
print(unicodedata.unidata_version)
for cp in range(0x110000):
    n = unicodedata.name(chr(cp), '')
    if not n or skip.match(n): continue
    if unicodedata.category(chr(cp)) in ('Co', 'Cs', 'Cc'): continue
    out.write('%04X\t%s\n' % (cp, n))
out.close()
'@ | Set-Content -LiteralPath $tmp -Encoding ASCII
    $list = Join-Path $env:TEMP 'symbol-picker-names.txt'
    $version = (& $py.Source -I $tmp $skip $list | Select-Object -First 1)
    if ($LASTEXITCODE) { throw "Python stopped with code $LASTEXITCODE." }
    foreach ($l in [IO.File]::ReadAllLines($list)) { if ($l) { $rows.Add($l) } }
    Remove-Item -LiteralPath $tmp, $list -ErrorAction SilentlyContinue
}
$head = @(
    "# Symbol Picker: Unicode character names (Unicode $version), one per line: code (hex) TAB name.",
    '# Made by tools\Make-UnicodeData.ps1 from the Unicode Character Database (UnicodeData.txt).',
    '# Copyright (c) 1991-2026 Unicode, Inc. Unicode License v3: see UNICODE-LICENSE.txt. Not under the app''s MIT licence.',
    '# CJK ideographs, Hangul syllables, Tangut, Khitan and Nushu (names that are only a number) are left out.'
)
[IO.File]::WriteAllText((Join-Path $OutDir 'unicode-names.txt'), (($head + $rows) -join "`n") + "`n", $utf8)
Write-Output "unicode-names.txt: $($rows.Count) characters (Unicode $version)"

# --- Blocks ------------------------------------------------------------------
if (-not (Test-Path -LiteralPath $Blocks)) { throw "Blocks.txt not found: $Blocks" }
$bver = 'see unicode.org'
$brows = New-Object Collections.Generic.List[string]
foreach ($line in [IO.File]::ReadAllLines($Blocks)) {
    if ($line -match '^# Blocks-(\d+\.\d+\.\d+)') { $bver = $Matches[1] }
    if ($line -match '^([0-9A-F]+)\.\.([0-9A-F]+);\s*(.+)$') { $brows.Add("$($Matches[1])`t$($Matches[2])`t$($Matches[3].Trim())") }
}
$bhead = @(
    "# Symbol Picker: Unicode blocks (Unicode $bver), one per line: first code TAB last code TAB name.",
    '# Made by tools\Make-UnicodeData.ps1 from the Unicode Character Database (Blocks.txt).',
    '# Copyright (c) 1991-2026 Unicode, Inc. Unicode License v3: see UNICODE-LICENSE.txt. Not under the app''s MIT licence.'
)
[IO.File]::WriteAllText((Join-Path $OutDir 'unicode-blocks.txt'), (($bhead + $brows) -join "`n") + "`n", $utf8)
Write-Output "unicode-blocks.txt: $($brows.Count) blocks (Unicode $bver)"
