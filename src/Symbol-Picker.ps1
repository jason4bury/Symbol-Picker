<#
.SYNOPSIS
    Symbol Picker - Find and copy the symbols and special characters that are hard to type on a UK keyboard.

.DESCRIPTION
    PowerShell/WPF tool for finding and copying symbols and special characters.

    Sets of characters on the left (Popular, Currency, Maths, Arrows, Punctuation, Legal and marks,
    Accented letters, Greek, Music, Shapes and ticks, Numbers, Weather and more, Box drawing,
    Super and subscript, Emoji), your Favourites and Recent, and All characters (every named
    Unicode character your fonts can show, by block). Click a character to copy it; double-click to add
    it to the Build a string box. Each character's name, Unicode code, HTML entity and Alt code are
    shown beside the grid. Find looks in names, codes and the characters themselves. No internet needed.

    Project layout (house style):
        <project>\Source\               the git repo (this script is in Source\src\)
        <project>\Source\assets\        icon (.ico) and logo (.png)
        <project>\Source\data\          Unicode names and blocks (Unicode License v3, not MIT; see README)
        <project>\Source\tools\         Make-UnicodeData.ps1 and Make-Icon.ps1 (not part of the release)
        <project>\Builds\               "Symbol Picker v<version>\" release folders, their zips and
                                        "Symbol Picker.lnk", made by Build.cmd (no exe)
    Settings, favourites and recent: %APPDATA%\Symbol Picker

.NOTES
    Author:    Jason Rhodes
    Copyright: (c) 2026 Jason Rhodes - MIT licence (see LICENSE)
    Data:      character names and blocks from the Unicode Character Database, (c) Unicode, Inc.,
               Unicode License v3 (data\UNICODE-LICENSE.txt). Not covered by the MIT licence.
    Version:   see $script:AppVersion below and CHANGELOG.md
    Runs in Windows PowerShell 5.1 on an STA thread (WPF needs it).
#>

#Requires -Version 5.1

$ErrorActionPreference = 'Stop'

# The version lives here and in CHANGELOG.md; Build.cmd stops if they disagree.
# Two-digit minor: 1.00, 1.01 ... 1.10. The release folder is "Symbol Picker v<version>".
$script:AppName     = 'Symbol Picker'
$script:AppVersion  = '1.03'
$script:Description = 'PowerShell/WPF tool for finding and copying symbols and special characters'
$script:Copyright   = 'Copyright (c) 2026 Jason Rhodes'
$script:RepoUrl     = 'https://github.com/jason4bury/Symbol-Picker'
$script:IsPrivate   = $false   # private tools keep their data in <project>\Data, inside the vault
$script:AppId       = 'jason4bury.Symbol-Picker'   # taskbar ID; the shortcut made by New-SymbolPickerShortcut.ps1 uses the same one

# The app's one colour, fixed at build time (no colour setting in the app). Change it here only;
# the light and dark shades are worked out from it. tools\Make-Icon.ps1 -Colour draws the icon to match.
$script:AccentColour = '#2E6B3F'   # Forest (chosen at build time; no colour setting in the app)
if ($env:SP_PREVIEW_ACCENT -match '^#[0-9A-Fa-f]{6}$') { $script:AccentColour = $env:SP_PREVIEW_ACCENT }   # only for making colour previews

# ---------------------------------------------------------------------------
#  Where is everything? No exe: this script runs from Source\src\ (while
#  developing) or from a release folder, Builds\Symbol Picker v<version>\ (or
#  wherever the release zip was unpacked), with assets\ and data\ beside it.
# ---------------------------------------------------------------------------
# WPF needs an STA thread. Started any other way, restart in Windows PowerShell with -STA.
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    Start-Process -FilePath $ps -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"")
    return
}

# One taskbar button with the tool's own icon (not PowerShell's), and pinning it pins the tool.
try {
    Add-Type -Namespace 'HomeTool' -Name 'Shell' -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string appId);'
    [void][HomeTool.Shell]::SetCurrentProcessExplicitAppUserModelID($script:AppId)
} catch { Write-Verbose "No taskbar ID: $($_.Exception.Message)" }

$script:ProgramDir = Split-Path -Parent $PSCommandPath
function Find-Beside([string]$Name) {
    <# A folder beside the script (release folder) or one up from it (Source\src while developing). #>
    $hit = @((Join-Path $script:ProgramDir $Name), (Join-Path (Split-Path -Parent $script:ProgramDir) $Name)) |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($hit) { return $hit }
    return (Join-Path $script:ProgramDir $Name)
}
$script:AssetsDir = Find-Beside 'assets'
$script:UcdDir    = Find-Beside 'data'

function Get-DataDir {
    <# Public tools: %APPDATA%\<App Name>. Never inside Source\ (keeps personal data out of git) or a
       release folder (each version has its own). SP_DATA_DIR overrides it (for tests). #>
    if ($env:SP_DATA_DIR) { return $env:SP_DATA_DIR }
    if (-not $script:IsPrivate) { return (Join-Path $env:APPDATA $script:AppName) }
    $up = Split-Path -Parent $script:ProgramDir
    if (@('Source', 'Builds') -contains (Split-Path -Leaf $up)) { return (Join-Path (Split-Path -Parent $up) 'Data') }
    return (Join-Path $script:ProgramDir 'Data')
}
$script:DataDir      = Get-DataDir
$script:SettingsPath = Join-Path $script:DataDir 'settings.json'
$script:LogPath      = Join-Path $script:DataDir "$($script:AppName).log"
if (-not (Test-Path -LiteralPath $script:DataDir)) { New-Item -ItemType Directory -Path $script:DataDir -Force | Out-Null }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml, System.Windows.Forms

# ---------------------------------------------------------------------------
#  Small helpers
# ---------------------------------------------------------------------------
function Write-AppLog {
    param([string]$Message)
    try { Add-Content -LiteralPath $script:LogPath -Value ('{0}  {1}' -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'), $Message) -Encoding UTF8 }
    catch { Write-Verbose "Couldn't write the log: $($_.Exception.Message)" }
}

function Get-AssetImage {
    <# A frozen image for a WPF Image or window Icon, or $null if the asset is missing. #>
    param([string]$Name)
    $path = Join-Path $script:AssetsDir $Name
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    if ($Name -like '*.ico') { return [Windows.Media.Imaging.BitmapFrame]::Create((New-Object IO.MemoryStream (, [IO.File]::ReadAllBytes($path))), 'None', 'OnLoad') }   # every size of the .ico, so the taskbar and title bar get a sharp, full-size icon
    $img = New-Object Windows.Media.Imaging.BitmapImage
    $img.BeginInit()
    $img.StreamSource = New-Object IO.MemoryStream (, [IO.File]::ReadAllBytes($path))
    $img.CacheOption = 'OnLoad'
    $img.EndInit(); $img.Freeze()
    return $img
}

function Get-AppSetting {
    <# Settings from settings.json in the data folder, with the defaults for anything unset.
       Favourites and Recent are lists of character codes (hex), newest first for Recent. #>
    $s = [ordered]@{
        Look       = 'System'   # Light, Dark or System (the same as Windows)
        Category   = 'Popular'  # the set picked last time
        OnTop      = 'False'    # keep the window on top of other windows
        Block      = ''         # the block picked in All characters
        Window     = ''         # where the window was last: left,top,width,height,maximised
        Favourites = [string[]]@()
        Recent     = [string[]]@()
    }
    if (Test-Path -LiteralPath $script:SettingsPath) {
        try {
            $j = Get-Content -LiteralPath $script:SettingsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) {
                if (-not $s.Contains($p.Name)) { continue }
                if ($p.Name -in 'Favourites', 'Recent') { $s[$p.Name] = [string[]]@(@($p.Value) | Where-Object { "$_" -match '^[0-9A-Fa-f]{2,6}$' } | ForEach-Object { "$_".ToUpperInvariant() }) }
                else { $s[$p.Name] = [string]$p.Value }
            }
        } catch { Write-AppLog "settings.json couldn't be read: $($_.Exception.Message)" }
    }
    return $s
}

function Save-AppSetting {
    try { ConvertTo-Json -InputObject ([pscustomobject]$script:Settings) -Depth 3 | Set-Content -LiteralPath $script:SettingsPath -Encoding UTF8 }
    catch { Write-AppLog "settings.json couldn't be saved: $($_.Exception.Message)" }
}

# ---------------------------------------------------------------------------
#  Look: Light, Dark or System (follow Windows, the default), used from the next start.
#  The colour is $script:AccentColour at the top; there is no colour setting.
# ---------------------------------------------------------------------------
$script:Settings = Get-AppSetting
function Test-DarkLook {
    switch ($script:Settings.Look) {
        'Dark' { return $true }
        'Light' { return $false }
        default {
            try { return ([int](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme -eq 0) }
            catch { return $false }  # no theme setting in the registry: use the light look
        }
    }
}
$script:Dark = Test-DarkLook
function Get-Mix([string]$A, [string]$B, [double]$Part) {
    <# Colour A mixed with colour B: Part 0 is all B, 1 is all A. #>
    $ca = [Windows.Media.ColorConverter]::ConvertFromString($A); $cb = [Windows.Media.ColorConverter]::ConvertFromString($B)
    $m = { param($x, $y) [byte][Math]::Round($x * $Part + $y * (1 - $Part)) }
    return '#{0:X2}{1:X2}{2:X2}' -f (& $m $ca.R $cb.R), (& $m $ca.G $cb.G), (& $m $ca.B $cb.B)
}
$tint = if ($script:Dark) {
    @{ Accent = (Get-Mix $script:AccentColour '#FFFFFF' 0.55); Select = (Get-Mix $script:AccentColour '#121418' 0.45); Hover = (Get-Mix $script:AccentColour '#121418' 0.22); Band = (Get-Mix $script:AccentColour '#121418' 0.16) }
} else {
    @{ Accent = $script:AccentColour; Select = (Get-Mix $script:AccentColour '#FFFFFF' 0.16); Hover = (Get-Mix $script:AccentColour '#FFFFFF' 0.07); Band = (Get-Mix $script:AccentColour '#FFFFFF' 0.12) }
}
$script:Palette = if ($script:Dark) {
    @{ Page = '#121418'; Card = '#1A1D23'; Line = '#2C313A'; ScrollThumb = '#2C313A'; Ink = '#E6E9EF'; Soft = '#9AA2B1'; AccentInk = '#FFFFFF'
       Field = '#101216'; Good = '#4CC38A'; Warn = '#E8A93E'; Bad = '#F07178'; Gold = '#F2B33D' }
} else {
    @{ Page = '#F4F5F8'; Card = '#FFFFFF'; Line = '#D9DCE4'; ScrollThumb = '#868C99'; Ink = '#1B1F27'; Soft = '#5A6170'; AccentInk = '#FFFFFF'
       Field = '#FFFFFF'; Good = '#1E8A57'; Warn = '#9A5B00'; Bad = '#B3261E'; Gold = '#B7791F' }
}
foreach ($k in $tint.Keys) { $script:Palette[$k] = $tint[$k] }
$script:Palette['Fill'] = $script:AccentColour   # buttons and ticks: the full colour in both looks, so white text on it stays readable
$script:BrushConv = New-Object Windows.Media.BrushConverter
function Get-Brush([string]$Key) { return $script:BrushConv.ConvertFromString($script:Palette[$Key]) }

# The fonts characters are drawn with, in order: Windows uses the next one when a font hasn't got a character.
# The same list decides which characters "this PC can show".
$script:Fonts = @('Segoe UI', 'Segoe UI Symbol', 'Segoe UI Emoji', 'Segoe UI Historic', 'Cambria Math', 'Nirmala UI', 'Ebrima', 'Gadugi',
    'Leelawadee UI', 'Malgun Gothic', 'Microsoft YaHei UI', 'Yu Gothic UI', 'Javanese Text', 'Mongolian Baiti', 'Myanmar Text',
    'Microsoft Himalaya', 'Microsoft Tai Le', 'Microsoft New Tai Lue', 'Microsoft Yi Baiti', 'Sylfaen', 'Arial', 'Times New Roman')
$script:FontList  = $script:Fonts -join ', '
$script:EmojiList = 'Segoe UI Emoji, ' + $script:FontList   # the Emoji set is drawn with Segoe UI Emoji first
$script:Palette['Glyphs'] = $script:FontList

function Set-TitleBar([Windows.Window]$Window) {
    <# A dark title bar in the dark look (Windows 10 20H1 and later; older Windows ignores it). #>
    if (-not $script:Dark) { return }
    try {
        if (-not ('SpDwm' -as [type])) { Add-Type -Namespace '' -Name 'SpDwm' -MemberDefinition '[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(System.IntPtr h, int a, ref int v, int s);' }
        $h = (New-Object Windows.Interop.WindowInteropHelper $Window).EnsureHandle()
        $on = 1; [void][SpDwm]::DwmSetWindowAttribute($h, 20, [ref]$on, 4)
    } catch { Write-Verbose 'no dark title bar' }
}

function Expand-Xaml([string]$Xaml) {
    <# Puts the look's colours into a window's XAML ({Page}, {Ink} ...) and the shared styles in place of STYLES. #>
    $Xaml = $Xaml.Replace('STYLES', $script:Styles)
    foreach ($k in $script:Palette.Keys) { $Xaml = $Xaml.Replace("{$k}", $script:Palette[$k]) }
    return $Xaml
}

function New-XamlWindow {
    param([Parameter(Mandatory)][string]$Xaml, [Windows.Window]$Owner)
    $w = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml](Expand-Xaml $Xaml))))
    if ($Owner) { $w.Owner = $Owner; $w.Icon = $Owner.Icon; $w.Topmost = $Owner.Topmost }
    elseif ($script:AppIcon) { $w.Icon = $script:AppIcon }
    $w.Add_SourceInitialized({ Set-TitleBar $this })
    return $w
}
$script:AppIcon = Get-AssetImage 'Symbol-Picker.ico'

