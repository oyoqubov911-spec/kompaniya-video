<#
  kompaniya-video engine
  Builds a 1920x1080 YouTube explainer video from a JSON spec using GDI+ (overlays) and ffmpeg (motion, mixing).

  Usage:
    powershell -ExecutionPolicy Bypass -File engine.ps1 -Spec video.json -Step overlays   # draw graphics + preview sheet
    powershell -ExecutionPolicy Bypass -File engine.ps1 -Spec video.json -Step render     # shots + audio + final mp4
    powershell -ExecutionPolicy Bypass -File engine.ps1 -Spec video.json -Step check      # frame sheet of the final video
    powershell -ExecutionPolicy Bypass -File engine.ps1 -Spec video.json                  # all of the above
    -Only h1,p2   re-render only some shots (then run -Step render again without -Only to re-concat)
#>
param(
  [Parameter(Mandatory = $true)][string]$Spec,
  [ValidateSet('all', 'overlays', 'render', 'check')][string]$Step = 'all',
  [string[]]$Only
)
$ErrorActionPreference = 'Stop'
# "-Only a,b" arrives as one string when run via powershell -File
if ($Only) { $Only = @($Only | ForEach-Object { $_ -split '[,\s]+' } | Where-Object { $_ }) }
Add-Type -AssemblyName System.Drawing
$IC = [Globalization.CultureInfo]::InvariantCulture
$VS = Get-Content $Spec -Raw -Encoding UTF8 | ConvertFrom-Json
$W = 1920; $H = 1080

function P($o, [string]$n, $def) { if ($null -ne $o -and $null -ne $o.$n) { $o.$n } else { $def } }
function F([double]$x) { $x.ToString('0.###', $IC) }

$slug = ((P $VS 'company' 'video') -replace '[^A-Za-z0-9]', '').ToLower()
$work = P $VS 'work' "$env:LOCALAPPDATA\Temp\kv\$slug"
$ov = "$work\ov"; $shDir = "$work\shots"
New-Item -ItemType Directory -Force $work, $ov, $shDir | Out-Null

# ---------- ffmpeg ----------
$ff = P $VS 'ffmpeg' $null
if (-not $ff) { $c = Get-Command ffmpeg -ErrorAction SilentlyContinue; if ($c) { $ff = $c.Source } }
if (-not $ff) { $c = Get-ChildItem "$env:LOCALAPPDATA\Programs\ffmpeg" -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue | Select-Object -First 1; if ($c) { $ff = $c.FullName } }
if (-not $ff) { throw 'ffmpeg topilmadi. SKILL.md dagi "ffmpeg o''rnatish" bo''limiga qarang.' }
$ffprobe = Join-Path (Split-Path $ff) 'ffprobe.exe'

