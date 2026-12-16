# Generate a minimal Apple TV-style dark frosted-glass bootanimation.zip (580x220 @ 30fps, STORE)
param(
    [string]$OutDir = $PSScriptRoot
)

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$src = Join-Path $OutDir "_frames"
if (Test-Path $src) { Remove-Item -Recurse -Force $src }
New-Item -ItemType Directory -Force -Path "$src\part0", "$src\part1" | Out-Null

$W = 580
$H = 220

function New-RoundedRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Render-Frame([string]$outPath, [double]$fade, [double]$pulse) {
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::Black)

    $cx = $W / 2.0
    $cy = $H / 2.0
    $gw = 420.0 + 40.0 * $pulse
    $gh = 170.0 + 20.0 * $pulse
    $glowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glowPath.AddEllipse([float]($cx - $gw / 2), [float]($cy - $gh / 2), [float]$gw, [float]$gh)
    $pgb = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
    $auraAlpha = [int]([Math]::Min(255, [Math]::Max(0, (34 + 26 * $pulse) * $fade)))
    $pgb.CenterColor = [System.Drawing.Color]::FromArgb($auraAlpha, 72, 188, 212)
    $pgb.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.FillPath($pgb, $glowPath)
    $pgb.Dispose()
    $glowPath.Dispose()

    $pw = 188.0
    $ph = 96.0
    $px = $cx - $pw / 2.0
    $py = $cy - $ph / 2.0
    $pillPath = New-RoundedRectPath $px $py $pw $ph 28.0

    $fillAlpha = [int]([Math]::Min(255, [Math]::Max(0, 215 * $fade)))
    $fillBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.PointF($px, $py)),
        (New-Object System.Drawing.PointF($px, ($py + $ph))),
        [System.Drawing.Color]::FromArgb($fillAlpha, 34, 38, 44),
        [System.Drawing.Color]::FromArgb($fillAlpha, 16, 18, 22)
    )
    $g.FillPath($fillBrush, $pillPath)
    $fillBrush.Dispose()

    $rimAlpha = [int]([Math]::Min(255, [Math]::Max(0, (75 + 45 * $pulse) * $fade)))
    $rimPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb($rimAlpha, 210, 235, 245), 1.6)
    $g.DrawPath($rimPen, $pillPath)
    $rimPen.Dispose()
    $pillPath.Dispose()

    $txtAlpha = [int]([Math]::Min(255, [Math]::Max(0, 245 * $fade)))
    $txtBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($txtAlpha, 244, 247, 250))

    $tx = $px + 38.0
    $ty = $cy
    $tri = @(
        (New-Object System.Drawing.PointF(($tx - 10), ($ty - 14))),
        (New-Object System.Drawing.PointF(($tx + 14), $ty)),
        (New-Object System.Drawing.PointF(($tx - 10), ($ty + 14)))
    )
    $g.FillPolygon($txtBrush, $tri)

    $font = New-Object System.Drawing.Font("Segoe UI Semibold", 42, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Near
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $g.DrawString("tv", $font, $txtBrush, [float]($px + 72), [float]($cy - 2), $sf)
    $sf.Dispose()
    $font.Dispose()

    $barW = 92.0
    $bx = $cx - $barW / 2.0
    $by = $py + $ph + 18.0
    $barAlpha = [int]([Math]::Min(255, [Math]::Max(0, (42 + 40 * $pulse) * $fade)))
    $barBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($barAlpha, 160, 215, 230))
    $barPath = New-RoundedRectPath $bx $by $barW 3.0 1.5
    $g.FillPath($barBrush, $barPath)
    $barPath.Dispose()
    $barBrush.Dispose()

    $txtBrush.Dispose()
    $g.Dispose()
    $bmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

for ($i = 0; $i -lt 36; $i++) {
    $t = $i / 35.0
    $ease = 1.0 - [Math]::Pow(1.0 - $t, 3.0)
    Render-Frame ("$src\part0\{0:D4}.png" -f $i) $ease 0.0
}
for ($i = 0; $i -lt 60; $i++) {
    $angle = (2.0 * [Math]::PI * $i) / 60.0
    $pulse = 0.5 - 0.5 * [Math]::Cos($angle)
    Render-Frame ("$src\part1\{0:D4}.png" -f $i) 1.0 $pulse
}

$descText = "580 220 30`np 1 0 part0`np 0 0 part1`n"
[System.IO.File]::WriteAllBytes("$src\desc.txt", [System.Text.Encoding]::ASCII.GetBytes($descText))

$outZip = Join-Path $OutDir "bootanimation.zip"
if (Test-Path $outZip) { Remove-Item -Force $outZip }
$zip = [System.IO.Compression.ZipFile]::Open($outZip, [System.IO.Compression.ZipArchiveMode]::Create)
[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$src\desc.txt", "desc.txt", [System.IO.Compression.CompressionLevel]::NoCompression) | Out-Null
foreach ($part in @("part0", "part1")) {
    Get-ChildItem "$src\$part\*.png" | Sort-Object Name | ForEach-Object {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, "$part/$($_.Name)", [System.IO.Compression.CompressionLevel]::NoCompression) | Out-Null
    }
}
$zip.Dispose()
Remove-Item -Recurse -Force $src
Write-Host "Generated $outZip ($((Get-Item $outZip).Length) bytes)"