# Shared styles: rounded buttons (normal and accent), slim scroll bars (as the Home Launcher's), text
# boxes, tick boxes, round choice buttons, drop-down lists, list rows and menus.
$script:Styles = @'
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Background" Value="{Card}"/><Setter Property="BorderBrush" Value="{Line}"/>
      <Setter Property="Padding" Value="14,6"/><Setter Property="Margin" Value="0,0,8,0"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}" RenderTransformOrigin="0.5,0.5">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{Hover}"/></Trigger>
          <Trigger Property="IsPressed" Value="True">
            <Setter TargetName="B" Property="Background" Value="{Select}"/><Setter TargetName="B" Property="BorderBrush" Value="{Accent}"/>
            <Setter TargetName="B" Property="RenderTransform"><Setter.Value><ScaleTransform ScaleX="0.96" ScaleY="0.96"/></Setter.Value></Setter>
          </Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Accent" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="{Fill}"/><Setter Property="Foreground" Value="{AccentInk}"/><Setter Property="BorderBrush" Value="{Fill}"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderThickness="0" CornerRadius="6" Padding="{TemplateBinding Padding}" RenderTransformOrigin="0.5,0.5">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.88"/></Trigger>
          <Trigger Property="IsPressed" Value="True">
            <Setter TargetName="B" Property="Opacity" Value="0.7"/>
            <Setter TargetName="B" Property="RenderTransform"><Setter.Value><ScaleTransform ScaleX="0.96" ScaleY="0.96"/></Setter.Value></Setter>
          </Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.45"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Small" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Padding" Value="9,4"/><Setter Property="Margin" Value="0,0,6,0"/><Setter Property="FontSize" Value="13"/>
    </Style>
    <Style x:Key="BuThumb" TargetType="Thumb">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Thumb">
        <Border x:Name="T" CornerRadius="4" Background="{ScrollThumb}"/>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="T" Property="Background" Value="{Soft}"/></Trigger>
          <Trigger Property="IsDragging" Value="True"><Setter TargetName="T" Property="Background" Value="{Accent}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="BuPage" TargetType="RepeatButton">
      <Setter Property="Focusable" Value="False"/><Setter Property="IsTabStop" Value="False"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RepeatButton"><Border Background="Transparent"/></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Vertical">
          <Setter Property="Width" Value="12"/><Setter Property="MinWidth" Value="12"/>
          <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True" Width="6" HorizontalAlignment="Center" Margin="0,3">
                <Track.DecreaseRepeatButton><RepeatButton Style="{StaticResource BuPage}" Command="ScrollBar.PageUpCommand"/></Track.DecreaseRepeatButton>
                <Track.Thumb><Thumb Style="{StaticResource BuThumb}"/></Track.Thumb>
                <Track.IncreaseRepeatButton><RepeatButton Style="{StaticResource BuPage}" Command="ScrollBar.PageDownCommand"/></Track.IncreaseRepeatButton>
              </Track>
            </Grid>
            <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="PART_Track" Property="Width" Value="9"/></Trigger></ControlTemplate.Triggers>
          </ControlTemplate></Setter.Value></Setter>
        </Trigger>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Height" Value="12"/><Setter Property="MinHeight" Value="12"/>
          <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" Height="6" VerticalAlignment="Center" Margin="3,0">
                <Track.DecreaseRepeatButton><RepeatButton Style="{StaticResource BuPage}" Command="ScrollBar.PageLeftCommand"/></Track.DecreaseRepeatButton>
                <Track.Thumb><Thumb Style="{StaticResource BuThumb}"/></Track.Thumb>
                <Track.IncreaseRepeatButton><RepeatButton Style="{StaticResource BuPage}" Command="ScrollBar.PageRightCommand"/></Track.IncreaseRepeatButton>
              </Track>
            </Grid>
            <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="PART_Track" Property="Height" Value="9"/></Trigger></ControlTemplate.Triggers>
          </ControlTemplate></Setter.Value></Setter>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="{Field}"/><Setter Property="Foreground" Value="{Ink}"/><Setter Property="BorderBrush" Value="{Line}"/>
      <Setter Property="CaretBrush" Value="{Ink}"/><Setter Property="Padding" Value="8,0"/><Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TextBox">
        <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6">
          <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="{TemplateBinding VerticalContentAlignment}"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{Accent}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Margin" Value="0,8,0,0"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
        <StackPanel Orientation="Horizontal" Background="Transparent">
          <Border x:Name="Box" Width="18" Height="18" CornerRadius="4" Background="{Field}" BorderBrush="{Line}" BorderThickness="1" VerticalAlignment="Center">
            <TextBlock x:Name="Tick" Text="&#xE73E;" FontFamily="Segoe MDL2 Assets" FontSize="11" Foreground="{AccentInk}" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
          </Border>
          <ContentPresenter Margin="10,0,0,0" VerticalAlignment="Center"/>
        </StackPanel>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Box" Property="BorderBrush" Value="{Accent}"/></Trigger>
          <Trigger Property="IsChecked" Value="True">
            <Setter TargetName="Box" Property="Background" Value="{Fill}"/><Setter TargetName="Box" Property="BorderBrush" Value="{Fill}"/>
            <Setter TargetName="Tick" Property="Visibility" Value="Visible"/>
          </Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="ComboToggle" TargetType="ToggleButton">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ToggleButton">
        <Border x:Name="B" Background="{Field}" BorderBrush="{Line}" BorderThickness="1" CornerRadius="6">
          <TextBlock Text="&#xE70D;" FontFamily="Segoe MDL2 Assets" FontSize="10" Foreground="{Soft}" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,0"/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="BorderBrush" Value="{Accent}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Height" Value="32"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox">
        <Grid>
          <ToggleButton Style="{StaticResource ComboToggle}" Focusable="False" ClickMode="Press"
                        IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"/>
          <ContentPresenter Content="{TemplateBinding SelectionBoxItem}" Margin="10,0,32,0" VerticalAlignment="Center" IsHitTestVisible="False"/>
          <Popup IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
            <Border Background="{Card}" BorderBrush="{Line}" BorderThickness="1" CornerRadius="6" Padding="4" Margin="0,4,0,0"
                    MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}">
              <ScrollViewer MaxHeight="420" VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer>
            </Border>
          </Popup>
        </Grid>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ComboBoxItem">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBoxItem">
        <Border x:Name="B" Background="Transparent" Padding="10,7" CornerRadius="4"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="B" Property="Background" Value="{Hover}"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="B" Property="Background" Value="{Select}"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ListBoxItem">
      <Setter Property="Padding" Value="0"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Foreground" Value="{Ink}"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
        <Border x:Name="B" Background="Transparent" Padding="10,6" CornerRadius="6" Margin="0,0,0,2"><ContentPresenter/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{Hover}"/></Trigger>
          <Trigger Property="IsSelected" Value="True"><Setter TargetName="B" Property="Background" Value="{Select}"/></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="ContextMenu">
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ContextMenu">
        <Border Background="{Card}" BorderBrush="{Line}" BorderThickness="1" CornerRadius="6" Padding="4"><StackPanel IsItemsHost="True"/></Border>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="MenuItem">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem">
        <Border x:Name="B" Background="Transparent" Padding="12,7" CornerRadius="4"><ContentPresenter ContentSource="Header"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsHighlighted" Value="True"><Setter TargetName="B" Property="Background" Value="{Hover}"/></Trigger>
          <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.5"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="{Card}"/><Setter Property="BorderBrush" Value="{Line}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="8"/>
    </Style>
    <Style TargetType="RadioButton">
      <Setter Property="Foreground" Value="{Ink}"/><Setter Property="Margin" Value="0,8,0,0"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
        <StackPanel Orientation="Horizontal" Background="Transparent">
          <Border x:Name="Ring" Width="18" Height="18" CornerRadius="9" Background="{Field}" BorderBrush="{Line}" BorderThickness="1" VerticalAlignment="Center">
            <Ellipse x:Name="Dot" Width="8" Height="8" Fill="{AccentInk}" Visibility="Collapsed"/>
          </Border>
          <ContentPresenter Margin="10,0,0,0" VerticalAlignment="Center"/>
        </StackPanel>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Ring" Property="BorderBrush" Value="{Accent}"/></Trigger>
          <Trigger Property="IsChecked" Value="True">
            <Setter TargetName="Ring" Property="Background" Value="{Fill}"/><Setter TargetName="Ring" Property="BorderBrush" Value="{Fill}"/>
            <Setter TargetName="Dot" Property="Visibility" Value="Visible"/>
          </Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Section" TargetType="TextBlock">
      <Setter Property="FontSize" Value="13"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Foreground" Value="{Accent}"/><Setter Property="Margin" Value="0,18,0,6"/>
    </Style>
'@

#region MESSAGES
# ---------------------------------------------------------------------------
#  Messages and questions in the app's own look (not Windows' grey MessageBox)
# ---------------------------------------------------------------------------
$script:MessageXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        SizeToContent="Height" Width="500" ResizeMode="NoResize" ShowInTaskbar="False" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" FontSize="14" Background="{Card}" Foreground="{Ink}">
  <Window.Resources>
STYLES
  </Window.Resources>
  <StackPanel Margin="22,18,22,16">
    <TextBlock x:Name="MsgText" TextWrapping="Wrap" LineHeight="21"/>
    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
      <Button x:Name="MsgYes" Style="{StaticResource Accent}" MinWidth="84" IsDefault="True"/>
      <Button x:Name="MsgNo" MinWidth="84" Margin="0" IsCancel="True"/>
    </StackPanel>
  </StackPanel>
</Window>
'@

function Show-AppMessage {
    <# A message, or a question (with -NoText: $true for the first button). #>
    param([Parameter(Mandatory)][string]$Text, [string]$Title = $script:AppName, [string]$YesText = 'OK', [string]$NoText,
          [Windows.Window]$Owner = $script:Window)
    $w = New-XamlWindow $script:MessageXaml $Owner
    if (-not $Owner) { $w.WindowStartupLocation = 'CenterScreen' }
    $w.Title = $Title
    $w.FindName('MsgText').Text = $Text
    $yes = $w.FindName('MsgYes'); $no = $w.FindName('MsgNo')
    $yes.Content = $YesText
    if ($NoText) { $no.Content = $NoText } else { $no.Visibility = 'Collapsed'; $yes.Margin = '0'; $yes.IsCancel = $true }
    $script:MsgAnswer = $false
    $yes.Add_Click({ $script:MsgAnswer = $true; [Windows.Window]::GetWindow($this).Close() })
    $no.Add_Click({ [Windows.Window]::GetWindow($this).Close() })
    [void]$w.ShowDialog()
    return $script:MsgAnswer
}
#endregion MESSAGES

$script:DataCredit = 'Character names and blocks: the Unicode Character Database, copyright (c) 1991-2026 Unicode, Inc., under the Unicode License v3 (data\UNICODE-LICENSE.txt). They aren''t covered by this app''s MIT licence.'

#region ABOUT-BOX
# ---------------------------------------------------------------------------
#  About box (house style): logo, name, version, the one-line description,
#  the copyright and MIT licence, the repo link and where settings live.
# ---------------------------------------------------------------------------
$script:AboutXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        SizeToContent="WidthAndHeight" ResizeMode="NoResize" ShowInTaskbar="False" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" FontSize="13" Background="{Card}" Foreground="{Ink}">
  <Window.Resources>
STYLES
  </Window.Resources>
  <StackPanel Margin="22" MaxWidth="480">
    <StackPanel Orientation="Horizontal">
      <Image x:Name="AboutLogo" Width="64" Height="64" Margin="0,0,16,0" RenderOptions.BitmapScalingMode="HighQuality"/>
      <StackPanel VerticalAlignment="Center">
        <TextBlock x:Name="AboutName" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/>
        <TextBlock x:Name="AboutVersion" Foreground="{Soft}"/>
      </StackPanel>
    </StackPanel>
    <TextBlock x:Name="AboutDescription" TextWrapping="Wrap" Margin="0,14,0,0"/>
    <TextBlock x:Name="AboutList" TextWrapping="Wrap" Margin="0,10,0,0" Foreground="{Soft}"/>
    <TextBlock x:Name="AboutData" TextWrapping="Wrap" Margin="0,10,0,0" Foreground="{Soft}"/>
    <TextBlock Margin="0,10,0,0"><Hyperlink x:Name="AboutRepo" Foreground="{Accent}"><Run x:Name="AboutRepoText"/></Hyperlink></TextBlock>
    <TextBlock x:Name="AboutCopyright" Margin="0,4,0,0" Foreground="{Soft}"/>
    <Button x:Name="AboutClose" Content="Close" HorizontalAlignment="Right" MinWidth="80" Margin="0,16,0,0" IsDefault="True" IsCancel="True"/>
  </StackPanel>
</Window>
'@

function Show-About {
    param([Windows.Window]$Owner)
    $w = New-XamlWindow $script:AboutXaml $Owner
    $w.Title = "About $script:AppName"
    $w.FindName('AboutLogo').Source       = Get-AssetImage 'Symbol-Picker.png'
    $w.FindName('AboutName').Text         = $script:AppName
    $w.FindName('AboutVersion').Text      = "Version $script:AppVersion"
    $w.FindName('AboutDescription').Text  = $script:Description
    $w.FindName('AboutList').Text         = $script:DataCredit
    $w.FindName('AboutData').Text         = "Your favourites and settings: $script:DataDir"
    $w.FindName('AboutRepoText').Text     = $script:RepoUrl
    $w.FindName('AboutRepo').NavigateUri  = [Uri]$script:RepoUrl
    $w.FindName('AboutRepo').Add_RequestNavigate({ param($s, $e) Start-Process $e.Uri.AbsoluteUri; $e.Handled = $true })
    $w.FindName('AboutCopyright').Text    = "$script:Copyright  " + [char]0x00B7 + '  MIT licence (the app, not the Unicode data)'
    $w.FindName('AboutClose').Add_Click({ [Windows.Window]::GetWindow($this).Close() })
    [void]$w.ShowDialog()
}
#endregion ABOUT-BOX