# ---------- drawing helpers ----------
function Col([string]$hex, [int]$a = 255) { $c = [Drawing.ColorTranslator]::FromHtml($hex); [Drawing.Color]::FromArgb($a, $c.R, $c.G, $c.B) }
function NewC {
  $b = New-Object Drawing.Bitmap($W, $H, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [Drawing.Graphics]::FromImage($b)
  $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAlias
  $g.Clear([Drawing.Color]::Transparent)
  return , @($b, $g)
}
function SaveC($c, [string]$file) { $c[1].Dispose(); $c[0].Save($file, [Drawing.Imaging.ImageFormat]::Png); $c[0].Dispose() }
function RR([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
  $p = New-Object Drawing.Drawing2D.GraphicsPath; $d = 2 * $r
  $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
  $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure(); $p
}
function Panel($g, [float]$x, [float]$y, [float]$w, [float]$h, [string]$accent = '#29B6FF', [int]$a = 190, [string]$fill = '#06101F') {
  $p = RR $x $y $w $h 26
  $g.FillPath((New-Object Drawing.SolidBrush (Col $fill $a)), $p)
  if ($accent) { $g.DrawPath((New-Object Drawing.Pen((Col $accent), [float]4)), $p) }
}
function Txt($g, [string]$s, [float]$size, [string]$hex, [float]$x, [float]$y, [float]$w, [float]$h, [string]$align = 'C', [bool]$black = $false, [string]$style = 'Bold') {
  if ($black) { $font = 'Arial Black'; $style = 'Regular' } else { $font = 'Segoe UI' }
  $f = New-Object Drawing.Font($font, $size, [Drawing.FontStyle]$style, [Drawing.GraphicsUnit]::Pixel)
  $sf = New-Object Drawing.StringFormat
  $sf.Alignment = $(if ($align -eq 'L') { 'Near' } elseif ($align -eq 'R') { 'Far' } else { 'Center' })
  $sf.LineAlignment = 'Center'; $sf.FormatFlags = [Drawing.StringFormatFlags]'NoWrap, NoClip'
  foreach ($o in 6, 3) { $g.DrawString($s, $f, (New-Object Drawing.SolidBrush (Col '#000000' 100)), (New-Object Drawing.RectangleF(($x + $o / 2), ($y + $o), $w, $h)), $sf) }
  $g.DrawString($s, $f, (New-Object Drawing.SolidBrush (Col $hex)), (New-Object Drawing.RectangleF($x, $y, $w, $h)), $sf)
}
function Glow($g, [string]$s, [float]$size, [string]$fill, [string]$glow, [float]$x, [float]$y, [float]$w, [float]$h) {
  $p = New-Object Drawing.Drawing2D.GraphicsPath
  $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'; $sf.FormatFlags = [Drawing.StringFormatFlags]'NoWrap, NoClip'
  $p.AddString($s, (New-Object Drawing.FontFamily('Arial Black')), 0, $size, (New-Object Drawing.RectangleF($x, $y, $w, $h)), $sf)
  foreach ($pw in 46, 32, 20, 11) { $pen = New-Object Drawing.Pen((Col $glow 36), [float]$pw); $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p) }
  $g.FillPath((New-Object Drawing.SolidBrush (Col $fill)), $p)
}
function Band($g, [float]$y, [float]$h, [int]$a = 160) {
  $g.FillRectangle((New-Object Drawing.SolidBrush (Col '#000000' $a)), (New-Object Drawing.RectangleF(0, $y, $W, $h)))
  $g.FillRectangle((New-Object Drawing.SolidBrush (Col '#29B6FF' 220)), 0, $y, $W, 5)
}
function Arrow($g, [float]$x1, [float]$y1, [float]$x2, [float]$y2, [string]$hex = '#8FE3FF') {
  $pen = New-Object Drawing.Pen((Col $hex), [float]7)
  $pen.CustomEndCap = New-Object Drawing.Drawing2D.AdjustableArrowCap(5, 5)
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
}
function Ease([double]$p) { 1 - [math]::Pow(1 - $p, 3) }
function Num([double]$v, [int]$dec = 0) {
  if ($dec -gt 0) { return $v.ToString('N' + $dec, $IC).Replace(',', ' ').Replace('.', ',') }
  ([math]::Round($v)).ToString('N0', $IC).Replace(',', ' ')
}

# simple items, drawn onto an existing canvas
function Draw-Item($g, $it) {
  $t = P $it 'type' 'text'
  switch ($t) {
    'text' {
      $size = P $it 'size' 60; $h = P $it 'h' ($size * 1.5); $x = P $it 'x' 0; $w = P $it 'w' $W
      Txt $g $it.text $size (P $it 'color' '#FFFFFF') $x $it.y $w $h (P $it 'align' 'C') ([bool](P $it 'black' $false)) (P $it 'style' 'Bold')
    }
    'glow' {
      $size = P $it 'size' 140; $h = P $it 'h' ($size * 1.5); $x = P $it 'x' 0; $w = P $it 'w' $W
      Glow $g $it.text $size (P $it 'color' '#FFFFFF') (P $it 'glow' '#29B6FF') $x $it.y $w $h
    }
    'band' { Band $g $it.y $it.h (P $it 'alpha' 160) }
    'panel' { Panel $g $it.x $it.y $it.w $it.h (P $it 'accent' '#29B6FF') (P $it 'alpha' 190) (P $it 'fill' '#06101F') }
    'label' {
      $size = P $it 'size' 92; $x = P $it 'x' 110
      $f = New-Object Drawing.Font('Arial Black', $size, [Drawing.FontStyle]::Regular, [Drawing.GraphicsUnit]::Pixel)
      $m = $g.MeasureString($it.text, $f)
      Panel $g ($x - 30) ($it.y - 12) ($m.Width + 50) ($m.Height + 24) '' 170 '#000000'
      Txt $g $it.text $size (P $it 'color' '#FFFFFF') $x $it.y ($m.Width + 20) $m.Height 'L' $true
    }
    'stat' {
      $x = $it.x; $y = P $it 'y' 280; $w = P $it 'w' 720; $h = P $it 'h' 440; $acc = P $it 'accent' '#29B6FF'
      Panel $g $x $y $w $h $acc 200
      Glow $g $it.value (P $it 'size' 140) '#FFFFFF' $acc $x ($y + 40) $w 210
      Txt $g $it.caption (P $it 'captionSize' 48) (P $it 'captionColor' '#8FE3FF') $x ($y + 280) $w 90
    }
    'arrow' { Arrow $g $it.x1 $it.y1 $it.x2 $it.y2 (P $it 'color' '#8FE3FF') }
    default { throw "Noma'lum item turi: $t" }
  }
}

# NB: element scriptblocks see the caller's variables through dynamic scoping,
# so these helpers use __-prefixed names to avoid shadowing them.
function Seq([string]$__base, [int]$__n, [scriptblock]$__draw) {
  for ($__i = 0; $__i -lt $__n; $__i++) { $__c = NewC; & $__draw $__c[1] (Ease ($__i / ($__n - 1))); SaveC $__c ("{0}_{1:D3}.png" -f $__base, $__i) }
  return "$($__base)_%03d.png"
}
function Png([string]$__file, [scriptblock]$__draw) { $__c = NewC; & $__draw $__c[1]; SaveC $__c $__file; $__file }

# complex elements -> returns list of @{kind; path; at}
function Build-Element([string]$base, $e) {
  $at = [double](P $e 'at' 0.3); $out = @()
  switch ($e.type) {
    'group' { $out += @{ kind = 'png'; at = $at; path = (Png "$base.png" { param($g) foreach ($it in $e.items) { Draw-Item $g $it } }) } }
    { $_ -in 'text', 'glow', 'label', 'stat', 'band', 'panel' } { $out += @{ kind = 'png'; at = $at; path = (Png "$base.png" { param($g) Draw-Item $g $e }) } }
    'counter' {
      $y = [float](P $e 'y' 330); $dec = [int](P $e 'decimals' 0)
      $out += @{ kind = 'seq'; at = $at; path = (Seq $base 45 { param($g, $p)
            Band $g ($y - 30) 400 150
            Txt $g (P $e 'label' '') 64 '#8FE3FF' 0 $y $W 90
            Glow $g ((P $e 'prefix' '') + (Num ($e.value * $p) $dec) + (P $e 'suffix' '')) (P $e 'size' 170) (P $e 'color' '#FFD400') (P $e 'glow' '#FF8A00') 0 ($y + 100) $W 230
          }) }
    }
    'hbars' {
      $max = ($e.items | Measure-Object -Property value -Maximum).Maximum
      $out += @{ kind = 'seq'; at = $at; path = (Seq $base 45 { param($g, $p)
            Panel $g 120 230 1680 720 '#29B6FF' 185
            Txt $g $e.title 70 '#FFFFFF' 120 260 1680 110 'C' $true
            $i = 0
            foreach ($it in $e.items) {
              $y = 420 + $i * 160; $bw = [float](900 * $it.value / $max * $p); $col = P $it 'color' '#29B6FF'
              Txt $g $it.label 50 $col 170 $y 380 90 'L' $true
              $g.FillRectangle((New-Object Drawing.SolidBrush (Col $col)), 560, ($y + 5), [math]::Max($bw, 2), 80)
              Txt $g (P $it 'display' '') 54 '#FFFFFF' ([float](580 + $bw)) $y 500 90 'L' $true
              $i++
            }
            if ($e.caption -and $p -gt 0.85) { Txt $g $e.caption 50 '#FFD400' 120 820 1680 90 }
          }) }
    }
    'vbars' {
      $max = ($e.items | Measure-Object -Property value -Maximum).Maximum; $n = @($e.items).Count
      $out += @{ kind = 'seq'; at = $at; path = (Seq $base 45 { param($g, $p)
            Panel $g 300 170 1320 860 '#29B6FF' 185
            Txt $g $e.title 70 '#FFFFFF' 300 190 1320 110 'C' $true
            $base0 = 880; $slot = 880 / $n; $bw = [math]::Min(300, $slot * 0.62)
            $g.DrawLine((New-Object Drawing.Pen((Col '#FFFFFF' 160), [float]4)), 420, $base0, 1300, $base0)
            $i = 0
            foreach ($it in $e.items) {
              $cx = 420 + $slot * ($i + 0.5); $h = [float](480 * $it.value / $max * $p); $col = P $it 'color' '#29B6FF'
              $g.FillRectangle((New-Object Drawing.SolidBrush (Col $col)), [float]($cx - $bw / 2), [float]($base0 - $h), [float]$bw, $h)
              if ($p -gt 0.5) { Txt $g (P $it 'display' '') 48 '#FFFFFF' ($cx - 250) ($base0 - $h - 90) 500 80 'C' $true }
              Txt $g $it.label 44 $col ($cx - 250) 895 500 80
              $i++
            }
            if ($e.badge -and $p -gt 0.8) {
              $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#FFD400' 70)), 1300, 300, 280, 280)
              $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#FFD400')), 1320, 320, 240, 240)
              Txt $g $e.badge.text 62 '#101010' 1320 360 240 120 'C' $true
              Txt $g (P $e.badge 'sub' '') 19 '#101010' 1320 460 240 50
            }
          }) }
    }
    'donut' {
      $out += @{ kind = 'seq'; at = $at; path = (Seq $base 45 { param($g, $p)
            Txt $g $e.title 78 '#FFFFFF' 0 60 $W 120 'C' $true
            $r = New-Object Drawing.RectangleF(430, 260, 600, 600)
            $g.DrawEllipse((New-Object Drawing.Pen((Col '#FFFFFF' 45), [float]80)), $r)
            $col = P $e 'color' '#29B6FF'; $sw = [float](360 * $e.percent / 100 * $p)
            if ($sw -gt 0.5) { $g.DrawArc((New-Object Drawing.Pen((Col $col 60), [float]110)), $r, -90, $sw); $g.DrawArc((New-Object Drawing.Pen((Col $col), [float]80)), $r, -90, $sw) }
            Glow $g ((Num ($e.percent * $p)) + '%') 150 '#FFFFFF' $col 430 420 600 280
            if ($p -gt 0.6) { $y = 300; foreach ($l in $e.lines) { $sz = P $l 'size' 46; Txt $g $l.text $sz (P $l 'color' '#FFFFFF') 1120 $y 760 ($sz * 1.6) 'L' ([bool](P $l 'black' $false)); $y += $sz * 1.9 } }
          }) }
    }
    'growth' {
      $out += @{ kind = 'seq'; at = $at; path = (Seq $base 45 { param($g, $p)
            Panel $g 140 150 1640 860 '#FFD400' 180
            Txt $g $e.title 66 '#FFFFFF' 140 170 1640 100 'C' $true
            $pts = New-Object 'System.Collections.Generic.List[Drawing.PointF]'; $n = [int](2 + 60 * $p)
            for ($i = 0; $i -lt $n; $i++) { $t = $p * $i / ($n - 1); $pts.Add((New-Object Drawing.PointF([float](300 + 1150 * $t), [float](900 - 520 * $t * $t)))) }
            $gp = New-Object Drawing.Pen((Col '#FFD400' 60), [float]34); $gp.LineJoin = 'Round'; $g.DrawLines($gp, $pts.ToArray())
            $lp = New-Object Drawing.Pen((Col '#FFD400'), [float]12); $lp.LineJoin = 'Round'; $lp.CustomEndCap = New-Object Drawing.Drawing2D.AdjustableArrowCap(4, 4); $g.DrawLines($lp, $pts.ToArray())
            Txt $g (P $e 'start' 'Bugun') 44 '#FFFFFF' 200 920 220 70
            if ($p -gt 0.8) { Glow $g $e.value 130 '#FFD400' '#FF8A00' 220 290 900 180; Txt $g (P $e 'caption' '') 50 '#FFFFFF' 220 460 900 80 }
          }) }
    }
    'timeline' {
      $nodes = @($e.nodes); $n = $nodes.Count
      $out += @{ kind = 'png'; at = $at; path = (Png "$base-t.png" { param($g) Txt $g $e.title 88 '#FFFFFF' 0 90 $W 130 'C' $true; if ($e.sub) { Txt $g $e.sub 48 '#8FE3FF' 0 210 $W 70 } }) }
      $out += @{ kind = 'seq'; at = ($at + 0.6); path = (Seq "$base-line" 30 { param($g, $p)
            $x2 = 200 + 1520 * $p
            foreach ($pw in 30, 18) { $g.DrawLine((New-Object Drawing.Pen((Col '#29B6FF' 50), [float]$pw)), 200, 480, $x2, 480) }
            $g.DrawLine((New-Object Drawing.Pen((Col '#8FE3FF'), [float]8)), 200, 480, $x2, 480)
          }) }
      $k = 0
      foreach ($nd in $nodes) {
        $cx = [float](200 + 1520 * ($k + 0.5) / $n); $col = P $nd 'color' '#FFD400'; $pw = [math]::Min(500, 1520 / $n - 40)
        $out += @{ kind = 'png'; at = [double](P $nd 'at' ($at + 1 + $k * 6)); path = (Png "$base-n$k.png" { param($g)
              $g.FillEllipse((New-Object Drawing.SolidBrush (Col $col 80)), $cx - 44, 436, 88, 88)
              $g.FillEllipse((New-Object Drawing.SolidBrush (Col $col)), $cx - 24, 456, 48, 48)
              Panel $g ($cx - $pw / 2) 560 $pw 360 $col 200
              Txt $g $nd.head 100 $col ($cx - $pw / 2) 570 $pw 140 'C' $true
              Txt $g (P $nd 'l1' '') 33 '#FFFFFF' ($cx - $pw / 2) 710 $pw 60
              Txt $g (P $nd 'l2' '') 31 '#8FE3FF' ($cx - $pw / 2) 770 $pw 60
              Txt $g (P $nd 'l3' '') 30 '#B8C4D6' ($cx - $pw / 2) 830 $pw 60 'C' $false 'Italic'
            }) }
        $k++
      }
    }
    'flow' {
      $boxes = @($e.boxes); $n = $boxes.Count; $bw = 460; $gap = ($W - $n * $bw) / ($n + 1)
      if ($e.title) { $out += @{ kind = 'png'; at = $at; path = (Png "$base-t.png" { param($g) Txt $g $e.title 84 '#FFFFFF' 0 90 $W 130 'C' $true }) } }
      $k = 0
      foreach ($b in $boxes) {
        $x = [float]($gap + $k * ($bw + $gap)); $col = P $b 'color' '#29B6FF'; $first = ($k -eq 0)
        $out += @{ kind = 'png'; at = [double](P $b 'at' ($at + 1 + $k * 3.5)); path = (Png "$base-b$k.png" { param($g)
              if (-not $first) { Arrow $g ($x - $gap + 10) 490 ($x - 10) 490 '#FFFFFF' }
              Panel $g $x 360 $bw 260 $col 210
              Txt $g $b.title 58 '#FFFFFF' $x 380 $bw 120 'C' $true
              Txt $g (P $b 'sub' '') 32 $col $x 500 $bw 80
            }) }
        $k++
      }
      if ($e.stamp) {
        $out += @{ kind = 'png'; at = [double](P $e.stamp 'at' ($at + 11)); path = (Png "$base-s.png" { param($g)
              $sc = P $e.stamp 'color' '#FF3B3B'
              $g.TranslateTransform(1550, 740); $g.RotateTransform(-12)
              $g.DrawPath((New-Object Drawing.Pen((Col $sc), [float]10)), (RR -260 -80 520 160 18))
              Txt $g $e.stamp.text 80 $sc -260 -80 520 160 'C' $true; $g.ResetTransform()
            }) }
      }
      if ($e.footer) { $out += @{ kind = 'png'; at = [double](P $e.footer 'at' ($at + 14)); path = (Png "$base-f.png" { param($g) Band $g 900 150 175; Txt $g $e.footer.text 54 '#FFD400' 0 925 $W 100 }) } }
    }
    'hub' {
      $out += @{ kind = 'png'; at = $at; path = (Png "$base-c.png" { param($g)
            $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#29B6FF' 70)), 230, 370, 380, 380)
            $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#0B3D91')), 260, 400, 320, 320)
            $g.DrawEllipse((New-Object Drawing.Pen((Col '#8FE3FF'), [float]6)), 260, 400, 320, 320)
            Glow $g $e.center (P $e 'centerSize' 72) '#FFFFFF' '#29B6FF' 260 480 320 160
          }) }
      $ts = @($e.targets); $n = $ts.Count; $k = 0
      foreach ($t in $ts) {
        $y = [float](560 - ($n * 250 - 80) / 2 + $k * 250); $col = P $t 'color' '#29B6FF'
        $out += @{ kind = 'png'; at = [double](P $t 'at' ($at + 1 + $k * 0.8)); path = (Png "$base-t$k.png" { param($g)
              Arrow $g 600 560 1080 ($y + 85) '#8FE3FF'; Panel $g 1100 $y 600 170 $col 210
              Txt $g $t.name 76 '#FFFFFF' 1100 $y 600 170 'C' $true
            }) }
        $k++
      }
      if ($e.footer) { $out += @{ kind = 'png'; at = [double](P $e.footer 'at' ($at + 4.5)); path = (Png "$base-f.png" { param($g) Band $g 930 150 170; Txt $g $e.footer.text 50 '#FFFFFF' 0 955 $W 100 }) } }
    }
    'poll' {
      $out += @{ kind = 'png'; at = $at; path = (Png "$base-t.png" { param($g) Txt $g $e.title (P $e 'titleSize' 60) '#FFFFFF' 0 110 $W 110 'C' $true }) }
      $os = @($e.options); $n = $os.Count; $cw = 460; $gap = ($W - $n * $cw) / ($n + 1); $k = 0
      foreach ($o in $os) {
        $x = [float]($gap + $k * ($cw + $gap)); $num = $k + 1; $tc = P $o 'textColor' '#FFFFFF'
        $out += @{ kind = 'png'; at = [double](P $o 'at' ($at + 0.8 + $k * 0.8)); path = (Png "$base-o$k.png" { param($g)
              Panel $g $x 240 $cw 470 '#FFFFFF' 240 (P $o 'color' '#1A5CE6')
              $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#000000' 120)), $x + 170, 270, 120, 120)
              Txt $g "$num" 80 '#FFFFFF' ($x + 170) 270 120 120 'C' $true
              Txt $g $o.name (P $o 'size' 70) $tc $x 420 $cw 140 'C' $true
              Txt $g (P $o 'sub' '') 36 $tc $x 570 $cw 80
            }) }
        $k++
      }
      $out += @{ kind = 'png'; at = [double](P $e 'footerAt' ($at + 4.3)); path = (Png "$base-f.png" { param($g) Band $g 770 140 175; Txt $g (P $e 'footer' 'Raqamini yoki nomini KOMMENTda yozing!') 64 '#FFD400' 0 790 $W 100 'C' $true }) }
      if ($e.note) { $out += @{ kind = 'png'; at = [double](P $e 'noteAt' ($at + 6.8)); path = (Png "$base-n.png" { param($g) Txt $g $e.note 48 '#FFFFFF' 0 930 $W 90 }) } }
    }
    'cta' {
      $out += @{ kind = 'png'; at = $at; path = (Png "$base-t.png" { param($g) Band $g 50 170 160; Txt $g (P $e 'title' 'VIDEO YOQDIMI?') 96 '#FFD400' 0 70 $W 140 'C' $true }) }
      $out += @{ kind = 'png'; at = [double](P $e 'likeAt' ($at + 0.7)); path = (Png "$base-l.png" { param($g) Panel $g 230 820 640 160 '#FFFFFF' 255 '#1E88FF'; Txt $g (P $e 'like' 'LAYK BOSING') 70 '#FFFFFF' 230 820 640 160 'C' $true }) }
      $sub = { param($g, [string]$t, [string]$col)
        Panel $g 990 820 720 160 '#FFFFFF' 255 $col
        $bb = New-Object Drawing.SolidBrush (Col '#FFFFFF')
        $g.FillEllipse($bb, 1035, 862, 60, 60); $g.FillRectangle($bb, 1035, 892, 60, 40); $g.FillRectangle($bb, 1025, 926, 80, 10); $g.FillEllipse($bb, 1055, 934, 20, 20)
        Txt $g $t 54 '#FFFFFF' 1110 820 590 160 'C' $true
      }
      $out += @{ kind = 'png'; at = [double](P $e 'subAt' ($at + 1.9)); path = (Png "$base-s.png" { param($g) & $sub $g (P $e 'subscribe' "OBUNA BO'LING") '#FF0000' }) }
      $out += @{ kind = 'png'; at = [double](P $e 'doneAt' ($at + 4.7)); path = (Png "$base-d.png" { param($g)
            & $sub $g (P $e 'subscribed' "OBUNA BO'LINDI") '#5A5A5A'
            $g.TranslateTransform(150, 30)
            $cur = [Drawing.PointF[]]@((New-Object Drawing.PointF(1500, 900)), (New-Object Drawing.PointF(1500, 1010)), (New-Object Drawing.PointF(1528, 984)), (New-Object Drawing.PointF(1548, 1028)), (New-Object Drawing.PointF(1566, 1020)), (New-Object Drawing.PointF(1546, 976)), (New-Object Drawing.PointF(1584, 974)))
            $g.FillPolygon((New-Object Drawing.SolidBrush (Col '#FFFFFF')), $cur); $g.DrawPolygon((New-Object Drawing.Pen((Col '#000000'), [float]4)), $cur); $g.ResetTransform()
          }) }
    }
    default { throw "Noma'lum element turi: $($e.type)" }
  }
  return , $out
}

function Build-Overlays {
  # shared shade
  Png "$ov\shade.png" { param($g)
    $lb = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Rectangle(0, 0, $W, $H)), (Col '#000000' 40), (Col '#000000' 175), [float]90)
    $g.FillRectangle($lb, 0, 0, $W, $H) } | Out-Null
  # channel badge (top-right corner, on every shot)
  $chName = P $VS 'channel' ''
  Png "$ov\channel.png" { param($g)
    if ($chName) {
      $f = New-Object Drawing.Font('Arial Black', 30, [Drawing.FontStyle]::Regular, [Drawing.GraphicsUnit]::Pixel)
      $m = $g.MeasureString($chName, $f); $x = $W - $m.Width - 90
      Panel $g $x 40 ($m.Width + 50) 64 '#FFD400' 150 '#000000'
      $g.FillEllipse((New-Object Drawing.SolidBrush (Col '#FF0000')), $x + 14, 60, 22, 22)
      Txt $g $chName 30 '#FFFFFF' ($x + 42) 40 ($m.Width + 10) 64 'L' $true
    } } | Out-Null
  $plan = @{}
  if ($Only -and (Test-Path "$work\plan.json")) { (Get-Content "$work\plan.json" -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $plan[$_.Name] = @($_.Value) } }
  foreach ($s in $VS.shots) {
    if ($Only -and $s.name -notin $Only) { continue }
    $list = @(); $i = 0
    foreach ($e in $s.elements) { $list += Build-Element "$ov\$($s.name)_$i" $e; $i++ }
    $plan[$s.name] = $list
  }
  $plan | ConvertTo-Json -Depth 5 | Set-Content "$work\plan.json" -Encoding UTF8
  # preview: final state of every shot over a dark background
  $tiles = @(); $k = 0
  foreach ($s in $VS.shots) {
    if (-not $plan.ContainsKey($s.name)) { continue }
    $in = @('-f', 'lavfi', '-i', 'color=c=0x203048:s=1920x1080:d=1'); $fc = '[0:v]'; $j = 0; $items = $plan[$s.name]
    foreach ($o in $items) { $j++; $pth = $o.path; if ($o.kind -eq 'seq') { $pth = $pth.Replace('%03d', $(if (Test-Path $pth.Replace('%03d', '044')) { '044' } else { '029' })) }; $in += '-i', $pth; $fc += "[$j`:v]overlay"; if ($j -lt $items.Count) { $fc += "[t$j];[t$j]" } }
    if ($items.Count -eq 0) { $fc += 'null' }
    $fc += ",drawbox=x=0:y=0:w=260:h=70:color=black@0.7:t=fill,scale=640:360"
    $k++; $tile = "$work\pv_$('{0:D2}' -f $k).png"
    & $ff -v error -y @in -filter_complex $fc -frames:v 1 $tile; $tiles += $tile
  }
  if ($k -gt 0) {
    $rows = [math]::Ceiling($k / 4)
    & $ff -v error -y -i "$work\pv_%02d.png" -vf "tile=4x$($rows):padding=4" -frames:v 1 "$work\preview.jpg"
    "Preview: $work\preview.jpg  (har bir sahnaning oxirgi holati, chapdan o'ngga, yuqoridan pastga)"
  }
}

