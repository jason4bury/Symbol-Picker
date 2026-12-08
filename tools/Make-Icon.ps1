<#
.SYNOPSIS
    Draws Symbol Picker's icon: a white Omega on a solid rounded tile in the app's colour.

.DESCRIPTION
    Writes assets\Symbol-Picker.ico (16, 20, 24, 32, 40, 48, 64 and 256 pixels, each drawn at its own
    size so small ones stay sharp) and assets\Symbol-Picker.png (256 pixels, for the README and About box).
    The tile fills the whole square, so the taskbar icon is full size and solid. Run it again with
    -Colour when the app's colour changes ($script:AccentColour in src\Symbol-Picker.ps1).

.EXAMPLE
    .\tools\Make-Icon.ps1 -Colour '#2E6B3F'

.NOTES
    Copyright (c) 2026 Jason Rhodes - MIT licence (see LICENSE)
#>

#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidatePattern('^#[0-9A-Fa-f]{6}$')][string]$Colour = '#2E6B3F',
    [string]$OutDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'assets')
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function New-IconImage([int]$Size) {
    $bmp = New-Object Drawing.Bitmap $Size, $Size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([Drawing.Color]::Transparent)
    # The tile: the whole square, rounded corners (less rounded when tiny, so the corners stay filled).
    $r = if ($Size -le 24) { $Size * 0.16 } else { $Size * 0.2 }
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $d = 2 * $r; $w = $Size
    $path.AddArc(0, 0, $d, $d, 180, 90); $path.AddArc($w - $d, 0, $d, $d, 270, 90)
    $path.AddArc($w - $d, $w - $d, $d, $d, 0, 90); $path.AddArc(0, $w - $d, $d, $d, 90, 90); $path.CloseFigure()
    $base = [Drawing.ColorTranslator]::FromHtml($Colour)
    $top = [Drawing.Color]::FromArgb(255, [Math]::Min(255, $base.R + 26), [Math]::Min(255, $base.G + 26), [Math]::Min(255, $base.B + 26))
    $brush = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.RectangleF 0, 0, $Size, $Size), $top, $base, 90.0
    $g.FillPath($brush, $path)
    # The Omega, as large as fits: about 72% of the tile's height (more when tiny, so it reads at 16 px).
    $glyph = New-Object Drawing.Drawing2D.GraphicsPath
    $font = New-Object Drawing.FontFamily 'Segoe UI'
    $glyph.AddString([string][char]0x03A9, $font, [int][Drawing.FontStyle]::Bold, 100, (New-Object Drawing.PointF 0, 0), [Drawing.StringFormat]::GenericTypographic)
    $b = $glyph.GetBounds()
    $want = if ($Size -le 20) { 0.78 } elseif ($Size -le 32) { 0.74 } else { 0.66 }
    $scale = ($Size * $want) / [Math]::Max($b.Width, $b.Height)
    $m = New-Object Drawing.Drawing2D.Matrix
    $m.Translate($Size / 2, $Size / 2)
    $m.Scale($scale, $scale)
    $m.Translate(-($b.X + $b.Width / 2), -($b.Y + $b.Height / 2))
    $glyph.Transform($m)
    $g.FillPath([Drawing.Brushes]::White, $glyph)
    $g.Dispose()
    return $bmp
}

$sizes = 16, 20, 24, 32, 40, 48, 64, 256
$pngs = foreach ($s in $sizes) {
    $img = New-IconImage $s
    $ms = New-Object IO.MemoryStream
    $img.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    if ($s -eq 256) { $img.Save((Join-Path $OutDir 'Symbol-Picker.png'), [Drawing.Imaging.ImageFormat]::Png) }
    $img.Dispose()
    , $ms.ToArray()
}
# An .ico with a PNG for every size (Windows Vista and later read these).
$out = New-Object IO.MemoryStream
$bw = New-Object IO.BinaryWriter $out
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $len = $pngs[$i].Length
    $bw.Write([byte]($s % 256)); $bw.Write([byte]($s % 256)); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$len); $bw.Write([uint32]$offset)
    $offset += $len
}
foreach ($p in $pngs) { $bw.Write($p) }
$bw.Flush()
[IO.File]::WriteAllBytes((Join-Path $OutDir 'Symbol-Picker.ico'), $out.ToArray())
Write-Output "Symbol-Picker.ico ($($sizes -join ', ') px) and Symbol-Picker.png in $OutDir, colour $Colour"