# ---------------------------------------------------------------------------
#  Help
# ---------------------------------------------------------------------------
$script:HelpText = @'
=== Getting started
## What it does
Symbol Picker finds the characters that aren't on a UK keyboard, such as the euro sign, a degree sign, a tick, an arrow, an accented letter or a fraction, and puts them on the clipboard so you can paste them anywhere with Ctrl+V. Nothing is needed from the internet.
## Picking a character
Pick a set on the left: Popular, Favourites, Recent, then Currency, Maths, Arrows, Punctuation (dashes, quotes, bullets and marks), Legal and marks, Accented letters, Greek, Music, Shapes and ticks, Numbers (circled and Roman), Weather and more, Box drawing, Super and subscript, Emoji, and All characters.
- Click a character to copy it. The line at the bottom says what was copied, for example Copied £. Then paste it where you want it with Ctrl+V.
- Point at a character to see it large on the right, with its name, its Unicode code (such as U+00A3), its HTML entity (such as &pound; and &#163;) and its Alt code if it has one. Click a character to keep it there.
- The buttons under the big character work on that character: Copy copies it, Add to string adds it to the Build a string box, Copy code copies its Unicode code (U+00A3) and Copy HTML copies its HTML entity (&pound;).
- You can also use the keyboard: Tab to the grid, then the arrow keys move between characters and Enter copies the one you're on.
## Right-click
Right-click a character for Copy, Copy the code (U+00A3), Copy the HTML entity (&pound;), Add to the string, and Add to or Remove from Favourites.

=== Finding and keeping
## Find
Type in Find (Ctrl+F) to look through every character:
- by name (pound, arrow, smiling face, e acute; everyday words such as tick, cross and umlaut work too),
- by code (00A3 or U+2192),
- by HTML entity (&pound; or &#163;),
- by Alt code (alt 0163),
- or paste a character itself to see what it is.
Clear empties the box and goes back to the set you were in. Find shows the first 1,500 it finds; type more words to narrow it down.
## Build a string
Double-click a character to add it to the Build a string box at the bottom (a double-click copies it as well). Add as many as you like, type in the box too, then click Copy to copy the lot. Clear empties the box.
## Favourites and recent
- Right-click any character and pick Add to Favourites to keep it in the Favourites set, or use the star button under the big character on the right.
- Recent holds the last 40 characters you copied, newest first. Empty the Recent list (in Settings) clears it.
## All characters
All characters lists every named Unicode character that the fonts on this PC can draw (more than 20,000). Pick a block, such as Arrows or Mathematical Operators, to see one group at a time. Characters the fonts can't draw are left out of every set, so you never get an empty box.

=== More
## Alt codes
An Alt code types a character in most Windows programs without this app: hold Alt, type the numbers on the number pad (not the row above the letters) with Num Lock on, then let go of Alt. Codes that start with 0 (such as Alt+0163 for £) are the Windows ones; the shorter ones (such as Alt+156) are the older DOS ones.
## Keep on top
Tick Keep on top (top right) to keep Symbol Picker above other windows while you type in another program.
## Settings
Settings has the look: Light, Dark or the same as Windows (the start setting), used from the next start. Settings stays open after Save; Close shuts it.
## About the character names
The names and blocks come from the Unicode Character Database (Unicode, Inc.), under the Unicode License v3, and are built into the app. Emoji are shown in plain black and white, the way Windows draws them in this kind of window; they paste in colour wherever colour emoji are shown.
## Where your favourites are kept
Your favourites, recent characters and settings are kept on this PC in %APPDATA%\Symbol Picker\settings.json. About shows the full path. Nothing is sent anywhere.
'@

function Show-Help {
    <# Help, one page per topic (buttons along the top). -Topic opens a page, such as More. #>
    param([string]$Topic = 'Getting started', $Owner = $script:Window)
    $x = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="1100" Height="880" ShowInTaskbar="False" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" FontSize="14.5" Background="{Card}" Foreground="{Ink}">
  <Window.Resources>
STYLES
  </Window.Resources>
  <DockPanel Margin="24,18,24,16">
    <WrapPanel x:Name="HelpTabs" DockPanel.Dock="Top" Margin="0,0,0,14"/>
    <Button x:Name="HelpClose" DockPanel.Dock="Bottom" Content="Close" HorizontalAlignment="Right" MinWidth="80" Margin="0,14,0,0" IsCancel="True" IsDefault="True"/>
    <Border BorderBrush="{Line}" BorderThickness="0,1,0,0" Padding="0,10,0,0">
      <ScrollViewer x:Name="HelpScroll" VerticalScrollBarVisibility="Auto"><StackPanel x:Name="HelpHost" Margin="0,0,14,0" MaxWidth="880" HorizontalAlignment="Left"/></ScrollViewer>
    </Border>
  </DockPanel>
</Window>
'@
    $w = New-XamlWindow $x $Owner
    $w.Title = "$script:AppName Help"
    $pages = [ordered]@{}
    $name = ''
    foreach ($line in ($script:HelpText -split "`r?`n")) {
        if ($line -match '^=== (.+)$') { $name = $Matches[1]; $pages[$name] = New-Object System.Collections.Generic.List[string]; continue }
        if ($name) { $pages[$name].Add($line) }
    }
    $state = @{ Window = $w; Pages = $pages; Host = $w.FindName('HelpHost'); Scroll = $w.FindName('HelpScroll'); Tabs = $w.FindName('HelpTabs'); Buttons = @{} }
    $state.Show = {
        param($st, [string]$Page)
        $hostPanel = $st.Host
        $hostPanel.Children.Clear()
        foreach ($k in $st.Buttons.Keys) {
            $b = $st.Buttons[$k]
            if ($k -eq $Page) { $b.Style = $st.Window.FindResource('Accent') } else { $b.ClearValue([Windows.FrameworkElement]::StyleProperty) }
        }
        $title = New-Object Windows.Controls.TextBlock
        $title.Text = $Page; $title.FontSize = 22; $title.FontWeight = 'SemiBold'; $title.Margin = '0,0,0,4'
        [void]$hostPanel.Children.Add($title)
        foreach ($line in $st.Pages[$Page]) {
            if (-not $line.Trim()) { continue }
            $tb = New-Object Windows.Controls.TextBlock
            $tb.TextWrapping = 'Wrap'; $tb.LineHeight = 22
            if ($line -match '^## (.+)$') {
                $tb.Text = $Matches[1]; $tb.FontWeight = 'SemiBold'; $tb.FontSize = 16; $tb.Foreground = Get-Brush 'Accent'; $tb.Margin = '0,16,0,6'
                [void]$hostPanel.Children.Add($tb); continue
            }
            $mark = ''
            if ($line -match '^(\d+)\. (.+)$') { $mark = "$($Matches[1])."; $line = $Matches[2] }
            elseif ($line -match '^- (.+)$') { $mark = [string][char]0x2022; $line = $Matches[1] }
            if ($mark) {
                $row = New-Object Windows.Controls.DockPanel
                $row.Margin = '6,2,0,4'
                $m = New-Object Windows.Controls.TextBlock
                $m.Text = $mark; $m.Width = 26; $m.Foreground = Get-Brush 'Accent'; $m.FontWeight = 'SemiBold'; $m.LineHeight = 22
                [Windows.Controls.DockPanel]::SetDock($m, 'Left')
                $tb.Text = $line
                [void]$row.Children.Add($m); [void]$row.Children.Add($tb)
                [void]$hostPanel.Children.Add($row); continue
            }
            $tb.Text = $line; $tb.Margin = '0,0,0,6'
            [void]$hostPanel.Children.Add($tb)
        }
        $st.Scroll.ScrollToTop()
    }
    foreach ($p in $pages.Keys) {
        $b = New-Object Windows.Controls.Button
        $b.Content = $p; $b.Margin = '0,0,8,8'; $b.MinWidth = 90; $b.Tag = @{ St = $state; Page = $p }
        $b.Add_Click({ & $this.Tag.St.Show $this.Tag.St $this.Tag.Page })
        $state.Buttons[$p] = $b
        [void]$state.Tabs.Children.Add($b)
    }
    if (-not $pages.Contains($Topic)) { $Topic = @($pages.Keys)[0] }
    & $state.Show $state $Topic
    $w.FindName('HelpClose').Add_Click({ [Windows.Window]::GetWindow($this).Close() })
    [void]$w.ShowDialog()
}

#region FORMS
$script:SettingsXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="520" SizeToContent="Height" ResizeMode="NoResize" ShowInTaskbar="False" WindowStartupLocation="CenterOwner"
        FontFamily="Segoe UI" FontSize="14" Background="{Card}" Foreground="{Ink}">
  <Window.Resources>
STYLES
  </Window.Resources>
  <StackPanel Margin="22,8,22,16">
    <TextBlock Text="Look" Style="{StaticResource Section}"/>
    <StackPanel Orientation="Horizontal">
      <RadioButton x:Name="StLight" Content="Light" GroupName="Look" Margin="0,4,22,0"/>
      <RadioButton x:Name="StDark" Content="Dark" GroupName="Look" Margin="0,4,22,0"/>
      <RadioButton x:Name="StSystem" Content="The same as Windows" GroupName="Look" Margin="0,4,0,0"/>
    </StackPanel>
    <TextBlock Text="The look is used the next time the app starts." Foreground="{Soft}" FontSize="12" Margin="0,10,0,0"/>
    <TextBlock Text="Recent" Style="{StaticResource Section}"/>
    <Button x:Name="BtnForget" Content="Empty the Recent list" Style="{StaticResource Small}" HorizontalAlignment="Left"/>
    <DockPanel Margin="0,18,0,0">
      <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
        <Button x:Name="BtnSave" Content="Save" Style="{StaticResource Accent}" MinWidth="90" IsDefault="True"/>
        <Button x:Name="BtnClose" Content="Close" MinWidth="90" Margin="0" IsCancel="True"/>
      </StackPanel>
      <TextBlock x:Name="StMessage" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,12,0"/>
    </DockPanel>
  </StackPanel>
</Window>
'@

function Show-Settings {
    <# Settings: stays open after Save (house rule); Close shuts it. #>
    $w = New-XamlWindow $script:SettingsXaml $script:Window
    $w.Title = 'Settings'
    $f = @{}
    foreach ($n in 'StLight', 'StDark', 'StSystem', 'StMessage', 'BtnSave', 'BtnClose', 'BtnForget') { $f[$n] = $w.FindName($n) }
    switch ($script:Settings.Look) { 'Dark' { $f.StDark.IsChecked = $true } 'Light' { $f.StLight.IsChecked = $true } default { $f.StSystem.IsChecked = $true } }
    $clear = { $f.StMessage.Text = '' }
    foreach ($b in $f.StLight, $f.StDark, $f.StSystem) { $b.Add_Click($clear) }
    $f.BtnClose.Add_Click({ $w.Close() })
    $f.BtnForget.Add_Click({
            $script:Settings.Recent = [string[]]@()
            Save-AppSetting
            Update-CategoryCounts
            if ($script:Category -eq 'Recent' -and -not $script:UI.TxtFind.Text) { Show-Category }
            $f.StMessage.Foreground = Get-Brush 'Good'; $f.StMessage.Text = 'The Recent list is empty.'
        })
    $f.BtnSave.Add_Click({
            $script:Settings.Look = if ($f.StDark.IsChecked) { 'Dark' } elseif ($f.StLight.IsChecked) { 'Light' } else { 'System' }
            Save-AppSetting
            $f.StMessage.Foreground = Get-Brush 'Good'
            $f.StMessage.Text = if ($script:Settings.Look -ne $script:StartLook) { 'Saved. The new look is used the next time the app starts.' } else { 'Saved.' }
        })
    [void]$w.ShowDialog()
}
#endregion FORMS

#region CHARACTERS
# ---------------------------------------------------------------------------
#  The sets, the Unicode names (data\unicode-names.txt), blocks, HTML entities and Alt codes.
#  Sets are written as hex codes (and ranges) so this file stays plain ASCII where it matters.
# ---------------------------------------------------------------------------
function ConvertFrom-CodeList([string]$List) {
    <# '00A3 20AC 2190-21FF' -> the code points in that order, each once. #>
    $seen = New-Object 'System.Collections.Generic.HashSet[int]'
    $out = New-Object 'System.Collections.Generic.List[int]'
    foreach ($t in ($List -split '\s+' | Where-Object { $_ })) {
        if ($t -match '^([0-9A-Fa-f]+)-([0-9A-Fa-f]+)$') { $a = [Convert]::ToInt32($Matches[1], 16); $b = [Convert]::ToInt32($Matches[2], 16) }
        else { $a = [Convert]::ToInt32($t, 16); $b = $a }
        for ($c = $a; $c -le $b; $c++) { if ($seen.Add($c)) { $out.Add($c) } }
    }
    return , $out.ToArray()
}

$script:Sets = @(
    @{ Key = 'Popular'; Name = 'Popular'; Codes = '
        A3 20AC 24 A2 A5 A9 AE 2122 B0 B1 D7 F7 BD BC BE B2 B3 2013 2014 2026 201C 201D 2018 2019 AB BB 2022 B7 A7 B6 2020
        2713 2717 2714 2716 2605 2606 2665 2192 2190 2191 2193 2194 E9 E8 EA E0 E7 F1 FC F6 DF 221E 2248 2260 2264 2265 221A B5
        3C0 3A9 2030 266A 266B 2600 263A 2708 260E 2709 2702 26A0 25CF 25A0 25B2 25BC 2116 2103' }
    @{ Key = 'Favourites'; Name = 'Favourites'; Sample = '2605' }
    @{ Key = 'Recent'; Name = 'Recent'; Sample = '21BA' }
    @{ Key = 'Currency'; Name = 'Currency'; Codes = '
        A3 20AC 24 A2 A5 20B9 20BD 20A9 20AA 20AB 20AD 20AE 20B1 20B2 20B4 20B5 20B8 20BA 20BC 20BE 20BF E3F A4 192 20A3 20A4
        20A7 20A0 20A1 20A2 20A6 20A8 20AF 20B0 20B3 20B6 20B7 20BB 20C0 FDFC 1F4B7 1F4B6 1F4B5 1F4B4 1F4B0 1F4B3' }
    @{ Key = 'Maths'; Name = 'Maths'; Codes = '
        B1 2213 D7 F7 2212 2215 2044 2219 22C5 2217 2218 2260 2248 2249 2261 2262 2245 223C 221D 2264 2265 226A 226B 221E 221A 221B
        221C 2211 220F 222B 222C 222D 222E 2202 2206 2207 2208 2209 220B 2282 2283 2286 2287 222A 2229 2205 2200 2203 2204 AC 2227
        2228 2295 2297 2234 2235 2220 22A5 2225 2223 2224 B0 2032 2033 2030 2031 B9 B2 B3 BD 2153 2154 BC BE 2155 2156 2157 2158
        2159 215A 2150 215B 215C 215D 215E 2151 2152 B5 3C0 212E 2115 2124 211A 211D 2102 2135 230A 230B 2308 2309 27E8 27E9 22EF 22EE' }
    @{ Key = 'Arrows'; Name = 'Arrows'; Codes = '2190-21FF 27F5-27FF 2794 2798-27AF 2B05-2B0D 2934 2935 25B6 25C0 25BA 25C4' }
    @{ Key = 'Punctuation'; Name = 'Punctuation'; Codes = '
        2013 2014 2012 2015 2010 2011 2026 201C 201D 2018 2019 201A 201E 201B 201F 2039 203A AB BB 2032 2033 2034 2022 B7 2023 25E6
        2043 A7 B6 2020 2021 A1 BF 203D 2E18 2042 203B 2016 2017 A6 A8 B4 B8 2C6 2DC AF 2D8 2D9 2DA 2DB 2DD 2053 2E3A 2E3B 2047
        2048 2049 203C 2E2E 2116 2E2D' }
    @{ Key = 'Legal'; Name = 'Legal and marks'; Codes = 'A9 AE 2122 2117 2120 2116 2105 2106 2100 2101 2121 211E 2113 212E 2103 2109 2126 2127 AA BA 24B8 24C7 24C5 1F12F' }
    @{ Key = 'Accented'; Name = 'Accented letters'; Codes = 'C0-D6 D8-F6 F8-FF 100-17F 1E80-1E85 1EF2 1EF3 1E9E' }
    @{ Key = 'Greek'; Name = 'Greek'; Codes = '391-3A1 3A3-3A9 3B1-3C9 3D1 3D5 3D6 3F5' }
    @{ Key = 'Music'; Name = 'Music'; Codes = '
        2669 266A 266B 266C 266D 266E 266F 1D11E 1D122 1D121 1D12A 1D12B 1D100 1D101 1D102 1D103 1D106 1D107 1D10B 1D10C 1D110 1D111
        1D112 1D113 1D15D 1D15E 1D15F 1D160 1D161 1D13D 1D13E 1D13F 1D140 1F3B5 1F3B6 1F3BC 1F3B9 1F3B8 1F3BA 1F3BB 1F941 1F3A4 1F3A7' }
    @{ Key = 'Shapes'; Name = 'Shapes and ticks'; Codes = '
        2713 2714 2717 2718 2610 2611 2612 2705 274C 274E 2605 2606 2726 2727 2729-2730 25CF 25CB 25C9 25CE 25CC 25D0-25D3 25A0 25A1
        25AA 25AB 25AC 25AD 25AE 25AF 25B2 25B3 25BC 25BD 25B6 25B7 25C0 25C1 25C6 25C7 25CA 2665 2661 2666 2662 2663 2667 2660 2664
        2764 2765 2766 2767 273F 2740 2741 273D 273E 2756 2B1B 2B1C 2B24 25EF 26AB 26AA 2731-273A 2744 2745 2746 2B50 2B55' }
    @{ Key = 'Numbers'; Name = 'Numbers'; Codes = '2460-2473 24EA 2776-277F 2780-2793 2160-216F 2170-217F 2474-2487 2488-249B 24B6-24CF 24D0-24E9' }
    @{ Key = 'Misc'; Name = 'Weather and more'; Codes = '
        2600 2601 2602 2603 2604 2607 2608 26C5 26C8 2614 2744 260E 260F 2706 2708 2709 2702 270E 270F 2710 2712 231A 231B 23F0 23F3
        2615 2693 2691 2690 2699 2696 2697 269B 26A0 26A1 26D4 267B 267F 2618 2620 2622 2623 262E 262F 2638 2639 263A 263B 263C 263D
        263E 2640 2642 26A2 26A3 26A4 26A5 26A7 2302 2318 2325 232B 2326 23CE 23CF 23E9-23EF 23F8 23F9 23FA 2648-2653 2654-265F 2680-2685' }
    @{ Key = 'Box'; Name = 'Box drawing'; Codes = '2500-257F 2580-259F' }
    @{ Key = 'Super'; Name = 'Super and subscript'; Codes = '
        2070 B9 B2 B3 2074-207F 2080-208E 2090-209C 1D43 1D47 1D9C 1D48 1D49 1DA0 1D4D 2B0 2071 2B2 1D4F 2E1 1D50 1D52 1D56 2B3 2E2
        1D57 1D58 1D5B 2B7 2E3 2B8 1DBB 1D2C 1D2E 1D30 1D31 1D33-1D3A 1D3C 1D3E 1D3F 1D40 1D41 2C7D 1D42' }
    @{ Key = 'Emoji'; Name = 'Emoji'; Emoji = $true; Codes = '
        1F600 1F603 1F604 1F601 1F606 1F605 1F602 1F923 1F60A 1F607 1F642 1F643 1F609 1F60C 1F60D 1F970 1F618 1F617 1F60B 1F61B 1F61C
        1F92A 1F61D 1F911 1F917 1F92D 1F92B 1F914 1F910 1F928 1F610 1F611 1F636 1F60F 1F612 1F644 1F62C 1F634 1F637 1F912 1F915 1F922
        1F92E 1F927 1F975 1F976 1F60E 1F913 1F9D0 1F615 1F61F 1F641 1F62E 1F62F 1F632 1F633 1F97A 1F626 1F627 1F628 1F630 1F625 1F622
        1F62D 1F631 1F616 1F623 1F61E 1F613 1F629 1F62B 1F971 1F624 1F621 1F620 1F92C 1F608 1F47F 1F480 1F4A9 1F921 1F47B 1F47D 1F916
        1F44D 1F44E 1F44F 1F64C 1F44B 1F91D 1F64F 1F4AA 1F44C 270C 1F91E 1F449 1F448 1F446 1F447 270B 1F91A 1F44A 270A
        2764 1F9E1 1F49B 1F49A 1F499 1F49C 1F5A4 1F90D 1F494 1F495 1F496 1F497 1F498 1F49D 1F48B 1F4AF 1F525 2728 1F389 1F38A 1F382
        1F381 1F384 1F383 1F339 1F338 1F33B 1F337 1F340
        1F436 1F431 1F42D 1F430 1F98A 1F43B 1F43C 1F428 1F42F 1F981 1F42E 1F437 1F438 1F435 1F414 1F427 1F426 1F986 1F989 1F41D 1F98B
        1F40C 1F41E 1F422 1F40D 1F419 1F42C 1F433 1F41F 1F984
        2615 1F375 1F37A 1F377 1F378 1F355 1F354 1F35F 1F32D 1F370 1F36B 1F36A 1F369 1F34E 1F34C 1F353 1F347 1F349 1F955 1F966
        26BD 1F3C9 1F3BE 1F3CF 1F3C6 1F3C5 1F697 1F68C 1F682 1F6B2 2708 1F680 1F6A2 1F3E0 1F3EB 1F3E5 1F30D 2600 1F319 2B50 1F308
        2614 26C4 2744 1F4F1 1F4BB 1F4F7 1F4FA 1F3B5 1F4DA 270F 1F4CC 1F4CE 1F511 1F512 1F513 1F4A1 23F0 1F4B0 1F4B7 1F6D2 1F4E7
        1F4C5 1F4DE 2705 274C 2753 2757 26A0 1F6AB 267B 2B55 1F534 1F7E2 1F535 1F7E1 1F7E0 1F7E3 26AA 26AB 1F518 1F4A4 1F4AC 1F4AD
        2049 203C 1F197 1F195 1F193 1F51D' }
    @{ Key = 'All'; Name = 'All characters'; Sample = '2126' }
)
foreach ($s in $script:Sets) {
    $s.All = if ($s.Codes) { ConvertFrom-CodeList $s.Codes } else { [int[]]@() }
    if (-not $s.Sample) { $s.Sample = '{0:X}' -f $s.All[0] }
}
# Where each character first appears in the sets: search results show those first.
$script:Rank = New-Object 'System.Collections.Generic.Dictionary[int,int]'
$script:EmojiSet = New-Object 'System.Collections.Generic.HashSet[int]'
$i = 0
foreach ($s in $script:Sets) {
    foreach ($c in $s.All) { if (-not $script:Rank.ContainsKey($c)) { $script:Rank[$c] = $i++ }; if ($s.Emoji) { [void]$script:EmojiSet.Add($c) } }
}

# --- Unicode names and blocks --------------------------------------------------
$script:Names = New-Object 'System.Collections.Generic.Dictionary[int,string]' 40000
$script:NameLines = [string[]]@()
$script:BlockList = New-Object 'System.Collections.Generic.List[object]'
function Read-UnicodeData {
    $file = Join-Path $script:UcdDir 'unicode-names.txt'
    if (Test-Path -LiteralPath $file) {
        $lines = [IO.File]::ReadAllLines($file, [Text.Encoding]::UTF8)
        $keep = New-Object 'System.Collections.Generic.List[string]' $lines.Count
        foreach ($l in $lines) {
            if (-not $l -or $l[0] -eq '#') { continue }
            $t = $l.IndexOf("`t")
            $script:Names[[Convert]::ToInt32($l.Substring(0, $t), 16)] = $l.Substring($t + 1)
            $keep.Add($l)
        }
        $script:NameLines = $keep.ToArray()
    } else { Write-AppLog "No character names: $file is missing" }
    $bfile = Join-Path $script:UcdDir 'unicode-blocks.txt'
    if (Test-Path -LiteralPath $bfile) {
        foreach ($l in [IO.File]::ReadAllLines($bfile, [Text.Encoding]::UTF8)) {
            if (-not $l -or $l[0] -eq '#') { continue }
            $f = $l.Split("`t")
            $script:BlockList.Add([pscustomobject]@{ Start = [Convert]::ToInt32($f[0], 16); End = [Convert]::ToInt32($f[1], 16); Name = $f[2] })
        }
    }
}

function Get-BlockName([int]$Code) {
    foreach ($b in $script:BlockList) { if ($Code -ge $b.Start -and $Code -le $b.End) { return $b.Name } }
    return ''
}

function Get-CharName([int]$Code) {
    $n = $null
    if ($script:Names.TryGetValue($Code, [ref]$n)) { return $n }
    return ''
}

# --- Which characters the fonts can draw (worked out in the background at start) -----
$script:Showable = $null
function Start-FontCheck {
    $ps = [PowerShell]::Create()
    [void]$ps.AddScript({
            param([string[]]$Fonts)
            Add-Type -AssemblyName PresentationCore
            $set = New-Object 'System.Collections.Generic.HashSet[int]'
            foreach ($f in $Fonts) {
                try {
                    foreach ($tf in (New-Object Windows.Media.FontFamily $f).GetTypefaces()) {
                        $g = $null
                        if ($tf.TryGetGlyphTypeface([ref]$g) -and $g.FamilyNames.Values -contains $f) { $set.UnionWith([Collections.Generic.IEnumerable[int]]$g.CharacterToGlyphMap.Keys); break }
                    }
                } catch { Write-Verbose "font $f : $($_.Exception.Message)" }
            }
            , $set
        }).AddArgument([string[]]$script:Fonts)
    $script:FontJob = @{ PS = $ps; Async = $ps.BeginInvoke() }
}

function Complete-FontCheck {
    <# Called by a timer: when the background check is done, every set is trimmed to what the fonts can draw. #>
    $j = $script:FontJob
    if (-not $j -or -not $j.Async.IsCompleted) { return }
    $script:FontTimer.Stop()
    $script:FontJob = $null
    try {
        $r = $j.PS.EndInvoke($j.Async)
        if ($r.Count -and $r[0].Count -gt 1000) { $script:Showable = $r[0] }
        else { Write-AppLog 'Font check found too few characters; showing every set as it is.' }
    } catch { Write-AppLog "Font check failed: $($_.Exception.Message)" }
    finally { $j.PS.Dispose() }
    if (-not $script:Showable) { $script:Showable = New-Object 'System.Collections.Generic.HashSet[int]' ([Collections.Generic.IEnumerable[int]][int[]]@($script:Names.Keys)) }
    $script:AllCodes = $null
    $script:CountCache = @{}
    Initialize-Blocks
    Update-CategoryCounts
    if ($script:UI.TxtFind.Text) { Show-Search } else { Show-Category -Keep }
}

function Test-CanShow([int]$Code) {
    if (-not $script:Showable) { return $true }
    return $script:Showable.Contains($Code)
}

function Get-AllCodes {
    <# Every named character the fonts can draw, in code order (made once). #>
    if (-not $script:AllCodes) {
        $l = New-Object 'System.Collections.Generic.List[int]'
        $show = $script:Showable
        foreach ($c in $script:Names.Keys) { if ($c -gt 0x20 -and (-not $show -or $show.Contains($c))) { $l.Add($c) } }
        $l.Sort()
        $script:AllCodes = $l.ToArray()
    }
    return , $script:AllCodes
}

# --- HTML entities (HTML 4, plus a few HTML5 names for common symbols) ----------------
$script:Entities = New-Object 'System.Collections.Generic.Dictionary[int,string]'
$script:EntityCodes = New-Object 'System.Collections.Generic.Dictionary[string,int]'
& {
    $add = { param($c, $n) if (-not $script:Entities.ContainsKey($c)) { $script:Entities[$c] = $n }; $script:EntityCodes[$n] = $c }
    $latin = 'nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest ' +
             'Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig ' +
             'agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml'
    $c = 160; foreach ($n in $latin.Split(' ')) { & $add $c $n; $c++ }
    $gu = 'Alpha Beta Gamma Delta Epsilon Zeta Eta Theta Iota Kappa Lambda Mu Nu Xi Omicron Pi Rho - Sigma Tau Upsilon Phi Chi Psi Omega'
    $c = 913; foreach ($n in $gu.Split(' ')) { if ($n -ne '-') { & $add $c $n }; $c++ }
    $gl = 'alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu nu xi omicron pi rho sigmaf sigma tau upsilon phi chi psi omega'
    $c = 945; foreach ($n in $gl.Split(' ')) { & $add $c $n; $c++ }
    $more = '34 quot 38 amp 39 apos 60 lt 62 gt 338 OElig 339 oelig 352 Scaron 353 scaron 376 Yuml 402 fnof 710 circ 732 tilde 977 thetasym 978 upsih 982 piv ' +
            '8194 ensp 8195 emsp 8201 thinsp 8204 zwnj 8205 zwj 8206 lrm 8207 rlm 8211 ndash 8212 mdash 8216 lsquo 8217 rsquo 8218 sbquo 8220 ldquo 8221 rdquo 8222 bdquo ' +
            '8224 dagger 8225 Dagger 8226 bull 8230 hellip 8240 permil 8242 prime 8243 Prime 8249 lsaquo 8250 rsaquo 8254 oline 8260 frasl 8364 euro 8465 image 8472 weierp ' +
            '8476 real 8482 trade 8501 alefsym 8592 larr 8593 uarr 8594 rarr 8595 darr 8596 harr 8629 crarr 8656 lArr 8657 uArr 8658 rArr 8659 dArr 8660 hArr ' +
            '8704 forall 8706 part 8707 exist 8709 empty 8711 nabla 8712 isin 8713 notin 8715 ni 8719 prod 8721 sum 8722 minus 8727 lowast 8730 radic 8733 prop 8734 infin ' +
            '8736 ang 8743 and 8744 or 8745 cap 8746 cup 8747 int 8756 there4 8764 sim 8773 cong 8776 asymp 8800 ne 8801 equiv 8804 le 8805 ge 8834 sub 8835 sup 8836 nsub ' +
            '8838 sube 8839 supe 8853 oplus 8855 otimes 8869 perp 8901 sdot 8968 lceil 8969 rceil 8970 lfloor 8971 rfloor 9674 loz 9824 spades 9827 clubs 9829 hearts 9830 diams ' +
            '10003 check 10007 cross 9733 starf 9734 star 9742 phone 9792 female 9794 male 9837 flat 9838 natur 9839 sharp 9834 sung 8471 copysr 8453 incare 8470 numero ' +
            '8531 frac13 8532 frac23 8533 frac15 8539 frac18 8540 frac38 8541 frac58 8542 frac78 8486 ohm 8208 hyphen 9633 squ 9642 squf 9675 cir 9711 bigcirc 8467 ell 8478 rx'
    $p = $more.Split(' ')
    for ($n = 0; $n + 1 -lt $p.Count; $n += 2) { & $add ([int]$p[$n]) $p[$n + 1] }
}

# --- Alt codes: Windows (Alt+0nnn, code page 1252) and the older DOS ones (Alt+nnn, code page 437) ---
$script:AltWin = New-Object 'System.Collections.Generic.Dictionary[int,string]'
$script:AltDos = New-Object 'System.Collections.Generic.Dictionary[int,string]'
& {
    $w = [Text.Encoding]::GetEncoding(1252)
    for ($b = 128; $b -le 255; $b++) {
        $c = [int]$w.GetChars([byte[]]@($b))[0]
        if ($c -ge 0x80 -and $c -lt 0xA0) { continue }   # the five unused places in code page 1252
        $script:AltWin[$c] = "0$b"
    }
    # DOS code page 437: 1-31 and 127 type these pictures; 128-255 come from the code page.
    $low = '263A 263B 2665 2666 2663 2660 2022 25D8 25CB 25D9 2642 2640 266A 266B 263C 25BA 25C4 2195 203C B6 A7 25AC 21A8 2191 2193 2192 2190 221F 2194 25B2 25BC'
    $n = 1; foreach ($h in $low.Split(' ')) { $c = [Convert]::ToInt32($h, 16); if (-not $script:AltDos.ContainsKey($c)) { $script:AltDos[$c] = "$n" }; $n++ }
    $script:AltDos[0x2302] = '127'
    try {
        $d = [Text.Encoding]::GetEncoding(437)
        for ($b = 128; $b -le 255; $b++) { $c = [int]$d.GetChars([byte[]]@($b))[0]; if (-not $script:AltDos.ContainsKey($c)) { $script:AltDos[$c] = "$b" } }
    } catch { Write-Verbose 'no code page 437' }
}

function Get-AltText([int]$Code) {
    $win = $null; $dos = $null
    [void]$script:AltWin.TryGetValue($Code, [ref]$win); [void]$script:AltDos.TryGetValue($Code, [ref]$dos)
    if ($win -and $dos) { return "Alt+$win  (or Alt+$dos)" }
    if ($win) { return "Alt+$win" }
    if ($dos) { return "Alt+$dos" }
    return ''
}

function Get-Glyph([int]$Code) {
    <# The text a tile shows: the character, or a dotted circle with an accent that goes over a letter. #>
    $s = [char]::ConvertFromUtf32($Code)
    $cat = [Globalization.CharUnicodeInfo]::GetUnicodeCategory($s, 0)
    if ($cat -eq 'NonSpacingMark' -or $cat -eq 'EnclosingMark' -or $cat -eq 'SpacingCombiningMark') { return ([string][char]0x25CC) + $s }
    return $s
}

function Get-CodeOf([string]$Glyph) {
    if ($Glyph.Length -gt 1 -and $Glyph[0] -eq [char]0x25CC) { $Glyph = $Glyph.Substring(1) }
    return [char]::ConvertToUtf32($Glyph, 0)
}

function Get-UPlus([int]$Code) { return 'U+{0:X4}' -f $Code }

function Get-EntityText([int]$Code, [switch]$Short) {
    $n = $null
    $named = if ($script:Entities.TryGetValue($Code, [ref]$n)) { "&$n;" } else { '' }
    if ($Short) { if ($named) { return $named } else { return "&#$Code;" } }
    if ($named) { return "$named  or  &#$Code;" }
    return "&#$Code;  or  &#x$('{0:X}' -f $Code);"
}
#endregion CHARACTERS

#region SCREEN
# ---------------------------------------------------------------------------
#  Main window
# ---------------------------------------------------------------------------
$mainXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="1180" Height="760" MinWidth="900" MinHeight="560" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" FontSize="14" Background="{Page}" Foreground="{Ink}">
  <Window.Resources>
STYLES
    <Style x:Key="Tile" TargetType="Button">
      <Setter Property="Width" Value="54"/><Setter Property="Height" Value="54"/><Setter Property="Margin" Value="0,0,4,4"/>
      <Setter Property="FontSize" Value="25"/><Setter Property="Foreground" Value="{Ink}"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="B" Background="{Field}" BorderBrush="{Line}" BorderThickness="1" CornerRadius="7" RenderTransformOrigin="0.5,0.5">
          <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,0,0,2"/></Border>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="{Hover}"/><Setter TargetName="B" Property="BorderBrush" Value="{Accent}"/></Trigger>
          <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="B" Property="Background" Value="{Select}"/><Setter TargetName="B" Property="BorderBrush" Value="{Accent}"/><Setter TargetName="B" Property="BorderThickness" Value="2"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="RenderTransform"><Setter.Value><ScaleTransform ScaleX="0.94" ScaleY="0.94"/></Setter.Value></Setter></Trigger>
        </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
    </Style>
    <Style x:Key="Fact" TargetType="TextBlock"><Setter Property="Foreground" Value="{Soft}"/><Setter Property="FontSize" Value="12"/><Setter Property="Margin" Value="0,10,0,1"/></Style>
    <Style x:Key="FactValue" TargetType="TextBox">
      <Setter Property="IsReadOnly" Value="True"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="{Ink}"/>
      <Setter Property="FontSize" Value="14.5"/><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="Padding" Value="0"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TextBox"><ScrollViewer x:Name="PART_ContentHost"/></ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <DockPanel x:Name="Root">
    <Border DockPanel.Dock="Top" Background="{Card}" BorderBrush="{Line}" BorderThickness="0,0,0,1" Padding="18,12">
      <DockPanel>
        <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
          <CheckBox x:Name="ChkTop" Margin="0" VerticalAlignment="Center" ToolTip="Keep Symbol Picker above other windows while you type in another program">
            <StackPanel Orientation="Horizontal"><TextBlock Text="&#xE718;" FontFamily="Segoe MDL2 Assets" VerticalAlignment="Center" Margin="0,1,6,0"/><TextBlock Text="Keep on top"/></StackPanel>
          </CheckBox>
        </StackPanel>
        <StackPanel Orientation="Horizontal">
          <Image x:Name="ImgLogo" Width="34" Height="34" Margin="0,0,12,0" RenderOptions.BitmapScalingMode="HighQuality"/>
          <StackPanel VerticalAlignment="Center">
            <TextBlock Text="Symbol Picker" FontSize="20" FontWeight="SemiBold"/>
            <TextBlock x:Name="TxtSummary" Foreground="{Soft}" FontSize="12" Text="Click a character to copy it. Double-click to add it to the string."/>
          </StackPanel>
        </StackPanel>
      </DockPanel>
    </Border>
    <Border DockPanel.Dock="Bottom" Background="{Card}" BorderBrush="{Line}" BorderThickness="0,1,0,0" Padding="18,10">
      <DockPanel VerticalAlignment="Center">
        <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
          <Button x:Name="BtnSettings" Content="Settings" Style="{StaticResource Small}"/>
          <Button x:Name="BtnHelp" Content="Help" Style="{StaticResource Small}"/>
          <Button x:Name="BtnAbout" Content="About" Style="{StaticResource Small}" Margin="0"/>
        </StackPanel>
        <TextBlock x:Name="TxtStatus" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Foreground="{Soft}" Margin="0,0,16,0"/>
      </DockPanel>
    </Border>
    <Grid Margin="16,14,16,14">
      <Grid.ColumnDefinitions><ColumnDefinition Width="240"/><ColumnDefinition Width="14"/><ColumnDefinition Width="*"/><ColumnDefinition Width="14"/><ColumnDefinition Width="300"/></Grid.ColumnDefinitions>

      <!-- The sets -->
      <Border Style="{StaticResource Card}" Padding="6">
        <ListBox x:Name="LstSets" BorderThickness="0" Background="Transparent" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
          <ListBox.ItemTemplate><DataTemplate>
            <DockPanel Height="24">
              <TextBlock DockPanel.Dock="Left" Text="{Binding Sample}" LineStackingStrategy="BlockLineHeight" LineHeight="22" FontFamily="{Glyphs}" FontSize="16" Foreground="{Accent}" Width="26" TextAlignment="Center" VerticalAlignment="Center" Margin="0,0,8,0"/>
              <TextBlock DockPanel.Dock="Right" Text="{Binding Count}" Foreground="{Soft}" FontSize="12" VerticalAlignment="Center" Margin="6,0,0,0"/>
              <TextBlock Text="{Binding Name}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
          </DataTemplate></ListBox.ItemTemplate>
        </ListBox>
      </Border>

      <!-- Find, the grid and the string -->
      <DockPanel Grid.Column="2">
        <DockPanel DockPanel.Dock="Top" Margin="0,0,0,10">
          <Button x:Name="BtnClearFind" DockPanel.Dock="Right" Content="Clear" Style="{StaticResource Small}" Margin="8,0,0,0" VerticalAlignment="Center" IsEnabled="False" ToolTip="Empty the find box and go back to the set"/>
          <Grid>
            <TextBox x:Name="TxtFind" Height="34" ToolTip="Find by name (pound, arrow), code (00A3, U+2192), HTML entity (&amp;pound;) or the character itself (Ctrl+F)"/>
            <StackPanel x:Name="TxtFindHint" Orientation="Horizontal" Margin="11,0,0,0" VerticalAlignment="Center" IsHitTestVisible="False">
              <TextBlock Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="12" Foreground="{Soft}" VerticalAlignment="Center" Margin="0,1,8,0"/>
              <TextBlock Text="Find a character: pound, arrow, e acute, 00A3, U+2192" Foreground="{Soft}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
            </StackPanel>
          </Grid>
        </DockPanel>
        <Border DockPanel.Dock="Bottom" Style="{StaticResource Card}" Padding="12,10" Margin="0,10,0,0">
          <DockPanel>
            <TextBlock DockPanel.Dock="Top" Text="Build a string" Foreground="{Accent}" FontWeight="SemiBold" FontSize="12" Margin="0,0,0,6"/>
            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center" Margin="10,0,0,0">
              <Button x:Name="BtnCopyString" Content="Copy" Style="{StaticResource Accent}" MinWidth="80" ToolTip="Copy everything in the box"/>
              <Button x:Name="BtnClearString" Content="Clear" Margin="0" MinWidth="70" ToolTip="Empty the box"/>
            </StackPanel>
            <TextBox x:Name="TxtString" Height="40" FontSize="20" FontFamily="{Glyphs}" ToolTip="Double-click characters to add them here, or type"/>
          </DockPanel>
        </Border>
        <Border Style="{StaticResource Card}" Padding="10,8,4,8">
          <DockPanel>
            <DockPanel DockPanel.Dock="Top" Margin="4,0,8,8">
              <ComboBox x:Name="CmbBlock" DockPanel.Dock="Right" Width="260" Visibility="Collapsed" ToolTip="Show one Unicode block"/>
              <StackPanel VerticalAlignment="Center">
                <TextBlock x:Name="TxtViewTitle" FontSize="16" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                <TextBlock x:Name="TxtViewSub" Foreground="{Soft}" FontSize="12" TextTrimming="CharacterEllipsis"/>
              </StackPanel>
            </DockPanel>
            <Grid>
              <TextBlock x:Name="TxtEmpty" Foreground="{Soft}" TextWrapping="Wrap" Margin="6,4,12,0" Visibility="Collapsed"/>
              <ItemsControl x:Name="Tiles" Focusable="False" FontFamily="{Glyphs}" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.ScrollUnit="Pixel" ScrollViewer.CanContentScroll="True"
                            KeyboardNavigation.TabNavigation="Once">
                <ItemsControl.Template><ControlTemplate TargetType="ItemsControl">
                  <ScrollViewer x:Name="TileScroll" Focusable="False" CanContentScroll="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer>
                </ControlTemplate></ItemsControl.Template>
                <ItemsControl.ItemsPanel><ItemsPanelTemplate><VirtualizingStackPanel/></ItemsPanelTemplate></ItemsControl.ItemsPanel>
                <ItemsControl.ItemTemplate><DataTemplate>
                  <ItemsControl ItemsSource="{Binding}" Focusable="False">
                    <ItemsControl.ItemsPanel><ItemsPanelTemplate><StackPanel Orientation="Horizontal"/></ItemsPanelTemplate></ItemsControl.ItemsPanel>
                    <ItemsControl.ItemTemplate><DataTemplate><Button Style="{StaticResource Tile}" Content="{Binding}" Tag="{Binding}"/></DataTemplate></ItemsControl.ItemTemplate>
                  </ItemsControl>
                </DataTemplate></ItemsControl.ItemTemplate>
              </ItemsControl>
            </Grid>
          </DockPanel>
        </Border>
      </DockPanel>

      <!-- The character -->
      <Border Grid.Column="4" Style="{StaticResource Card}">
        <ScrollViewer VerticalScrollBarVisibility="Auto">
          <StackPanel Margin="18,16,14,16">
            <Border x:Name="DtBox" Height="150" CornerRadius="10" Background="{Band}">
              <TextBlock x:Name="DtGlyph" FontFamily="{Glyphs}" FontSize="92" Foreground="{Ink}" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,0,0,6"/>
            </Border>
            <TextBox x:Name="DtName" Style="{StaticResource FactValue}" FontSize="15" FontWeight="SemiBold" Margin="0,12,0,0"/>
            <TextBlock x:Name="DtBlock" Foreground="{Soft}" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"/>
            <TextBlock Text="Unicode code" Style="{StaticResource Fact}"/>
            <TextBox x:Name="DtCode" Style="{StaticResource FactValue}"/>
            <TextBlock Text="HTML entity" Style="{StaticResource Fact}"/>
            <TextBox x:Name="DtHtml" Style="{StaticResource FactValue}"/>
            <TextBlock x:Name="DtAltHead" Text="Alt code (hold Alt, type on the number pad)" Style="{StaticResource Fact}" TextWrapping="Wrap"/>
            <TextBox x:Name="DtAlt" Style="{StaticResource FactValue}"/>
            <WrapPanel Margin="0,16,0,0">
              <Button x:Name="BtnCopy" Content="Copy" Style="{StaticResource Accent}" MinWidth="78" Margin="0,0,6,6" ToolTip="Copy this character"/>
              <Button x:Name="BtnAddString" Content="Add to string" Style="{StaticResource Small}" Margin="0,0,6,6" ToolTip="Add this character to the Build a string box"/>
              <Button x:Name="BtnCopyCode" Content="Copy code" Style="{StaticResource Small}" Margin="0,0,6,6" ToolTip="Copy the Unicode code, such as U+00A3"/>
              <Button x:Name="BtnCopyHtml" Content="Copy HTML" Style="{StaticResource Small}" Margin="0,0,6,6" ToolTip="Copy the HTML entity, such as &amp;pound;"/>
              <Button x:Name="BtnFav" Style="{StaticResource Small}" Margin="0,0,6,6">
                <StackPanel Orientation="Horizontal"><TextBlock x:Name="BtnFavIcon" Text="&#xE734;" FontFamily="Segoe MDL2 Assets" VerticalAlignment="Center" Margin="0,0,6,0"/><TextBlock x:Name="BtnFavText" Text="Favourite"/></StackPanel>
              </Button>
            </WrapPanel>
          </StackPanel>
        </ScrollViewer>
      </Border>
    </Grid>
  </DockPanel>
</Window>
'@

function Set-Status([string]$Text, [string]$Tone = 'Soft') {
    $ui = $script:UI
    if (-not $ui) { return }
    $ui.TxtStatus.Text = $Text
    $ui.TxtStatus.Foreground = Get-Brush $Tone
}

function Invoke-Safely([scriptblock]$Action) {
    try { & $Action }
    catch {
        Write-AppLog "Error: $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)"
        [void](Show-AppMessage "Something went wrong:`n`n$($_.Exception.Message)")
    }
}

function Set-ClipText([string]$Text) {
    <# The clipboard can be busy for a moment if another program is using it: try a few times. #>
    for ($n = 0; $n -lt 10; $n++) {
        try { [Windows.Clipboard]::SetDataObject($Text, $false) } catch { Write-Verbose "clipboard busy: $($_.Exception.Message)" }
        try { if ([Windows.Clipboard]::GetText() -ceq $Text) { return $true } } catch { Write-Verbose 'clipboard busy' }
        Start-Sleep -Milliseconds 40
    }
    Set-Status "Couldn't copy: another program is using the clipboard. Try again." 'Bad'
    return $false
}

# --- Favourites and Recent ------------------------------------------------------------
function Get-HexList([string]$Key) { return , [string[]]@($script:Settings[$Key]) }
function Test-Favourite([int]$Code) { return ((Get-HexList 'Favourites') -contains ('{0:X4}' -f $Code)) }

function Add-Recent([int]$Code) {
    $h = '{0:X4}' -f $Code
    $list = @($h) + @((Get-HexList 'Recent') | Where-Object { $_ -ne $h })
    $script:Settings.Recent = [string[]]@($list | Select-Object -First 40)
    Save-AppSetting
    Update-CategoryCounts
}

function Set-Favourite([int]$Code, [bool]$On) {
    $h = '{0:X4}' -f $Code
    $list = @((Get-HexList 'Favourites') | Where-Object { $_ -ne $h })
    if ($On) { $list += $h }
    $script:Settings.Favourites = [string[]]$list
    Save-AppSetting
    Update-CategoryCounts
    $ch = Get-Glyph $Code
    if ($On) { Set-Status "Added $ch to Favourites." 'Good' } else { Set-Status "Took $ch out of Favourites." }
    if ($script:Category -eq 'Favourites' -and -not $script:UI.TxtFind.Text) { Show-Category -Keep }
    Show-Detail $script:Selected
}

function Copy-Character([int]$Code, [string]$What = 'Char') {
    $text = switch ($What) {
        'Code' { Get-UPlus $Code }
        'Html' { Get-EntityText $Code -Short }
        default { [char]::ConvertFromUtf32($Code) }
    }
    if (Set-ClipText $text) {
        Add-Recent $Code
        $name = Get-CharName $Code
        $tail = if ($name) { "  ($($name.ToLowerInvariant()))" } else { '' }
        Set-Status "Copied $text$tail" 'Good'
    }
}

function Add-ToString([int]$Code) {
    $tb = $script:UI.TxtString
    $s = [char]::ConvertFromUtf32($Code)
    $at = $tb.CaretIndex
    if (-not $tb.IsKeyboardFocused) { $at = $tb.Text.Length }
    $tb.Text = $tb.Text.Insert($at, $s)
    $tb.CaretIndex = $at + $s.Length
    Set-Status "Added $s to the string."
}

# --- The sets list ------------------------------------------------------------------
function Get-SetCodes([hashtable]$Set) {
    <# What a set shows now: Favourites and Recent come from the settings, All from the names and the block picked. #>
    switch ($Set.Key) {
        'Favourites' { return , [int[]]@((Get-HexList 'Favourites') | ForEach-Object { [Convert]::ToInt32($_, 16) }) }
        'Recent' { return , [int[]]@((Get-HexList 'Recent') | ForEach-Object { [Convert]::ToInt32($_, 16) }) }
        'All' {
            $all = Get-AllCodes
            $b = $script:Settings.Block
            if (-not $b) { return , $all }
            $blk = $script:BlockList | Where-Object { $_.Name -eq $b } | Select-Object -First 1
            if (-not $blk) { return , $all }
            return , [int[]]@($all | Where-Object { $_ -ge $blk.Start -and $_ -le $blk.End })
        }
        default { return , [int[]]@($Set.All | Where-Object { Test-CanShow $_ }) }
    }
}

function Update-CategoryCounts {
    $ui = $script:UI
    if (-not $ui) { return }
    $items = foreach ($s in $script:Sets) {
        $n = switch ($s.Key) {
            'All' { if ($script:Showable) { '{0:N0}' -f (Get-AllCodes).Count } else { '...' } }
            'Favourites' { '{0:N0}' -f @($script:Settings.Favourites).Count }
            'Recent' { '{0:N0}' -f @($script:Settings.Recent).Count }
            default {
                if (-not $script:CountCache.ContainsKey($s.Key)) { $script:CountCache[$s.Key] = '{0:N0}' -f (Get-SetCodes $s).Count }
                $script:CountCache[$s.Key]
            }
        }
        [pscustomobject]@{ Key = $s.Key; Name = $s.Name; Sample = (Get-Glyph ([Convert]::ToInt32($s.Sample, 16))); Count = $n }
    }
    $script:SetsLoading = $true
    try {
        $ui.LstSets.ItemsSource = @($items)
        $ui.LstSets.SelectedItem = @($items) | Where-Object { $_.Key -eq $script:Category } | Select-Object -First 1
        if ($ui.LstSets.SelectedItem) { $ui.LstSets.ScrollIntoView($ui.LstSets.SelectedItem) }
    } finally { $script:SetsLoading = $false }
}

function Initialize-Blocks {
    <# The All characters block list: only blocks with something the fonts can draw. #>
    $ui = $script:UI
    $all = Get-AllCodes
    $counts = @{}
    $bi = 0
    $blocks = $script:BlockList
    foreach ($c in $all) {
        while ($bi -lt $blocks.Count -and $c -gt $blocks[$bi].End) { $bi++ }
        if ($bi -lt $blocks.Count -and $c -ge $blocks[$bi].Start) { $counts[$blocks[$bi].Name] = 1 + [int]$counts[$blocks[$bi].Name] }
    }
    $script:BlockLoading = $true
    try {
        $ui.CmbBlock.Items.Clear()
        $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = 'Every block'; $ci.Tag = ''; [void]$ui.CmbBlock.Items.Add($ci)
        $ui.CmbBlock.SelectedItem = $ci
        foreach ($b in $blocks) {
            if (-not $counts[$b.Name]) { continue }
            $ci = New-Object Windows.Controls.ComboBoxItem; $ci.Content = "$($b.Name)  ($($counts[$b.Name]))"; $ci.Tag = $b.Name
            [void]$ui.CmbBlock.Items.Add($ci)
            if ($b.Name -eq $script:Settings.Block) { $ui.CmbBlock.SelectedItem = $ci }
        }
        if ($ui.CmbBlock.SelectedIndex -eq 0) { $script:Settings.Block = '' }
    } finally { $script:BlockLoading = $false }
}

# --- The grid -----------------------------------------------------------------------
$script:ViewCodes = [int[]]@()
$script:PerRow = 0
function Get-PerRow {
    $w = $script:UI.Tiles.ActualWidth - 18   # room for the scroll bar
    return [Math]::Max(1, [int][Math]::Floor($w / 58))
}

function Set-Tiles([int[]]$Codes, [switch]$Keep) {
    <# Fills the grid: rows of tiles (only the rows on screen are drawn, so even 20,000 characters are quick). #>
    $ui = $script:UI
    $script:ViewCodes = $Codes
    $per = Get-PerRow
    $script:PerRow = $per
    $rows = New-Object 'System.Collections.Generic.List[object]'
    $row = New-Object 'System.Collections.Generic.List[string]'
    $ring = [string][char]0x25CC
    foreach ($c in $Codes) {
        # Get-Glyph, written out here because this loop can run 20,000 times
        $s = [char]::ConvertFromUtf32($c)
        $cat = [int][Globalization.CharUnicodeInfo]::GetUnicodeCategory($s, 0)
        if ($cat -ge 5 -and $cat -le 7) { $s = $ring + $s }   # NonSpacingMark, SpacingCombiningMark, EnclosingMark
        $row.Add($s)
        if ($row.Count -ge $per) { $rows.Add($row.ToArray()); $row.Clear() }
    }
    if ($row.Count) { $rows.Add($row.ToArray()) }
    $sv = $script:TileScroll
    $offset = if ($Keep -and $sv) { $sv.VerticalOffset } else { 0 }
    $ui.Tiles.ItemsSource = $rows
    $ui.Tiles.FontFamily = New-Object Windows.Media.FontFamily $(if ($script:Category -eq 'Emoji' -and -not $ui.TxtFind.Text) { $script:EmojiList } else { $script:FontList })
    if ($sv) { $sv.ScrollToVerticalOffset($offset) }
    $ui.TxtEmpty.Visibility = if ($Codes.Count) { 'Collapsed' } else { 'Visible' }
    if ($Codes.Count -and -not ($Keep -and $script:Selected -and $Codes -contains $script:Selected)) { $script:Selected = $Codes[0] }
    if ($Codes.Count) { Show-Detail $script:Selected } elseif (-not $Keep) { $script:Selected = 0; Show-Detail 0 }
}

function Show-Category([switch]$Keep) {
    $ui = $script:UI
    $set = $script:Sets | Where-Object { $_.Key -eq $script:Category } | Select-Object -First 1
    if (-not $set) { $set = $script:Sets[0]; $script:Category = $set.Key }
    $ui.CmbBlock.Visibility = if ($set.Key -eq 'All') { 'Visible' } else { 'Collapsed' }
    $ui.TxtViewTitle.Text = $set.Name
    if ($set.Key -eq 'All' -and -not $script:Showable) {
        $ui.TxtViewSub.Text = ''
        $ui.TxtEmpty.Text = 'Checking which characters the fonts on this PC can draw...'
        Set-Tiles ([int[]]@())
        return
    }
    $codes = Get-SetCodes $set
    $ui.TxtViewSub.Text = switch ($set.Key) {
        'Recent' { 'The last 40 characters you copied, newest first' }
        'Favourites' { 'Right-click a character to add it or take it out' }
        'All' { if ($script:Settings.Block) { "{0:N0} characters in {1}" -f $codes.Count, $script:Settings.Block } else { '{0:N0} characters the fonts on this PC can draw. Pick a block, or use Find.' -f $codes.Count } }
        'Emoji' { '{0:N0} characters (Windows draws them here in black and white; they paste in colour)' -f $codes.Count }
        default { '{0:N0} characters' -f $codes.Count }
    }
    $ui.TxtEmpty.Text = switch ($set.Key) {
        'Favourites' { 'No favourites yet. Right-click a character and choose Add to Favourites, or click Favourite under the big character on the right.' }
        'Recent' { 'Nothing copied yet. Characters you copy show here, newest first.' }
        default { 'Nothing to show here.' }
    }
    Set-Tiles $codes -Keep:$Keep
}

# Everyday words for what Unicode calls something else ("tick" is CHECK MARK): searched as well as the word itself.
$script:Aliases = @{
    tick = 'check mark|ballot box with check|heavy check'; ticks = 'check mark|ballot box with check|heavy check'
    cross = 'ballot x|multiplication x|cross mark|saltire'; umlaut = 'diaeresis'; trademark = 'trade mark'; tm = 'trade mark'
    smiley = 'smiling|grinning'; smile = 'smiling|grinning'; happy = 'smiling|grinning'; sad = 'frowning|crying'
    quote = 'quotation'; quotes = 'quotation'; divide = 'division'; times = 'multiplication sign'; multiply = 'multiplication'
    squared = 'superscript two'; cubed = 'superscript three'; hash = 'number sign'; hashtag = 'number sign'
    paragraph = 'pilcrow|paragraph'; degrees = 'degree'; dot = 'dot|bullet'; tilde = 'tilde'; root = 'square root|cube root'
    infinity = 'infinity'; thumbs = 'thumbs'; love = 'heart'; music = 'musical|note'; note = 'note|musical'
}
function Find-Characters([string]$Query) {
    <# Search: the character itself, a code (00A3, U+00A3, &#163;, &#xA3;), an entity (&pound;) or words in the name. #>
    $q = $Query.Trim()
    $hits = New-Object 'System.Collections.Generic.List[int]'
    $seen = New-Object 'System.Collections.Generic.HashSet[int]'
    $add = { param([int]$c) if ($c -gt 0 -and $c -le 0x10FFFF -and $seen.Add($c)) { $hits.Add($c) } }
    if (-not $q) { return , $hits.ToArray() }
    # Pasted characters: anything that isn't a plain letter, digit or space.
    if ($q -match '[^\x00-\x7F]' -or ($q.Length -le 3 -and $q -match '^[^A-Za-z0-9\s]+$')) {
        $i = 0
        while ($i -lt $q.Length) {
            $c = [char]::ConvertToUtf32($q, $i)
            if ($c -ne 0x20 -and $c -ne 0x25CC) { & $add $c }
            $i += if ([char]::IsSurrogatePair($q, $i)) { 2 } else { 1 }
        }
        if ($q -notmatch '[A-Za-z]{2}') { return , $hits.ToArray() }
    }
    $codeOnly = $true
    if ($q -match '^alt\s*\+?\s*(\d{1,4})$') {
        $want = $Matches[1]
        foreach ($k in $script:AltWin.Keys) { if ($script:AltWin[$k] -eq $want) { & $add $k } }
        foreach ($k in $script:AltDos.Keys) { if ($script:AltDos[$k] -eq $want) { & $add $k } }
    }
    elseif ($q -match '^(?:U\+|0x|\\u|&#x)([0-9A-Fa-f]{1,6});?$' -or $q -match '^(?=.*\d)([0-9A-Fa-f]{4,6})$') { & $add ([Convert]::ToInt32($Matches[1], 16)) }
    elseif ($q -match '^&#(\d{1,7});?$') { & $add ([int]$Matches[1]) }
    elseif ($q -match '^&([A-Za-z][A-Za-z0-9]*);?$') { $n = $Matches[1]; if ($script:EntityCodes.ContainsKey($n)) { & $add $script:EntityCodes[$n] } }
    else { $codeOnly = $false }
    # Words in the name: every word has to start a word of the name ("arrow" finds LEFTWARDS ARROW and ARROWHEAD).
    $words = @($q -split '[^A-Za-z0-9]+' | Where-Object { $_ })
    if ($words.Count -and (-not $codeOnly -or $q -notmatch '\d')) {
        $lines = $script:NameLines
        foreach ($w in $words) {
            $alt = [regex]::Escape($w)
            $more = $script:Aliases[$w.ToLowerInvariant()]
            if ($more) { $alt = "(?:$alt|$more)" }
            $lines = @($lines -match ("\t(?:[^\t]*[ -])?" + $alt))
            if (-not $lines.Count) { break }
        }
        $found = New-Object 'System.Collections.Generic.List[int]'
        foreach ($l in $lines) { $found.Add([Convert]::ToInt32($l.Substring(0, $l.IndexOf("`t")), 16)) }
        # Characters from the sets first (in set order), then the rest in code order.
        $rank = $script:Rank
        $inSets = @($found | Where-Object { $rank.ContainsKey($_) } | Sort-Object { $rank[$_] })
        foreach ($c in $inSets) { & $add $c }
        foreach ($c in $found) { & $add $c }
    }
    $keep = New-Object 'System.Collections.Generic.List[int]'
    foreach ($c in $hits) { if ((Test-CanShow $c) -or $hits.Count -le 4) { $keep.Add($c) } }
    return , $keep.ToArray()
}

function Show-Search {
    $ui = $script:UI
    $q = $ui.TxtFind.Text
    if (-not $q.Trim()) { Show-Category; return }
    $found = Find-Characters $q
    $max = 1500
    $ui.CmbBlock.Visibility = 'Collapsed'
    $ui.TxtViewTitle.Text = "Found for `"$($q.Trim())`""
    $ui.TxtViewSub.Text = if ($found.Count -gt $max) { 'The first {0:N0} of {1:N0}. Add another word to narrow it down.' -f $max, $found.Count } elseif ($found.Count -eq 1) { '1 character' } else { '{0:N0} characters' -f $found.Count }
    $ui.TxtEmpty.Text = 'Nothing found. Try another word (pound, arrow, tick, smiling), a code such as 00A3 or U+2192, or paste the character itself.'
    if ($found.Count -gt $max) { $found = $found[0..($max - 1)] }
    Set-Tiles ([int[]]$found)
}

function Show-Detail([int]$Code) {
    $ui = $script:UI
    if (-not $ui) { return }
    $has = $Code -gt 0
    foreach ($b in $ui.BtnCopy, $ui.BtnAddString, $ui.BtnCopyCode, $ui.BtnCopyHtml, $ui.BtnFav) { $b.IsEnabled = $has }
    if (-not $has) {
        $ui.DtGlyph.Text = ''; $ui.DtName.Text = ''; $ui.DtBlock.Text = ''; $ui.DtCode.Text = ''; $ui.DtHtml.Text = ''; $ui.DtAlt.Text = ''
        return
    }
    $ui.DtGlyph.FontFamily = New-Object Windows.Media.FontFamily $(if ($script:EmojiSet.Contains($Code)) { $script:EmojiList } else { $script:FontList })
    $ui.DtGlyph.Text = Get-Glyph $Code
    $name = Get-CharName $Code
    $ui.DtName.Text = if ($name) { $name } else { 'No name in the Unicode list' }
    $ui.DtBlock.Text = Get-BlockName $Code
    $ui.DtCode.Text = "$(Get-UPlus $Code)    (decimal $Code)"
    $ui.DtHtml.Text = Get-EntityText $Code
    $alt = Get-AltText $Code
    $ui.DtAlt.Text = if ($alt) { $alt } elseif ($Code -ge 0x20 -and $Code -lt 0x7F) { 'On the keyboard' } else { 'None: copy it from here' }
    $fav = Test-Favourite $Code
    $ui.BtnFavIcon.Text = if ($fav) { [string][char]0xE735 } else { [string][char]0xE734 }
    $ui.BtnFavIcon.Foreground = if ($fav) { Get-Brush 'Gold' } else { Get-Brush 'Ink' }
    $ui.BtnFavText.Text = if ($fav) { 'Favourite' } else { 'Add to favourites' }
    $ui.BtnFav.ToolTip = if ($fav) { 'In your Favourites: click to take it out' } else { 'Keep this character in Favourites' }
}

function Set-TileFocus([int]$Index) {
    <# Puts the keyboard on the character at this place in the grid, scrolling to it if it's off screen. #>
    $ui = $script:UI
    $codes = $script:ViewCodes
    if (-not $codes.Count -or $script:PerRow -lt 1) { return }
    $Index = [Math]::Max(0, [Math]::Min($codes.Count - 1, $Index))
    $row = [int][Math]::Floor($Index / $script:PerRow); $col = $Index % $script:PerRow
    $gen = $ui.Tiles.ItemContainerGenerator
    $cp = $gen.ContainerFromIndex($row)
    $sv = $script:TileScroll
    if ($sv) {
        $top = $row * 58; $bottom = $top + 58
        if ($top -lt $sv.VerticalOffset) { $sv.ScrollToVerticalOffset($top) }
        elseif ($bottom -gt $sv.VerticalOffset + $sv.ViewportHeight) { $sv.ScrollToVerticalOffset($bottom - $sv.ViewportHeight) }
        if (-not $cp -or $top -lt $sv.VerticalOffset -or $bottom -gt $sv.VerticalOffset + $sv.ViewportHeight) { $ui.Tiles.UpdateLayout(); $cp = $gen.ContainerFromIndex($row) }
    }
    if (-not $cp) { return }
    $q = New-Object Collections.Queue; $q.Enqueue($cp); $n = 0
    while ($q.Count) {
        $e = $q.Dequeue()
        if ($e -is [Windows.Controls.Button]) { if ($n -eq $col) { [void]$e.Focus(); return }; $n++; continue }
        for ($k = 0; $k -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($e); $k++) { $q.Enqueue([Windows.Media.VisualTreeHelper]::GetChild($e, $k)) }
    }
}
function Get-TileFrom($Element) {
    <# The tile (Button) an element is in, or $null. #>
    $el = $Element
    while ($el -and -not ($el -is [Windows.Controls.Button] -and $el.Tag -is [string])) {
        if ($el -is [Windows.Media.Visual] -or $el -is [Windows.Media.Media3D.Visual3D]) { $el = [Windows.Media.VisualTreeHelper]::GetParent($el) }
        else { $el = [Windows.LogicalTreeHelper]::GetParent($el) }
        if ($el -is [Windows.Controls.ItemsControl] -and $el.Name -eq 'Tiles') { return $null }
    }
    return $el
}

function New-MenuResource([Windows.FrameworkElement]$Anchor) {
    <# A pop-up isn't inside the window, so it gets the window's styles this way. #>
    $rd = New-Object Windows.ResourceDictionary
    $win = [Windows.Window]::GetWindow($Anchor)
    if ($win) { $rd.MergedDictionaries.Add($win.Resources) }
    return $rd
}

function Show-TileMenu([Windows.Controls.Button]$Tile) {
    $code = Get-CodeOf ([string]$Tile.Tag)
    $script:Selected = $code
    Show-Detail $code
    $fav = Test-Favourite $code
    $items = @(
        'Copy', 'Char',
        "Copy the code ($(Get-UPlus $code))", 'Code',
        "Copy the HTML entity ($(Get-EntityText $code -Short))", 'Html',
        'Add to the string', 'String',
        $(if ($fav) { 'Remove from Favourites' } else { 'Add to Favourites' }), 'Fav'
    )
    $menu = New-Object Windows.Controls.ContextMenu
    $menu.Resources = New-MenuResource $Tile
    for ($n = 0; $n -lt $items.Count; $n += 2) {
        $mi = New-Object Windows.Controls.MenuItem; $mi.Header = $items[$n]; $mi.Tag = @{ Code = $code; Do = $items[$n + 1] }
        $mi.Add_Click({
                $a = $this.Tag
                Invoke-Safely {
                    switch ($a.Do) {
                        'String' { Add-ToString $a.Code }
                        'Fav' { Set-Favourite $a.Code (-not (Test-Favourite $a.Code)) }
                        default { Copy-Character $a.Code $a.Do }
                    }
                }
            })
        [void]$menu.Items.Add($mi)
    }
    $menu.PlacementTarget = $Tile; $menu.Placement = 'MousePoint'
    $menu.IsOpen = $true
}
#endregion SCREEN


# ---------------------------------------------------------------------------
#  Start
# ---------------------------------------------------------------------------
$script:StartLook = $script:Settings.Look
$script:Category = if ($script:Sets.Key -contains $script:Settings.Category) { $script:Settings.Category } else { 'Popular' }
$script:Selected = 0
$script:LastClick = 0
$script:LastClickAt = 0
$script:CountCache = @{}
try {
    Read-UnicodeData
    Start-FontCheck
    $window = New-XamlWindow $mainXaml
    $script:Window = $window
    $window.Title = "$script:AppName v$script:AppVersion"   # name and version, so the title bar always shows which build is running
    $area = [Windows.SystemParameters]::WorkArea
    $window.Width  = [Math]::Min($area.Width, 1180)
    $window.Height = [Math]::Min($area.Height, 760)
    $saved = @("$($script:Settings.Window)" -split ',' | Where-Object { $_ -ne '' })
    if ($saved.Count -ge 4) {
        $l = [double]$saved[0]; $tp = [double]$saved[1]; $wd = [double]$saved[2]; $ht = [double]$saved[3]
        $vs = [Windows.SystemParameters]::VirtualScreenWidth; $vh = [Windows.SystemParameters]::VirtualScreenHeight
        $vl = [Windows.SystemParameters]::VirtualScreenLeft; $vt = [Windows.SystemParameters]::VirtualScreenTop
        if ($wd -ge 800 -and $ht -ge 500 -and $l -ge $vl - 50 -and $tp -ge $vt - 50 -and $l + 200 -le $vl + $vs -and $tp + 100 -le $vt + $vh) {
            $window.WindowStartupLocation = 'Manual'; $window.Left = $l; $window.Top = $tp; $window.Width = $wd; $window.Height = $ht
            if ($saved.Count -ge 5 -and $saved[4] -eq '1') { $window.WindowState = 'Maximized' }
        }
    }
    if ($script:AppIcon) { $window.Icon = $script:AppIcon }
    $ui = @{}
    foreach ($n in 'ImgLogo', 'TxtSummary', 'ChkTop', 'BtnSettings', 'BtnHelp', 'BtnAbout', 'TxtStatus', 'LstSets', 'TxtFind', 'TxtFindHint', 'BtnClearFind',
                   'TxtString', 'BtnCopyString', 'BtnClearString', 'CmbBlock', 'TxtViewTitle', 'TxtViewSub', 'TxtEmpty', 'Tiles',
                   'DtBox', 'DtGlyph', 'DtName', 'DtBlock', 'DtCode', 'DtHtml', 'DtAltHead', 'DtAlt', 'BtnCopy', 'BtnAddString', 'BtnCopyCode', 'BtnCopyHtml', 'BtnFav', 'BtnFavIcon', 'BtnFavText') { $ui[$n] = $window.FindName($n) }
    $script:UI = $ui
    $ui.ImgLogo.Source = Get-AssetImage 'Symbol-Picker.png'
    $ui.ChkTop.IsChecked = ($script:Settings.OnTop -eq 'True')
    $window.Topmost = [bool]$ui.ChkTop.IsChecked
    $ui.ChkTop.Add_Click({
            $window.Topmost = [bool]$ui.ChkTop.IsChecked
            $script:Settings.OnTop = [string][bool]$ui.ChkTop.IsChecked
            Save-AppSetting
            Set-Status $(if ($window.Topmost) { 'Symbol Picker stays on top of other windows.' } else { 'Symbol Picker no longer stays on top.' })
        })

    # The font check runs in the background; this timer picks up the answer.
    $script:FontTimer = New-Object Windows.Threading.DispatcherTimer
    $script:FontTimer.Interval = [TimeSpan]::FromMilliseconds(150)
    $script:FontTimer.Add_Tick({ Invoke-Safely { Complete-FontCheck } })

    # Typing in Find waits a moment before searching, so it keeps up with typing.
    $script:FindTimer = New-Object Windows.Threading.DispatcherTimer
    $script:FindTimer.Interval = [TimeSpan]::FromMilliseconds(280)
    $script:FindTimer.Add_Tick({ $script:FindTimer.Stop(); Invoke-Safely { Show-Search } })
    $ui.TxtFind.Add_TextChanged({
            $ui.BtnClearFind.IsEnabled = [bool]$ui.TxtFind.Text
            $ui.TxtFindHint.Visibility = if ($ui.TxtFind.Text) { 'Collapsed' } else { 'Visible' }
            $script:FindTimer.Stop(); $script:FindTimer.Start()
        })
    $ui.BtnClearFind.Add_Click({ $ui.TxtFind.Text = ''; $script:FindTimer.Stop(); Invoke-Safely { Show-Category }; $ui.TxtFind.Focus() | Out-Null })
    $ui.TxtFind.Add_PreviewKeyDown({
            param($s, $e)
            if ($e.Key -eq 'Escape' -and $ui.TxtFind.Text) { $e.Handled = $true; $ui.TxtFind.Text = ''; $script:FindTimer.Stop(); Invoke-Safely { Show-Category } }
            elseif ($e.Key -eq 'Enter' -or $e.Key -eq 'Down') { $e.Handled = $true; if ($script:FindTimer.IsEnabled) { $script:FindTimer.Stop(); Invoke-Safely { Show-Search } }; $ui.Tiles.UpdateLayout(); Set-TileFocus 0 }
        })

    $ui.LstSets.Add_SelectionChanged({
            if ($script:SetsLoading -or -not $ui.LstSets.SelectedItem) { return }
            $script:Category = $ui.LstSets.SelectedItem.Key
            $script:Settings.Category = $script:Category
            if ($ui.TxtFind.Text) { $ui.TxtFind.Text = ''; $script:FindTimer.Stop() }
            Invoke-Safely { Show-Category }
        })
    $ui.CmbBlock.Add_SelectionChanged({
            if ($script:BlockLoading -or -not $ui.CmbBlock.SelectedItem) { return }
            $script:Settings.Block = [string]$ui.CmbBlock.SelectedItem.Tag
            Invoke-Safely { Show-Category }
        })

    # The grid: point = show, click = copy, double-click = add to the string, right-click = menu.
    $ui.Tiles.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent, [Windows.RoutedEventHandler]{
            param($s, $e)
            $t = $e.OriginalSource
            if ($t -is [Windows.Controls.Button] -and $t.Tag -is [string]) {
                $c = Get-CodeOf $t.Tag
                $script:Selected = $c
                # A second click on the same character straight away is a double-click: it adds the character to the string.
                $now = [Environment]::TickCount
                $double = ($c -eq $script:LastClick -and ($now - $script:LastClickAt) -le [Windows.Forms.SystemInformation]::DoubleClickTime)
                $script:LastClick = if ($double) { 0 } else { $c }
                $script:LastClickAt = $now
                Invoke-Safely { Show-Detail $c; if ($double) { Add-ToString $c } else { Copy-Character $c } }
            }
        })
    $ui.Tiles.Add_PreviewMouseRightButtonUp({
            param($s, $e)
            $t = Get-TileFrom $e.OriginalSource
            if ($t) { $e.Handled = $true; [void]$t.Focus(); Invoke-Safely { Show-TileMenu $t } }
        })
    $script:Hover = $null
    $ui.Tiles.Add_PreviewMouseMove({
            param($s, $e)
            $t = Get-TileFrom $e.OriginalSource
            if ($t -and $t -ne $script:Hover) { $script:Hover = $t; Show-Detail (Get-CodeOf $t.Tag) }
        })
    $ui.Tiles.Add_MouseLeave({ $script:Hover = $null; Show-Detail $script:Selected })
    $ui.Tiles.Add_GotKeyboardFocus({
            param($s, $e)
            $t = $e.NewFocus
            if ($t -is [Windows.Controls.Button] -and $t.Tag -is [string]) { $script:Selected = Get-CodeOf $t.Tag; Show-Detail $script:Selected }
        })
    $ui.Tiles.Add_SizeChanged({ if ($script:UI -and (Get-PerRow) -ne $script:PerRow -and $script:ViewCodes.Count) { Set-Tiles $script:ViewCodes -Keep } })
    $ui.Tiles.Add_PreviewKeyDown({
            param($s, $e)
            $f = [Windows.Input.Keyboard]::FocusedElement
            if (-not ($f -is [Windows.Controls.Button] -and $f.Tag -is [string])) { return }
            $at = [Array]::IndexOf($script:ViewCodes, (Get-CodeOf $f.Tag))
            if ($at -lt 0) { return }
            $page = [Math]::Max(1, [int][Math]::Floor($script:TileScroll.ViewportHeight / 58)) * $script:PerRow
            $to = switch ($e.Key) {
                'Left' { $at - 1 } 'Right' { $at + 1 } 'Up' { $at - $script:PerRow } 'Down' { $at + $script:PerRow }
                'Home' { 0 } 'End' { $script:ViewCodes.Count - 1 } 'PageUp' { $at - $page } 'PageDown' { $at + $page }
                default { $null }
            }
            if ($null -eq $to) { return }
            $e.Handled = $true
            if ($e.Key -eq 'Up' -and $to -lt 0) { $ui.TxtFind.Focus() | Out-Null; return }   # up from the top row goes back to Find
            Set-TileFocus $to
        })
    $ui.Tiles.Add_Loaded({ $script:TileScroll = $ui.Tiles.Template.FindName('TileScroll', $ui.Tiles) })

    # The character on the right
    $ui.BtnCopy.Add_Click({ if ($script:Selected) { Invoke-Safely { Copy-Character $script:Selected } } })
    $ui.BtnCopyCode.Add_Click({ if ($script:Selected) { Invoke-Safely { Copy-Character $script:Selected 'Code' } } })
    $ui.BtnCopyHtml.Add_Click({ if ($script:Selected) { Invoke-Safely { Copy-Character $script:Selected 'Html' } } })
    $ui.BtnAddString.Add_Click({ if ($script:Selected) { Invoke-Safely { Add-ToString $script:Selected } } })
    $ui.BtnFav.Add_Click({ if ($script:Selected) { Invoke-Safely { Set-Favourite $script:Selected (-not (Test-Favourite $script:Selected)) } } })

    # Build a string
    $ui.BtnCopyString.Add_Click({
            $t = $ui.TxtString.Text
            if (-not $t) { Set-Status 'The string is empty: double-click characters to add them.'; return }
            if (Set-ClipText $t) { Set-Status "Copied $t" 'Good' }
        })
    $ui.BtnClearString.Add_Click({ $ui.TxtString.Clear(); Set-Status 'The string is empty.' })

    $ui.BtnSettings.Add_Click({ Invoke-Safely { Show-Settings } })
    $ui.BtnHelp.Add_Click({ Show-Help })
    $ui.BtnAbout.Add_Click({ Show-About -Owner $window })
    $window.Add_PreviewKeyDown({
            param($s, $e)
            $ctrl = [Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control
            $focus = [Windows.Input.Keyboard]::FocusedElement
            if ($ctrl -and $e.Key -eq 'F') { $e.Handled = $true; $ui.TxtFind.Focus() | Out-Null; $ui.TxtFind.SelectAll() }
            elseif ($ctrl -and $e.Key -eq 'C' -and $focus -is [Windows.Controls.Button] -and $focus.Tag -is [string]) { $e.Handled = $true; $c = Get-CodeOf $focus.Tag; Invoke-Safely { Copy-Character $c } }
            elseif ($e.Key -eq 'F1') { $e.Handled = $true; Show-Help }
        })

    $window.Add_ContentRendered({
            Invoke-Safely {
                Update-CategoryCounts
                Show-Category
                $script:FontTimer.Start()
                if ($env:SP_TEST_HOOK) { . $env:SP_TEST_HOOK }
            }
        })
    $window.Add_Closing({
            $b = $window.RestoreBounds
            if ($b.Width -gt 0 -and $b.Height -gt 0) {
                $script:Settings.Window = '{0},{1},{2},{3},{4}' -f [int]$b.Left, [int]$b.Top, [int]$b.Width, [int]$b.Height, $(if ($window.WindowState -eq 'Maximized') { 1 } else { 0 })
            }
            Save-AppSetting
        })
    Write-AppLog "Started v$script:AppVersion from $script:ProgramDir"
    [void]$window.ShowDialog()
} catch {
    $inner = $_.Exception.InnerException
    $where = if ($inner -and $inner.ErrorRecord) { $inner.ErrorRecord.InvocationInfo.PositionMessage + ' ' + $inner.ErrorRecord.ScriptStackTrace } else { $_.InvocationInfo.PositionMessage }
    Write-AppLog "Error: $($_.Exception.Message) $where"
    [void](Show-AppMessage "$script:AppName couldn't start:`n`n$($_.Exception.Message)`n`nDetails are in $script:LogPath" -Owner $null)
    exit 1
}