function Render-Shots {
  $plan = @{}; (Get-Content "$work\plan.json" -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $plan[$_.Name] = @($_.Value) }
  $imgDir = P $VS 'images' ''
  $avatar = P $VS 'avatar' ''
  $list = @(); $k = 0
  foreach ($s in $VS.shots) {
    $k++; $name = $s.name
    $outF = "$shDir\{0:D2}_$name.mp4" -f $k
    $list += "file '$($outF.Replace('\','/'))'"
    if ($Only -and $name -notin $Only) { continue }
    $N = [math]::Round($s.t1 * 30) - [math]::Round($s.t0 * 30); $D = $N / 30
    $in = @(); $pre = ''
    $bg = P $s 'bg' 'color:#0A1428'
    $plain = ((P $s 'plain' 0) -eq 1)
    if ($bg -eq 'clip') {
      # a piece of a video file: {file, from, to, crop:"w:h:x:y", audio}; slowed down if shorter than the shot
      $c = $s.clip; if (-not (Test-Path $c.file)) { throw "Klip topilmadi: $($c.file)" }
      $len = [double]$c.to - [double]$c.from; $slow = [math]::Max(1, $D / $len)
      $in += '-ss', (F $c.from), '-t', (F $len), '-i', $c.file
      $crop = $(if ($c.crop) { "crop=$($c.crop)," } else { '' })
      $pre = "$($crop)setpts=PTS-STARTPTS,fps=30,setpts=$(F $slow)*PTS,fps=30,tpad=stop_mode=clone:stop_duration=$(F $D),"
    }
    elseif ($bg -eq 'AV') { if (-not (Test-Path $avatar)) { throw "Avatar topilmadi: $avatar" }; $in += '-stream_loop', '-1', '-i', $avatar; $pre = 'fps=30,' }
    elseif ($bg.StartsWith('color:')) { $in += '-f', 'lavfi', '-i', "color=c=$($bg.Substring(6).Replace('#','0x')):s=1920x1080:r=30" }
    else { $p = $(if ([IO.Path]::IsPathRooted($bg)) { $bg } else { Join-Path $imgDir $bg }); if (-not (Test-Path $p)) { throw "Rasm topilmadi: $p" }; $in += '-i', $p; $pre = 'loop=loop=-1:size=1,setpts=N/30/TB,' }
    $in += '-i', "$ov\shade.png"
    $z = switch (P $s 'zoom' 'in') { 'in' { "1+0.10*on/$N" } 'out' { "1.10-0.10*on/$N" } 'slow' { "1+0.06*on/$N" } 'punch' { "if(lt(on,8),1.3-0.3*on/8,1+0.05*(on-8)/$N)" } default { '1' } }
    $fc = "[0:v]$($pre)scale=2304:1296:force_original_aspect_ratio=increase,crop=2304:1296,setsar=1,zoompan=z='$z':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s=1920x1080:fps=30$(if (-not $plain) { ',eq=brightness=-0.04:saturation=1.15' })[b0];`n"
    if ($plain) { $fc += "[1:v]nullsink;[b0]null[b1];`n" }   # plain = show the footage as is (e.g. the user's own intro/outro)
    else { $fc += "[1:v]loop=loop=-1:size=1,setpts=N/30/TB,format=rgba[sh];[b0][sh]overlay=0:0[b1];`n" }
    $idx = 2; $cur = 'b1'
    foreach ($o in $plan[$name]) {
      $st = F $o.at
      if ($o.kind -eq 'seq') {
        $in += '-framerate', '30', '-i', $o.path
        $fc += "[$($idx):v]format=rgba,tpad=start_duration=$($st):stop_mode=clone:stop_duration=600:color=black@0[o$idx];[$cur][o$idx]overlay=0:0[b$idx];`n"
      } else {
        # single-frame input, looped inside the graph (pull-based) so frames never pile up in memory
        $in += '-i', $o.path
        $fc += "[$($idx):v]loop=loop=-1:size=1,setpts=N/30/TB,format=rgba,fade=t=in:st=$($st):d=0.35:alpha=1[o$idx];[$cur][o$idx]overlay=x=0:y='if(lt(t,$st),60,60*pow(max(0,1-(t-$st)/0.35),2))'[b$idx];`n"
      }
      $cur = "b$idx"; $idx++
    }
    # channel badge goes on top of everything so titles and bands never cover it
    if (-not $plain) {
      $in += '-i', "$ov\channel.png"
      $fc += "[$($idx):v]loop=loop=-1:size=1,setpts=N/30/TB,format=rgba[chb];[$cur][chb]overlay=0:0[top];`n"; $cur = 'top'
    }
    $tail = @()
    if ((P $s 'flash' 0) -eq 1) { $tail += 'fade=t=in:st=0:d=0.3:color=white' }
    if ((P $s 'fadeout' 0) -eq 1) { $tail += "fade=t=out:st=$(F ($D - 1)):d=1" }
    $tail += 'format=yuv420p'
    $fc += "[$cur]" + ($tail -join ',') + '[out]'
    $fcFile = "$shDir\$name.txt"; [IO.File]::WriteAllText($fcFile, $fc)
    & $ff -v error -y @in -filter_complex_threads 1 -threads 4 -filter_complex_script $fcFile -map '[out]' -frames:v $N -r 30 -c:v libx264 -preset veryfast -crf 19 -pix_fmt yuv420p $outF
    if ($LASTEXITCODE -ne 0) { throw "Sahna $name yig'ilmadi" }
    "  sahna $name tayyor ($([math]::Round($D,1)) s)"
  }
  [IO.File]::WriteAllLines("$shDir\list.txt", $list)
  $missing = @($list | ForEach-Object { $_.Substring(6).TrimEnd("'") } | Where-Object { -not (Test-Path $_) })
  if ($missing.Count -gt 0) { throw "Bu sahnalar hali yig'ilmagan: $($missing -join ', ')" }
  & $ff -v error -y -f concat -safe 0 -i "$shDir\list.txt" -c copy "$work\video_noaudio.mp4"
  if ($LASTEXITCODE -ne 0) { throw 'Sahnalarni birlashtirib bo''lmadi' }
}

