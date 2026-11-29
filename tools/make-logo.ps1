# Draws the placeholder project logo: docs/logo.png, 512x512. A bargain bin of gear (sword, helmet, shield) with
# a coin price tag and a green upgrade arrow, in a gold frame on teal. Replace docs/logo.png with painted art any
# time; then run tools/make-icon.ps1 to rebuild the in-game icon.
#   powershell -ExecutionPolicy Bypass -File tools/make-logo.ps1
param([string]$Dst = "$PSScriptRoot\..\docs\logo.png", [int]$Size = 512)
Add-Type -AssemblyName PresentationCore, WindowsBase

function C([string]$hex) { [Windows.Media.ColorConverter]::ConvertFromString($hex) }
function Solid([string]$hex) { New-Object Windows.Media.SolidColorBrush (C $hex) }
function Lin([string]$a, [string]$b, [double]$x1 = 0, [double]$y1 = 0, [double]$x2 = 0, [double]$y2 = 1) {
    New-Object Windows.Media.LinearGradientBrush((C $a), (C $b), (New-Object Windows.Point($x1, $y1)), (New-Object Windows.Point($x2, $y2)))
}
function Rad([string]$a, [string]$b) {
    $r = New-Object Windows.Media.RadialGradientBrush((C $a), (C $b))
    $r.GradientOrigin = New-Object Windows.Point(0.5, 0.42); $r.Center = $r.GradientOrigin
    $r
}
function Geo([string]$path) { [Windows.Media.Geometry]::Parse($path) }
function Pen([string]$hex, [double]$w) {
    $p = New-Object Windows.Media.Pen((Solid $hex), $w)
    $p.LineJoin = "Round"; $p.StartLineCap = "Round"; $p.EndLineCap = "Round"
    $p
}
$ink = Pen "#1b120a" 7
$thin = Pen "#1b120a" 4

$dv = New-Object Windows.Media.DrawingVisual
$g = $dv.RenderOpen()
$g.PushTransform((New-Object Windows.Media.ScaleTransform(($Size / 512), ($Size / 512))))

# Background and gold frame.
$g.DrawRoundedRectangle((Rad "#1d8f8a" "#05282c"), $null, (New-Object Windows.Rect(22, 22, 468, 468)), 44, 44)
$gold = New-Object Windows.Media.LinearGradientBrush
$gold.StartPoint = New-Object Windows.Point(0, 0); $gold.EndPoint = New-Object Windows.Point(1, 1)
foreach ($s in @(@("#fff0a8", 0), @("#d9a531", 0.35), @("#8a5a14", 0.6), @("#f3cd62", 1))) {
    $gold.GradientStops.Add((New-Object Windows.Media.GradientStop((C $s[0]), $s[1])))
}
$g.DrawRoundedRectangle($null, (New-Object Windows.Media.Pen($gold, 26)), (New-Object Windows.Rect(22, 22, 468, 468)), 44, 44)
$g.DrawRoundedRectangle($null, $thin, (New-Object Windows.Rect(8, 8, 496, 496)), 56, 56)
$g.DrawRoundedRectangle($null, $thin, (New-Object Windows.Rect(36, 36, 440, 440)), 32, 32)
foreach ($p in @(@(40, 40), @(472, 40), @(40, 472), @(472, 472))) {
    $g.DrawEllipse((Lin "#fff3b0" "#a8741c"), $thin, (New-Object Windows.Point($p[0], $p[1])), 13, 13)
}

# Sword, blade up out of the bin (drawn first: the bin covers the hilt).
$tg = New-Object Windows.Media.TransformGroup
$tg.Children.Add((New-Object Windows.Media.RotateTransform(-26)))
$tg.Children.Add((New-Object Windows.Media.TranslateTransform(176, 320)))
$g.PushTransform($tg)
$g.DrawGeometry((Lin "#ffffff" "#8e9aa8" 0 0 1 0), $ink, (Geo "M -17,0 L -17,-200 L 0,-238 L 17,-200 L 17,0 Z"))
$g.DrawGeometry($null, (Pen "#6b7684" 3), (Geo "M 0,-8 L 0,-215"))
$g.DrawRoundedRectangle((Lin "#ffe38a" "#a8741c"), $ink, (New-Object Windows.Rect(-52, -4, 104, 22)), 9, 9)
$g.DrawRectangle((Solid "#6b3f1d"), $ink, (New-Object Windows.Rect(-10, 18, 20, 44)))
$g.Pop()