function Probe-Dur([string]$f) { [double]::Parse((& $ffprobe -v error -show_entries format=duration -of csv=p=0 $f).Trim(), $IC) }

function Render-Audio {
  $total = [double]($VS.shots | ForEach-Object { $_.t1 } | Measure-Object -Maximum).Maximum
  $A = $VS.audio
  $segs = @(); foreach ($n in @($A.narration)) { $from = [double](P $n 'from' 0); $to = P $n 'to' $null; if ($null -eq $to) { $to = Probe-Dur $n.file }; $segs += @{ file = $n.file; from = $from; to = [double]$to; at = [double]$n.at } }
  $volV = F (P $A 'musicUnderVoice' 0.28); $volS = F (P $A 'musicSolo' 0.8)
  $duck = ($segs | ForEach-Object { "between(t,$(F $_.at),$(F ($_.at + $_.to - $_.from)))" }) -join '+'
  if (-not $duck) { $duck = '0' }
  # clip shots that bring their own sound: music is muted there
  $clipAud = @($VS.shots | Where-Object { $_.bg -eq 'clip' -and (P $_.clip 'audio' 0) -eq 1 })
  $mute = ($clipAud | ForEach-Object { "between(t,$(F $_.t0),$(F $_.t1))" }) -join '+'
  if (-not $mute) { $mute = '0' }
  $C = 'mod(floor(t/4),4)'
  function ch($a, $b, $c, $d) { "if(eq($C,0),$a,if(eq($C,1),$b,if(eq($C,2),$c,$d)))" }
  $r1 = ch 220 174.61 261.63 196; $r2 = ch 261.63 220 329.63 246.94; $r3 = ch 329.63 261.63 392 293.66
  $env1 = 'min(1,mod(t,4)*6)*min(1,(4-mod(t,4))*6)'
  $pad = "0.05*(sin(2*PI*$r1*t)+sin(2*PI*$r2*t)+sin(2*PI*$r3*t)+0.6*sin(PI*$r1*t))*$env1*(0.75+0.25*sin(2*PI*t/8))"
  $kick = '0.45*sin(2*PI*(45+60*exp(-25*mod(t,1)))*mod(t,1))*exp(-9*mod(t,1))'
  $hat = '0.03*(random(0)*2-1)*exp(-45*mod(t+0.5,1))'
  $AA = 'mod(floor(t*4),3)'
  $arp = "0.045*sin(2*PI*2*if(eq($AA,0),$r1,if(eq($AA,1),$r2,$r3))*t)*exp(-8*mod(t,0.25))*min(1,(0.25-mod(t,0.25))*40)*$env1"
  $g = "aevalsrc=exprs='$pad+$kick+$hat+$arp':s=44100:d=$(F ($total + 1)),lowpass=f=7000,aecho=0.8:0.6:200|370:0.22|0.12,volume='if($mute,0,if($duck,$volV,$volS))':eval=frame[mus];`n"
  $wt = @($VS.shots | Where-Object { (P $_ 'flash' 0) -eq 1 -and $_.t0 -gt 0 } | ForEach-Object { [math]::Max(0, $_.t0 - 0.3) })
  $mixIn = '[mus]'; $nIn = 1
  if ($wt.Count -gt 0) {
    $g += "aevalsrc=exprs='(random(0)*2-1)*pow(sin(PI*t/0.6),2)*0.5':s=44100:d=0.6,highpass=f=500,lowpass=f=4000,asplit=$($wt.Count)" + ((0..($wt.Count - 1) | ForEach-Object { "[w$_]" }) -join '') + ";`n"
    for ($i = 0; $i -lt $wt.Count; $i++) { $g += "[w$i]adelay=$([int]($wt[$i]*1000)):all=1[d$i];`n"; $mixIn += "[d$i]"; $nIn++ }
  }
  $in = @(); $i = 0
  foreach ($sg in $segs) {
    $in += '-i', $sg.file
    $g += "[$($i):a]aresample=44100,aformat=channel_layouts=mono,atrim=$(F $sg.from):$(F $sg.to),asetpts=PTS-STARTPTS,adelay=$([int]($sg.at*1000)):all=1[v$i];`n"
    $mixIn += "[v$i]"; $nIn++; $i++
  }
  foreach ($cs in $clipAud) {
    $len = [math]::Min([double]$cs.clip.to - [double]$cs.clip.from, [double]$cs.t1 - [double]$cs.t0)
    $in += '-ss', (F $cs.clip.from), '-t', (F $len), '-i', $cs.clip.file
    $g += "[$($i):a]aresample=44100,aformat=channel_layouts=mono,asetpts=PTS-STARTPTS,afade=t=out:st=$(F ($len - 0.3)):d=0.3,volume=$(F (P $cs.clip 'volume' 1)),adelay=$([int]($cs.t0*1000)):all=1[v$i];`n"
    $mixIn += "[v$i]"; $nIn++; $i++
  }
  $g += "$($mixIn)amix=inputs=$($nIn):normalize=0:duration=longest,atrim=0:$(F $total),alimiter=limit=0.95,loudnorm=I=-15:TP=-1.5,aresample=48000,pan=stereo|c0=c0|c1=c0[aout]"
  [IO.File]::WriteAllText("$work\audio.txt", $g)
  if ($in.Count -eq 0) { $in = @('-f', 'lavfi', '-i', 'anullsrc=r=44100:cl=mono:d=1') }
  & $ff -v error -y @in -filter_complex_script "$work\audio.txt" -map '[aout]' -c:a pcm_s16le "$work\audio.wav"
  if ($LASTEXITCODE -ne 0) { throw 'Audio yig''ilmadi' }
}

function Final-Mux {
  $out = P $VS 'output' "$env:USERPROFILE\Downloads\$((P $VS 'company' 'video'))_video.mp4"
  & $ff -v error -y -i "$work\video_noaudio.mp4" -i "$work\audio.wav" -map 0:v -map 1:a -c:v copy -c:a aac -b:a 192k -shortest -movflags +faststart $out
  if ($LASTEXITCODE -ne 0) { throw 'Yakuniy video yig''ilmadi' }
  $total = [double]($VS.shots | ForEach-Object { $_.t1 } | Measure-Object -Maximum).Maximum
  $got = Probe-Dur $out
  if ([math]::Abs($got - $total) -gt 1) { throw "Video uzunligi $([math]::Round($got,1)) s, kutilgan $total s - nimadir chala qoldi" }
  "TAYYOR: $out ($([math]::Round((Get-Item $out).Length/1MB,1)) MB, $([math]::Round((Probe-Dur $out),1)) s)"
}

function Check-Video {
  $out = P $VS 'output' "$env:USERPROFILE\Downloads\$((P $VS 'company' 'video'))_video.mp4"
  $times = @($VS.shots | ForEach-Object { [math]::Max($_.t0 + 0.2, $_.t1 - 0.6) })
  $k = 0; foreach ($t in $times) { $k++; & $ff -v error -y -ss (F $t) -i $out -frames:v 1 -vf scale=480:270 "$work\ck_$('{0:D2}' -f $k).jpg" }
  & $ff -v error -y -i "$work\ck_%02d.jpg" -vf "tile=5x$([math]::Ceiling($k/5)):padding=4" -frames:v 1 "$work\check.jpg"
  "Check sheet: $work\check.jpg"
  $ErrorActionPreference = 'Continue'   # ffmpeg writes its report to stderr
  $o = & $ff -hide_banner -i $out -af volumedetect -f null - 2>&1 | Out-String
  ($o -split "`n" | Where-Object { $_ -match 'mean_volume|max_volume' }) -replace '.*\] ', ''
}

if ($Step -in 'all', 'overlays') { Build-Overlays }
if ($Step -in 'all', 'render') {
  if (-not (Test-Path "$work\plan.json")) { Build-Overlays }
  Render-Shots; Render-Audio; Final-Mux
}
if ($Step -in 'all', 'check') { Check-Video }