# Round shield, right.
$g.DrawEllipse((Rad "#d8343a" "#6f0e12"), $ink, (New-Object Windows.Point(338, 262)), 78, 78)
$g.DrawEllipse($null, (New-Object Windows.Media.Pen((Lin "#ffe38a" "#a8741c"), 11)), (New-Object Windows.Point(338, 262)), 66, 66)
$g.DrawEllipse((Lin "#fff3b0" "#a8741c"), $ink, (New-Object Windows.Point(338, 262)), 20, 20)

# Steel helmet, middle.
$g.DrawGeometry((Lin "#f4f7fb" "#5d6876" 0.2 0 0.8 1), $ink, (Geo "M 192,318 L 192,276 A 64,64 0 0 1 320,276 L 320,318 Z"))
$g.DrawGeometry($null, (Pen "#1b120a" 5), (Geo "M 256,214 L 256,318"))
$g.DrawRoundedRectangle((Solid "#1b120a"), $null, (New-Object Windows.Rect(206, 280, 100, 12)), 5, 5)

# The bargain bin: a wooden crate with planks and iron bands.
$g.DrawGeometry((Lin "#b37a3e" "#5a3415"), $ink, (Geo "M 104,312 L 408,312 L 386,452 L 126,452 Z"))
$g.DrawGeometry($null, (Pen "#4a2a10" 5), (Geo "M 112,360 L 400,360 M 119,406 L 393,406"))
$g.DrawGeometry((Lin "#9aa4b0" "#4b535d"), $thin, (Geo "M 150,312 L 176,312 L 170,452 L 146,452 Z"))
$g.DrawGeometry((Lin "#9aa4b0" "#4b535d"), $thin, (Geo "M 336,312 L 362,312 L 366,452 L 342,452 Z"))
$g.DrawRoundedRectangle((Lin "#c48a4a" "#7a4a1e"), $ink, (New-Object Windows.Rect(92, 296, 328, 30)), 8, 8)

# Price tag with a gold coin, hanging off the bin's right side.
$tag = New-Object Windows.Media.TransformGroup
$tag.Children.Add((New-Object Windows.Media.RotateTransform(10)))
$tag.Children.Add((New-Object Windows.Media.TranslateTransform(344, 386)))
$g.DrawGeometry($null, (Pen "#e8d6a0" 4), (Geo "M 398,318 Q 372,342 362,384"))
$g.PushTransform($tag)
$g.DrawGeometry((Lin "#fbefcf" "#d9c08a"), $ink, (Geo "M 0,0 L 34,-36 L 118,-36 L 118,36 L 34,36 Z"))
$g.DrawEllipse((Solid "#1b120a"), $null, (New-Object Windows.Point(24, 0)), 7, 7)
$g.DrawEllipse((Rad "#fff3b0" "#b8860b"), $ink, (New-Object Windows.Point(80, 0)), 27, 27)
$g.DrawEllipse($null, (Pen "#8a5a14" 4), (New-Object Windows.Point(80, 0)), 17, 17)
$g.Pop()

# Green upgrade arrow, top right.
$g.DrawGeometry((Lin "#8dff6a" "#1f8a1a"), $ink, (Geo "M 352,150 L 400,52 L 448,150 L 418,150 L 418,206 L 382,206 L 382,150 Z"))

$g.Pop()
$g.Close()
$bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap($Size, $Size, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
$bmp.Render($dv)
$enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
$enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
New-Item -ItemType Directory -Force (Split-Path $Dst) | Out-Null
$out = [IO.File]::Create($Dst)
try { $enc.Save($out) } finally { $out.Close() }
Write-Host "Wrote $Dst ($Size x $Size)"
